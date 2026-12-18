import 'dart:async';
import 'package:flutter/material.dart';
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

/// Очищает реестр при смене/сбросе чата, чтобы GlobalKey не копились.
void clearChatNavKeys() => chatNavKeys.clear();

/// Единый контроллер списка чата. Передаётся в Chat(scrollController: ...).
/// ChatState.dispose() сам освобождает переданный контроллер — отдельно
/// вызывать dispose() не нужно (иначе будет double dispose).
final AutoScrollController chatScrollController = AutoScrollController();

/// Пока идёт программный прыжок навигации, компенсация стриминга не должна
/// его прерывать (см. showAnswer в sender.dart).
bool chatNavJumpInProgress = false;

enum ChatNavMode { ends, user, scenes }

/// Оборачивает пузырь: регистрирует ключ (для навигации).
Widget navWrap(types.Message message, Widget bubble) {
  return KeyedSubtree(
    key: chatNavKeyFor(message.id),
    child: bubble,
  );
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

  /// Индекс сообщения в ЦЕНТРЕ экрана — именно туда scrollToIndex(middle)
  /// ставит цель. Ссылка для выбора следующего якоря должна совпадать с
  /// позицией после прыжка, иначе текущий якорь выбирается снова.
  int? _referenceIndex() {
    final overlay = context.findRenderObject();
    if (overlay is! RenderBox) return null;
    final centerY =
        overlay.localToGlobal(Offset.zero).dy + overlay.size.height / 2;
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

  Future<void> _jumpToMessage(String id) async {
    // Реальный индекс в списке Chat (с date headers/spacers), а не в messages.
    final index = chatMessageAutoScrollIndexById[id];
    if (index == null || !chatScrollController.hasClients) return;
    chatNavJumpInProgress = true;
    try {
      // scroll_to_index сам доводит до цели, даже если она ещё не построена:
      // шагает и раскладывает список, пока AutoScrollTag не появится.
      await chatScrollController.scrollToIndex(
        index,
        duration: const Duration(milliseconds: 300),
        preferPosition: AutoScrollPosition.middle,
      );
    } finally {
      chatNavJumpInProgress = false;
    }
  }

  Future<void> _jumpAnchor(bool up) async {
    final ids = _anchors(); // newest-first
    if (ids.isEmpty) return;
    _show();
    final refIdx = _referenceIndex() ?? 0;
    String? target;
    if (up) {
      // ближайший якорь СТАРШЕ сообщения в центре экрана
      for (final id in ids) {
        final i = messages.indexWhere((m) => m.id == id);
        if (i > refIdx) {
          target = id;
          break;
        }
      }
      target ??= ids.last;
    } else {
      // ближайший якорь НОВЕЕ сообщения в центре экрана
      for (final id in ids.reversed) {
        final i = messages.indexWhere((m) => m.id == id);
        if (i < refIdx) {
          target = id;
          break;
        }
      }
      target ??= ids.first;
    }
    await _jumpToMessage(target);
  }

  // reversed-список: pixels=0 = низ (новые), maxScrollExtent = верх (старые)
  Future<void> _toEnds(bool up) async {
    if (!chatScrollController.hasClients) return;
    _show();
    chatNavJumpInProgress = true;
    try {
      if (up) {
        // К самому старому элементу через индекс — не зависит от роста
        // maxScrollExtent во время стриминга.
        final indices = chatMessageAutoScrollIndexById.values;
        if (indices.isNotEmpty) {
          await chatScrollController.scrollToIndex(
            indices.reduce((a, b) => a > b ? a : b),
            duration: const Duration(milliseconds: 350),
            preferPosition: AutoScrollPosition.end, // верх экрана в reversed
          );
        }
      } else {
        await chatScrollController.animateTo(
          chatScrollController.position.minScrollExtent, // всегда 0 = низ
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    } finally {
      chatNavJumpInProgress = false;
    }
  }

  void _up() => _mode == ChatNavMode.ends ? _toEnds(true) : _jumpAnchor(true);
  void _down() =>
      _mode == ChatNavMode.ends ? _toEnds(false) : _jumpAnchor(false);

  void _cycle() {
    setState(() => _mode =
        ChatNavMode.values[(_mode.index + 1) % ChatNavMode.values.length]);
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
          widget.child,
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
                      _btn(_modeIcon, _cycle, scheme,
                          tip: _modeTip(context), active: true),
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

  Widget _btn(IconData icon, VoidCallback onTap, ColorScheme scheme,
      {String? tip, bool active = false}) {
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
          child: Icon(icon,
              size: 26,
              color:
                  active ? scheme.onPrimary : scheme.onSurface.withAlpha(220)),
        ),
      ),
    );
    return tip == null ? b : Tooltip(message: tip, child: b);
  }
}
