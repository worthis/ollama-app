import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:scroll_to_index/scroll_to_index.dart';

import '../l10n/gen/app_localizations.dart';
import '../main.dart';
import '../worker/rp_scenes.dart';

/// Реестр ключей сообщений: определение видимой позиции и компенсация
/// скролла при стриминге (см. sender.dart).
final Map<String, GlobalKey> chatNavKeys = {};
GlobalKey chatNavKeyFor(String id) =>
    chatNavKeys.putIfAbsent(id, () => GlobalKey());

/// Ключи разделителей сцен: навигация центрирует сам разделитель, а не
/// сообщение-носитель целиком (носитель может быть длиннее экрана).
final Map<String, GlobalKey> sceneBoundaryKeys = {};
GlobalKey sceneBoundaryKeyFor(String id) =>
    sceneBoundaryKeys.putIfAbsent(id, () => GlobalKey());

/// Очищает реестры при смене/сбросе чата, чтобы GlobalKey не копились.
void clearChatNavKeys() {
  chatNavKeys.clear();
  sceneBoundaryKeys.clear();
}

/// Единый контроллер списка чата. Передаётся в Chat(scrollController: ...).
/// ChatState.dispose() сам освобождает переданный контроллер — отдельно
/// вызывать dispose() не нужно (иначе будет double dispose).
///
/// suggestedRowHeight — грубая оценка средней высоты сообщения. С ней
/// scrollToIndex первым шагом прыгает сразу на ~indexDiff * 160px, а не
/// ползёт к цели шагами по cacheExtent (~250px за кадр): в длинном RP-чате
/// прыжок через весь список занимал секунды. Точность оценки не важна —
/// пакет сам доводит цель последующими шагами.
final AutoScrollController chatScrollController = AutoScrollController(
  suggestedRowHeight: 160.0,
);

/// Глубина активных программных прыжков (счётчик, не bool: вложенный
/// вызов _toEnds из _jumpAnchor не должен сбрасывать флаг раньше времени).
int _navJumpDepth = 0;

/// Пока идёт программный прыжок навигации, компенсация стриминга не должна
/// его прерывать (см. showAnswer в sender.dart).
bool get chatNavJumpInProgress => _navJumpDepth > 0;

enum ChatNavMode { ends, user, scenes }

/// Оборачивает пузырь: регистрирует ключ (для навигации).
Widget navWrap(types.Message message, Widget bubble) {
  return KeyedSubtree(key: chatNavKeyFor(message.id), child: bubble);
}

class ChatNavOverlay extends StatefulWidget {
  final Widget child;
  const ChatNavOverlay({super.key, required this.child});
  @override
  State<ChatNavOverlay> createState() => _ChatNavOverlayState();
}

class _ChatNavOverlayState extends State<ChatNavOverlay> {
  bool _visible = false;
  ChatNavMode _mode = ChatNavMode.ends;
  Timer? _hide;

  void _onScroll(ScrollNotification n) {
    // depth != 0 — вложенные скроллы (горизонтальные блоки кода и т.п.)
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    // показываем только при пользовательском скролле
    if (n is ScrollUpdateNotification && n.dragDetails != null) {
      _show();
    }
  }

  void _show() {
    if (!_visible) setState(() => _visible = true);
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  /// Индекс сообщения в ЦЕНТРЕ ВЬЮПОРТА списка — именно туда
  /// scrollToIndex(middle) ставит цель. Центр считаем от самого скролла,
  /// а не от оверлея: оверлей включает композер, его центр ниже центра
  /// вьюпорта на ~composerH/2, и после прыжка референсом становилось
  /// более новое сообщение под якорем (залипание/разворот навигации).
  int? _referenceIndex() {
    if (!chatScrollController.hasClients || messages.isEmpty) return null;
    final pos = chatScrollController.position;
    final scrollCtx =
        pos.context.notificationContext ?? pos.context.storageContext;
    final viewport = scrollCtx.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final centerY =
        viewport.localToGlobal(Offset.zero).dy + viewport.size.height / 2;
    int? bestIdx;
    var bestDist = double.infinity;
    for (final entry in chatNavKeys.entries) {
      final ctx = entry.value.currentContext;
      if (ctx == null || !ctx.mounted) continue;
      final ro = ctx.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize) continue;
      final top = ro.localToGlobal(Offset.zero).dy;
      final bottom = top + ro.size.height;
      // сообщение, пересекающее центр экрана; иначе ближайшее к центру
      final dist = (top <= centerY && bottom >= centerY)
          ? 0.0
          : (top + ro.size.height / 2 - centerY).abs();
      if (dist < bestDist) {
        final i = messages.indexWhere((m) => m.id == entry.key);
        if (i >= 0) {
          bestDist = dist;
          bestIdx = i;
        }
      }
    }
    return bestIdx;
  }

