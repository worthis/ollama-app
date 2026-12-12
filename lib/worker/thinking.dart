// Reasoning ("thinking") of models like DeepSeek-R1, Qwen3 or gpt-oss.
//
// Servers deliver it either in a separate field (Ollama's "thinking",
// OpenAI-style "reasoning_content") or inline in the answer wrapped in
// <think>...</think>. Both end up in the message metadata and are shown as a
// collapsible block above the answer; it is never sent back to the model.

import 'package:flutter/material.dart';

import 'package:ollama_app/l10n/gen/app_localizations.dart';

// ignore: depend_on_referenced_packages
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import 'haptic.dart';

final RegExp _thinkBlock =
    RegExp(r"<(think|thinking|thought)>([\s\S]*?)</\1>", caseSensitive: false);
final RegExp _thinkOpen =
    RegExp(r"<(think|thinking|thought)>", caseSensitive: false);
final RegExp _thinkClose =
    RegExp(r"</(think|thinking|thought)>", caseSensitive: false);

/// Splits reasoning off [text]: every complete <think|thinking|thought>
/// block anywhere in the answer, a block still open while streaming, and a
/// lone closing tag (some servers drop the opening one).
({String thinking, String answer}) splitThinking(String text) {
  final thoughts = <String>[];

  // all complete blocks, in order
  var answer = text.replaceAllMapped(_thinkBlock, (m) {
    final t = m.group(2)!.trim();
    if (t.isNotEmpty) thoughts.add(t);
    return "";
  });

  final open = _thinkOpen.firstMatch(answer);
  if (open != null) {
    // still streaming: everything after the opener is in-progress reasoning
    final t = answer.substring(open.end).trim();
    if (t.isNotEmpty) thoughts.add(t);
    answer = answer.substring(0, open.start);
  } else {
    // сервер потерял открывающий тег: одиночный закрывающий в начале ответа.
    // Не трогаем ответ, который просто упоминает тег (HTML и т.п.).
    final close = _thinkClose.firstMatch(answer);
    if (close != null && !answer.substring(0, close.start).contains("<")) {
      final t = answer.substring(0, close.start).trim();
      if (t.isNotEmpty) thoughts.add(t);
      answer = answer.substring(close.end);
    }
  }

  return (
    thinking: thoughts.join("\n\n"),
    answer: thoughts.isEmpty ? text : answer.trim(),
  );
}

String messageThinking(types.Message message) =>
    message.metadata?["thinking"]?.toString() ?? "";

int? messageThinkingMs(types.Message message) {
  final value = message.metadata?["thinkingMs"];
  return value is int ? value : int.tryParse(value?.toString() ?? "");
}

Map<String, dynamic>? thinkingMetadata(String thinking, int? thinkingMs) {
  if (thinking.trim().isEmpty) return null;
  return {
    "thinking": thinking,
    if (thinkingMs != null) "thinkingMs": thinkingMs
  };
}

/// Ids of messages whose reasoning is currently expanded.
final Set<String> _expanded = {};

/// Call this function once message generation is complete to collapse the reasoning block.
void collapseThinkingBlock(String messageId) {
  _expanded.remove(messageId);
}

/// Optional: collapses all blocks of reasoning (useful when clearing the chat).
void collapseAllThinkingBlocks() {
  _expanded.clear();
}

class ThinkingBlock extends StatefulWidget {
  final String messageId;
  final String thinking;
  final int? thinkingMs;
  final bool active; // still reasoning

  const ThinkingBlock(
      {super.key,
      required this.messageId,
      required this.thinking,
      required this.thinkingMs,
      required this.active});

  @override
  State<ThinkingBlock> createState() => _ThinkingBlockState();
}

class _ThinkingBlockState extends State<ThinkingBlock> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurface.withAlpha(150);
    final expanded = _expanded.contains(widget.messageId);

    String label;
    if (widget.active) {
      label = l10n.thinkingActive;
    } else if (widget.thinkingMs != null) {
      final seconds = (widget.thinkingMs! / 1000).round();
      label = seconds < 1
          ? l10n.thinkingDoneBrief
          : l10n.thinkingDoneSeconds(seconds);
    } else {
      label = l10n.thinkingDone;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              selectionHaptic();
              setState(() {
                if (!_expanded.remove(widget.messageId)) {
                  _expanded.add(widget.messageId);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                widget.active
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: muted))
                    : Icon(Icons.psychology_alt_rounded,
                        size: 16, color: muted),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        color: muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w500)),
                Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: muted),
              ]),
            ),
          ),
          if (expanded)
            Container(
              margin: const EdgeInsets.only(top: 4, left: 6),
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                  border: Border(
                      left: BorderSide(
                          color: colors.onSurface.withAlpha(50), width: 2))),
              child: Text(
                widget.thinking,
                style: TextStyle(
                  color: muted,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
