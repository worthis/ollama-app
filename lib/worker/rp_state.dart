import 'dart:convert';

import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import '../main.dart';
import 'llm.dart';

/// A complete <state>...</state> block carrying a JSON scene snapshot.
final RegExp _stateBlock =
    RegExp(r'<state>([\s\S]*?)</state>', caseSensitive: false);

/// Instruction appended to the system prompt while a character card is
/// active, so the model keeps a hidden, up-to-date snapshot of the scene.
const String stateInstruction =
    'At the very end of every reply, append a <state>...</state> block '
    "containing a compact JSON object that snapshots the current scene "
    "(for example: location, time, characters' mood, inventory, "
    'relationships). Keep the keys stable and update only the values as the '
    'story progresses. This block is hidden from the user; never mention it '
    'in the reply itself.';

/// Whether the hidden scene snapshot is maintained. A card can be used for
/// non-RP purposes too ("translator", "editor", ...), so the state machinery
/// can be switched off in Settings > Behavior (prefs key "rpStateEnabled").
bool get rpStateEnabled => prefs?.getBool("rpStateEnabled") ?? true;

/// Splits a raw answer into the visible text and an optional state snapshot.
///
/// Every complete <state>...</state> block is removed from the text and the
/// last valid JSON object becomes the new snapshot. An unfinished block
/// (still streaming) is hidden from the answer as well; with [streaming]
/// even a partially streamed opening tag ("<", "<st", ...) at the very end
/// is hidden, so the block never flickers in the chat. Call it once more
/// with [streaming] = false when the answer is complete: a trailing partial
/// tag that never became a block is then shown as the literal text it is.
/// Invalid JSON is ignored, so a malformed block never breaks the previous
/// state.
({String answer, Map<String, dynamic>? state}) splitState(String text,
    {bool streaming = false}) {
  Map<String, dynamic>? state;
  var answer = text.replaceAllMapped(_stateBlock, (m) {
    try {
      final decoded = jsonDecode(m.group(1)!.trim());
      if (decoded is Map) state = Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Invalid JSON: keep the previous snapshot, just hide the block.
    }
    return '';
  });
  final open = answer.toLowerCase().lastIndexOf('<state>');
  if (open >= 0) {
    answer = answer.substring(0, open);
  } else if (streaming) {
    // hide a partially streamed opening tag at the end of the answer
    const tag = '<state>';
    final lower = answer.toLowerCase();
    for (var len = tag.length - 1; len > 0; len--) {
      if (lower.endsWith(tag.substring(0, len))) {
        answer = answer.substring(0, answer.length - len);
        break;
      }
    }
  }
  return (answer: answer.trim(), state: state);
}

/// The visible part of a stored message: without any <state> block.
/// Used by the chat view (and useful for copy / read-aloud) for older
/// messages that kept the block inline in their text.
String stripState(String text) => splitState(text).answer;

/// Current state = most recent snapshot in message metadata.
/// Messages are stored newest-first, so we iterate from the start.
Map<String, dynamic>? currentState() {
  for (final m in messages) {
    final s = m.metadata?["state"];
    if (s is Map) return Map<String, dynamic>.from(s);
  }
  return null;
}

/// Attaches a state snapshot to a specific message, keeping its other
/// fields (reasoning, usage statistics, ...) intact.
void attachState(String messageId, Map<String, dynamic> state) {
  final i = messages.indexWhere((m) => m.id == messageId);
  if (i == -1) return;
  final m = messages[i];
  if (m is! types.TextMessage) return;
  messages[i] = m.copyWith(metadata: {...?m.metadata, "state": state});
}

/// Injects the current state into the history before the last user message,
/// so the model sees the latest snapshot without it piling up in the chat.
void injectState(List<LlmMessage> history) {
  final state = currentState();
  if (state == null || state.isEmpty) return;

  final lastUser = history.lastIndexWhere((m) => m.role == "user");
  if (lastUser >= 0) {
    history.insert(
      lastUser,
      LlmMessage("system", "<state>\n${jsonEncode(state)}\n</state>"),
    );
  }
}