  List<String> _anchors() {
    if (_mode == ChatNavMode.user) {
      return messages
          .where((m) => m.author.id == user.id)
          .map((m) => m.id)
          .toList();
    }
    return messages
        .where((m) => sceneSummaryOf(m) != null)
        .map((m) => m.id)
        .toList();
  }

  /// Гасит чужую анимацию/флинг (например, пакетный animateTo(0) после
  /// отправки сообщения), чтобы она не перехватила программный прыжок.
  void _stopForeignScroll() {
    if (!chatScrollController.hasClients) return;
    final p = chatScrollController.position;
    if (p.isScrollingNotifier.value) p.jumpTo(p.pixels);
  }

  Future<void> _jumpToMessage(String id, {bool centerBoundary = false}) async {
    // Реальный индекс в списке Chat (с date headers/spacers), а не в messages.
    final index = chatMessageAutoScrollIndexById[id];
    if (index == null || !chatScrollController.hasClients) return;
    _navJumpDepth++;
    try {
      _stopForeignScroll();
      // Далёкую цель сначала подматываем мгновенными jumpTo: пакетный
      // scrollToIndex анимирует весь путь и раскладывает каждый пузырь.
      await _bringIndexNear(index);
      if (!chatScrollController.hasClients) return;
      // scroll_to_index сам доводит до цели, даже если она ещё не построена.
      await chatScrollController.scrollToIndex(
        index,
        duration: const Duration(milliseconds: 300),
        preferPosition: AutoScrollPosition.middle,
      );
      if (centerBoundary) await _centerBoundary(id);
    } finally {
      _navJumpDepth--;
    }
  }

  /// Почти мгновенный прыжок к [target] + короткая доводка-анимация в конце.
  Future<void> _settle(double target) async {
    if (!chatScrollController.hasClients) return;
    final p = chatScrollController.position;
    final t = target.clamp(p.minScrollExtent, p.maxScrollExtent);
    final delta = t - p.pixels;
    if (delta.abs() < 1.0) return;
    const lead = 90.0;
    if (delta.abs() > lead) p.jumpTo(t - delta.sign * lead);
    await p.animateTo(t,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic);
  }

