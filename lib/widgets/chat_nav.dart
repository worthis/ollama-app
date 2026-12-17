import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import '../l10n/gen/app_localizations.dart';
import '../main.dart';
import '../worker/rp_scenes.dart';

/// Реестр ключей сообщений для точной доводки прыжков.
final Map<String, GlobalKey> chatNavKeys = {};
GlobalKey chatNavKeyFor(String id) =>
    chatNavKeys.putIfAbsent(id, () => GlobalKey());

/// Очищает реестр при смене/сбросе чата, чтобы GlobalKey не копились.
void clearChatNavKeys() => chatNavKeys.clear();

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
  // ВАЖНО: ScrollNotification.metrics — это FixedScrollMetrics (снимок через
  // copyWith()), а НЕ живой ScrollPosition. Проверка `metrics is ScrollPosition`
  // всегда false — раньше _pos оставался null и все режимы молчали.
  // Живую позицию берём из Scrollable по контексту уведомления.
  BuildContext? _scrollContext;
  bool _visible = false;
  ChatNavMode _mode = ChatNavMode.ends;
  Timer? _hide;

  ScrollPosition? get _position {
    final ctx = _scrollContext;
    if (ctx == null || !ctx.mounted) return null;
    return Scrollable.maybeOf(ctx, axis: Axis.vertical)?.position;
  }

  void _onScroll(ScrollNotification n) {
    // depth != 0 — вложенные скроллы (горизонтальные блоки кода и т.п.)
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    _scrollContext = n.context;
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

  // reversed-список: pixels=0 = низ (новые), maxScrollExtent = верх (старые)
  void _toEnds(bool up) {
    final p = _position;
    if (p == null) return;
    _show();
    p.animateTo(up ? p.maxScrollExtent : p.minScrollExtent,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic);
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

  void _jumpAnchor(bool up) {
    final p = _position;
    if (p == null) return;
    final ids = _anchors(); // newest-first
    if (ids.isEmpty) return;
    _show();
    // текущая позиция в долях от низа
    final frac = p.maxScrollExtent <= 0 ? 0.0 : p.pixels / p.maxScrollExtent;
    final approxIdx = (frac * (messages.length - 1)).round();
    // ищем ближайший якорь выше/ниже текущего
    String? target;
    if (up) {
      for (final id in ids) {
        final i = messages.indexWhere((m) => m.id == id);
        if (i > approxIdx) {
          target = id;
          break;
        }
      }
      target ??= ids.last;
    } else {
      for (final id in ids.reversed) {
        final i = messages.indexWhere((m) => m.id == id);
        if (i < approxIdx) {
          target = id;
          break;
        }
      }
      target ??= ids.first;
    }
    _jumpToMessage(target, p);
  }

  Future<void> _jumpToMessage(String id, ScrollPosition p) async {
    final i = messages.indexWhere((m) => m.id == id);
    if (i < 0) return;
    // Грубая оценка смещения, затем доводка ensureVisible. Цель может быть
    // ещё не построена (вне cacheExtent) — шагаем на экран в нужную сторону
    // и пробуем снова, иначе прыжок молча срывается.
    var est = messages.length <= 1
        ? 0.0
        : p.maxScrollExtent * i / (messages.length - 1);
    for (var attempt = 0; attempt < 5; attempt++) {
      await p.animateTo(est.clamp(p.minScrollExtent, p.maxScrollExtent),
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      if (!mounted) return;
      final ctx = chatNavKeys[id]?.currentContext;
      if (ctx != null && ctx.mounted) {
        await Scrollable.ensureVisible(ctx,
            alignment: 0.15, duration: const Duration(milliseconds: 200));
        return;
      }
      final approxIdx = p.maxScrollExtent <= 0
          ? 0.0
          : p.pixels / p.maxScrollExtent * (messages.length - 1);
      est = p.pixels +
          (i > approxIdx ? p.viewportDimension : -p.viewportDimension);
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
