import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import '../l10n/gen/app_localizations.dart';
import '../main.dart';
import '../worker/rp_scenes.dart';
import 'chat_nav.dart';

/// Разделитель завершённой сцены. Рисуется под сообщением-носителем саммари.
class SceneBoundary extends StatelessWidget {
  final types.Message message;
  const SceneBoundary({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final summary = sceneSummaryOf(message);
    if (summary == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final scenes = finishedScenesCached();
    final idx = scenes.indexWhere((s) => s.id == message.id);
    final scheme = Theme.of(context).colorScheme;
    final label = "${l10n.rpScene} ${idx < 0 ? '?' : idx + 1}";

    return KeyedSubtree(
      key: sceneBoundaryKeyFor(message.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Expanded(
                child:
                    Divider(color: scheme.outline.withAlpha(90), thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Tooltip(
                message: summary,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withAlpha(160),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outline.withAlpha(70)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.flag_rounded, size: 13, color: scheme.primary),
                      const SizedBox(width: 5),
                      Text(label,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface.withAlpha(200))),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
                child:
                    Divider(color: scheme.outline.withAlpha(90), thickness: 1)),
          ],
        ),
      ),
    );
  }
}

/// Оборачивает пузырь сообщения: добавляет разделитель под носителем саммари.
/// Пузырь выравнивается по автору и сохраняет свою ширину; на всю ширину
/// растягивается только разделитель. Ключи для навигации регистрирует navWrap.
Widget withSceneBoundary(types.Message message, Widget bubble) {
  if (sceneSummaryOf(message) == null) return bubble;
  final isUser = message.author.id == user.id;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: bubble,
      ),
      SceneBoundary(message: message),
    ],
  );
}