  /// Мгновенная подмотка к далёкому индексу без анимации через весь список.
  Future<void> _bringIndexNear(int index) async {
    final c = chatScrollController;
    if (!c.hasClients || c.isIndexStateInLayoutRange(index)) return;
    for (var i = 0; i < 40 && c.hasClients; i++) {
      if (c.isIndexStateInLayoutRange(index)) return;
      final keys = c.tagMap.keys.toList()..sort();
      if (keys.isEmpty) return;
      final nearest = (index - keys.first).abs() < (index - keys.last).abs()
          ? keys.first
          : keys.last;
      if ((index - nearest).abs() < 24) return; // близко — пакет доедет сам
      final ro = c.tagMap[nearest]?.context.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize) return;
      final viewport = RenderAbstractViewport.maybeOf(ro);
      if (viewport == null) return;
      final p = c.position;
      final count = chatMessageAutoScrollIndexById.length;
      final avg =
          count > 0 ? (p.maxScrollExtent + p.viewportDimension) / count : 160.0;
      final base =
          viewport.getOffsetToReveal(ro, index > nearest ? 1.0 : 0.0).offset;
      var target = (base + (index - nearest) * avg)
          .clamp(p.minScrollExtent, p.maxScrollExtent);
      if ((target - p.pixels).abs() < 1.0) {
        // оценка упёрлась в край — шагаем на вьюпорт в нужную сторону
        target = (p.pixels + p.viewportDimension * (index > nearest ? 1 : -1))
            .clamp(p.minScrollExtent, p.maxScrollExtent);
        if ((target - p.pixels).abs() < 1.0) return;
      }
      p.jumpTo(target);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Центрирует сам разделитель сцены: носитель может быть длиннее экрана.
  Future<void> _centerBoundary(String id) async {
    final ro = sceneBoundaryKeys[id]?.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(ro);
    if (viewport == null || !chatScrollController.hasClients) return;
    final p = chatScrollController.position;
    final target = viewport
        .getOffsetToReveal(ro, 0.5)
        .offset
        .clamp(p.minScrollExtent, p.maxScrollExtent);
    await _settle(target);
  }

  Future<void> _jumpAnchor(bool up) async {
    final ids = _anchors(); // newest-first
    if (ids.isEmpty) return;
    _show();
    final refIdx = _referenceIndex();
    if (refIdx == null) {
      // Позиция не определена — к краю в направлении нажатия, не к якорю.
      await _toEnds(up);
      return;
    }
    // Якоря строго старше/новее референса, ближайший первым.
    final candidates = up
        ? ids
            .where((id) => messages.indexWhere((m) => m.id == id) > refIdx)
            .toList()
        : ids.reversed
            .where((id) => messages.indexWhere((m) => m.id == id) < refIdx)
            .toList();
    if (candidates.isEmpty) {
      // Якорей в эту сторону нет — идём к физическому краю чата.
      // Раньше здесь прыгали к противоположному якорю (ids.first/ids.last),
      // из-за чего «вниз» ехало вверх и наоборот.
      await _toEnds(up);
      return;
    }
    final before = chatScrollController.hasClients
        ? chatScrollController.position.pixels
        : 0.0;
    for (final target in candidates) {
      await _jumpToMessage(target,
          centerBoundary: _mode == ChatNavMode.scenes);
      if (!chatScrollController.hasClients) return;
      if ((chatScrollController.position.pixels - before).abs() > 1.0) {
        return; // прыжок состоялся
      }
      // Цель у самого края списка: middle недостижим (clamp), позиция не
      // изменилась — пробуем следующий якорь в ту же сторону, иначе
      // кнопка «залипает» на одном месте.
    }
    await _toEnds(up);
  }

  // reversed-список: pixels=0 = низ (новые), maxScrollExtent = верх (старые).
  // К краям — мгновенным jumpTo с короткой доводкой-анимацией в конце.
  Future<void> _toEnds(bool up) async {
    if (!chatScrollController.hasClients) return;
    _show();
    _navJumpDepth++;
    try {
      _stopForeignScroll();
      if (up) {
        // maxScrollExtent у ленивого списка оценочный: прыгаем к оценке,
        // список раскладывает реальные сообщения у цели и уточняет оценку;
        // повторяем до сходимости. jumpTo НЕ раскладывает промежуточное.
        for (var i = 0; i < 80; i++) {
          if (!chatScrollController.hasClients) return;
          final pos = chatScrollController.position;
          final max = pos.maxScrollExtent;
          pos.jumpTo(max);
          await WidgetsBinding.instance.endOfFrame;
          if (!chatScrollController.hasClients) return;
          final q = chatScrollController.position;
          if ((q.maxScrollExtent - max).abs() < 0.5 &&
              (q.pixels - q.maxScrollExtent).abs() < 0.5) {
            break;
          }
        }
        if (!chatScrollController.hasClients) return;
        await _settle(chatScrollController.position.maxScrollExtent);
      } else {
        await _settle(chatScrollController.position.minScrollExtent); // 0 = низ
      }
    } finally {
      _navJumpDepth--;
    }
  }

  // Нажатия во время прыжка игнорируем: scroll_to_index сериализует вызовы
  // (co), и прыжок со «старой» целью из очереди выполнялся бы после текущего
  // — выглядело как «нажал вниз, поехало вверх».
  void _up() {
    if (chatNavJumpInProgress) return;
    _mode == ChatNavMode.ends ? _toEnds(true) : _jumpAnchor(true);
  }

  void _down() {
    if (chatNavJumpInProgress) return;
    _mode == ChatNavMode.ends ? _toEnds(false) : _jumpAnchor(false);
  }

  void _cycle() {
    setState(
      () => _mode =
          ChatNavMode.values[(_mode.index + 1) % ChatNavMode.values.length],
    );
    _show();
  }

  IconData get _modeIcon => switch (_mode) {
        ChatNavMode.ends => Icons.unfold_more_rounded,
        ChatNavMode.user => Icons.person_rounded,
        ChatNavMode.scenes => Icons.flag_rounded,
      };

  String _modeTip(BuildContext c) {
    final l10n = AppLocalizations.of(c)!;
    return switch (_mode) {
      ChatNavMode.ends => l10n.chatNavEnds,
      ChatNavMode.user => l10n.chatNavUser,
      ChatNavMode.scenes => l10n.chatNavScenes,
    };
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        _onScroll(n);
        return false;
      },
      child: Stack(
        children: [
          // Shield the chat from keyboard inset animations: only this
          // widget rebuilds when viewInsets change; widget.child is the
          // same instance, so Chat and its messages are not rebuilt.
          MediaQuery(
            data: MediaQuery.of(context).removeViewInsets(removeBottom: true),
            child: widget.child,
          ),
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(
                ignoring: !_visible,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _btn(Icons.keyboard_arrow_up_rounded, _up, scheme),
                      const SizedBox(height: 8),
                      _btn(
                        _modeIcon,
                        _cycle,
                        scheme,
                        tip: _modeTip(context),
                        active: true,
                      ),
                      const SizedBox(height: 8),
                      _btn(Icons.keyboard_arrow_down_rounded, _down, scheme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _btn(
    IconData icon,
    VoidCallback onTap,
    ColorScheme scheme, {
    String? tip,
    bool active = false,
  }) {
    final b = Material(
      color: (active ? scheme.primary : scheme.surfaceContainerHighest)
          .withAlpha(150),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            size: 26,
            color: active ? scheme.onPrimary : scheme.onSurface.withAlpha(220),
          ),
        ),
      ),
    );
    return tip == null ? b : Tooltip(message: tip, child: b);
  }
}
