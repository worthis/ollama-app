// Scene summaries: compact the RP context without touching the chat.
//
// "End scene" summarizes everything from the previous summary (or the
// start of the chat) to the newest message. The text is stored in the
// metadata of the LAST message of the scene (key "sceneSummary") - the
// same pattern as the <state> snapshot. The chat is never cleared:
// getHistory() replaces finished scenes with one <story_so_far> block.

import 'dart:convert';

import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import 'package:ollama_app/l10n/gen/app_localizations.dart';

import '../main.dart';
import 'haptic.dart';
import 'llm.dart';
import 'rp_state.dart';
import 'setter.dart';
import 'thinking.dart';

/// Metadata key: a message carrying it is the last message of a finished
/// scene; the value is the summary text of that scene.
const String sceneSummaryKey = "sceneSummary";

/// Bumped whenever a summary is added, edited or removed (drawer rebuilds).
final ValueNotifier<int> rpScenesNotifier = ValueNotifier<int>(0);

String? sceneSummaryOf(types.Message m) {
  final s = m.metadata?[sceneSummaryKey];
  return (s is String && s.trim().isNotEmpty) ? s : null;
}

/// Finished scenes, oldest first.
List<({String id, String text})> finishedScenes() {
  final result = <({String id, String text})>[];
  for (final m in messages.reversed) {
    final s = sceneSummaryOf(m);
    if (s != null) result.add((id: m.id, text: s));
  }
  return result;
}

/// Newest text message = the end of the current scene.
String? newestTextId() {
  for (final m in messages) {
    if (m is types.TextMessage) return m.id;
  }
  return null;
}

/// The current scene has something new after the last summary.
bool get canEndScene {
  final id = newestTextId();
  if (id == null) return false;
  final m = messages.firstWhere((m) => m.id == id);
  return sceneSummaryOf(m) == null;
}

/// Messages of the scene ending at [carrierId], oldest first: the carrier
/// and everything older, up to (not including) the previous summary.
List<types.Message> sceneMessages(String carrierId) {
  final result = <types.Message>[];
  var collecting = false;
  for (final m in messages) {
    if (!collecting) {
      if (m.id == carrierId) {
        collecting = true;
        result.add(m);
      }
      continue;
    }
    if (sceneSummaryOf(m) != null) break; // previous scene's boundary
    result.add(m);
  }
  return result.reversed.toList();
}

/// Stores / replaces / removes (text == null or empty) a scene summary.
void setSceneSummary(String messageId, String? text) {
  final i = messages.indexWhere((m) => m.id == messageId);
  if (i == -1) return;
  final m = messages[i];
  if (m is! types.TextMessage) return;
  final meta = {...?m.metadata};
  final t = text?.trim();
  if (t == null || t.isEmpty) {
    meta.remove(sceneSummaryKey);
  } else {
    meta[sceneSummaryKey] = t;
  }
  messages[i] = m.copyWith(metadata: meta.isEmpty ? null : meta);
  rpScenesNotifier.value++;
}

/// Re-anchors a summary when its carrier message is deleted: the next
/// older text message becomes the boundary (merging into an older scene's
/// summary when it already has one), so the plot is never lost silently.
void reanchorSceneSummary(String deletedId) {
  final i = messages.indexWhere((m) => m.id == deletedId);
  if (i == -1) return;
  final s = sceneSummaryOf(messages[i]);
  if (s == null) return;
  for (var j = i + 1; j < messages.length; j++) {
    final m = messages[j];
    if (m is! types.TextMessage) continue;
    final older = sceneSummaryOf(m);
    setSceneSummary(m.id, older == null ? s : "$older\n\n$s");
    return;
  }
}

String sceneSummarySystemPrompt() =>
    'You are a summarizer for a roleplay session. Summarize ONLY the new '
    'scene given by the user, in the same language as the scene, third '
    'person, past tense. Keep: key events and their order, decisions and '
    'agreements, new facts about characters and the world, names, numbers, '
    'items, emotions shifts, unresolved threads and promises. Earlier '
    'events are already summarized - do not repeat them. Drop small talk '
    'and repetitions. 150-300 words. Plain text, no markdown, no headings, '
    'no comments - output ONLY the summary.';

/// Hidden side request (like refreshSceneState): nothing is added to the chat.
Future<String> _requestSceneSummary(String carrierId) async {
  final lines = <String>[];
  for (final m in sceneMessages(carrierId)) {
    if (m is types.TextMessage) {
      final who = m.author.id == user.id ? "Player" : "Character";
      lines.add("$who: ${splitState(m.text).answer}");
    } else if (m is types.ImageMessage) {
      lines.add("<image attached>");
    } else if (m is types.FileMessage) {
      lines.add("<file attached: ${m.name}>");
    }
  }
  final prev = finishedScenes()
      .where((s) => s.id != carrierId)
      .map((s) => s.text)
      .join("\n\n");
  final state = currentState();
  final resp = await chatComplete(model: model!, messages: [
    LlmMessage("system", sceneSummarySystemPrompt()),
    LlmMessage(
        "user",
        [
          if (prev.isNotEmpty)
            "Earlier scenes (already summarized, do not repeat):\n$prev",
          if (state != null)
            "Current scene state (for factual accuracy):\n${jsonEncode(state)}",
          "Scene to summarize:\n${lines.join("\n\n")}",
        ].join("\n\n")),
  ]);
  // strip reasoning and any accidental <state> block from the answer
  return splitState(splitThinking(resp).answer).answer.trim();
}

/// (Re)builds the summary of the scene ending at [carrierId].
/// On failure the previous summary (if any) is kept.
Future<bool> summarizeScene(
    BuildContext context, Function setState, String carrierId) async {
  selectionHaptic();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (!chatAllowed || model == null || chatUuid == null) return false;
  final uuid = chatUuid!;
  chatAllowed = false;
  setState(() {});
  try {
    final text = await _requestSceneSummary(carrierId);
    if (text.isEmpty) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.rpSceneFailed), showCloseIcon: true));
      return false;
    }
    setSceneSummary(carrierId, text);
    saveChat(uuid, setState);
    setState(() {});
    messenger.showSnackBar(
        SnackBar(content: Text(l10n.rpSceneDone), showCloseIcon: true));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(
        content: Text(e.toString()),
        duration: const Duration(seconds: 8),
        showCloseIcon: true));
    return false;
  } finally {
    chatAllowed = true;
    setState(() {});
  }
}

/// "End scene" button: summarize the current scene, return its carrier id.
Future<String?> endScene(BuildContext context, Function setState) async {
  final l10n = AppLocalizations.of(context)!;
  final id = newestTextId();
  if (id == null || !canEndScene) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.rpSceneNothing), showCloseIcon: true));
    return null;
  }
  return await summarizeScene(context, setState, id) ? id : null;
}
