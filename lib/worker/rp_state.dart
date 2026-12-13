import 'dart:convert';

import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import '../main.dart';
import 'chat_store.dart';
import 'llm.dart';

/// A complete <state>...</state> block carrying a JSON scene snapshot.
final RegExp _stateBlock = RegExp(
  r'<state>([\s\S]*?)</state>',
  caseSensitive: false,
);

const String defaultStatePrompt =
    'IMPORTANT: At the very end of EVERY reply, you MUST append a '
    '<state>...</state> block containing a compact JSON object that snapshots '
    'the current scene ({params}). Keep the keys stable and update ONLY the '
    'values as the story progresses. If the current state is empty, create the '
    'initial snapshot from the scene so far. This block is HIDDEN from the '
    'user - never mention it in your reply.';

/// What the scene snapshot tracks when the chat has no custom list.
/// Users can change this per chat (RP panel > scene state parameters),
/// because the interesting aspects depend on the RP: appearance,
/// inventory, relationships, quest progress, ...
const String defaultStateParams =
    "location, time, characters' mood, characters' clothes, "
    "interactions between characters, inventory, relationships";

/// Template for the current chat's state prompt; defaults to a built-in one if not specified.
String chatStatePrompt() {
  final custom = findChat(chatUuid)?.statePrompt;
  if (custom != null && custom.trim().isNotEmpty) return custom.trim();
  return defaultStatePrompt;
}

/// The tracked aspects of the current chat; the built-in list when unset.
String chatStateParams() {
  final custom = findChat(chatUuid)?.stateParams;
  if (custom != null && custom.trim().isNotEmpty) return custom.trim();
  return defaultStateParams;
}

/// Instruction appended to the system prompt while a character card is
/// active, so the model keeps a hidden, up-to-date snapshot of the scene.
/// [params] lists the aspects to track (see [chatStateParams]).
String stateInstructionFor(String params) =>
    '\n\n${chatStatePrompt().replaceAll('{params}', params)}\n\n';

/// Команда принудительного обновления: передаёт текущий снимок и просит
/// сверить его с последними событиями и вернуть обновлённый блок.
String stateRefreshCommandFor(String params, Map<String, dynamic>? current) =>
    'This is the last saved scene state snapshot:\n'
    '<state>\n${jsonEncode(current ?? const <String, dynamic>{})}\n</state>\n\n'
    'Force-update this snapshot to match the CURRENT scene ($params). '
    'Re-check EVERY value against the conversation above; keep the keys '
    'stable and change ONLY what actually changed. If the snapshot is empty, '
    'create the initial one. Reply with ONLY a single <state>{...}</state> '
    'block containing the updated compact JSON object. '
    'No prose, NO explanation, nothing else.';

/// Whether the hidden scene snapshot is maintained. A card can be used for
/// non-RP purposes too ("translator", "editor", ...), so the state machinery
/// can be switched off in Settings > Behavior (prefs key "rpStateEnabled").
bool get rpStateEnabled => prefs?.getBool("rpStateEnabled") ?? true;

/// Обновляет ValueNotifier с текущим состоянием
void updateRpStateNotifier() {
  rpStateNotifier.value = currentState();
}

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
({String answer, Map<String, dynamic>? state}) splitState(
  String text, {
  bool streaming = false,
}) {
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
  updateRpStateNotifier();
}

/// Appends the current scene snapshot to the LAST user message, so the
/// model sees the latest state without it piling up in the chat.
/// It is appended as user content (tagged as system data), NOT inserted as
/// a mid-history "system" message: Qwen and other strict chat templates
/// (vLLM, LM Studio, llama.cpp OpenAI endpoints) only accept a system
/// message at the very start of the conversation.
void injectState(List<LlmMessage> history) {
  // Always anchor the <state> pattern while RP is active. With no current
  // snapshot (fresh chat or after a reset) inject an empty object so the
  // model still sees the exact tag format and initializes a new snapshot,
  // instead of mimicking the state-less history and dropping the block.
  final state = currentState() ?? const <String, dynamic>{};
  final lastUser = history.lastIndexWhere((m) => m.role == "user");
  if (lastUser < 0) return;
  
  final last = history[lastUser];
  history[lastUser] = LlmMessage(
    "user",
    "${last.content}\n\n"
    "<state>\n${jsonEncode(state)}\n</state>\n\n"
    "[System Note: the <state> block above is a hidden scene snapshot - "
    "system data, not user speech. Do NOT forget to add new <state> "
    "block according to the RULES! Do not forget information "
    "in <character_card> block.]",
    last.images,
  );
}

/// Newest message that can carry a state snapshot (any text message).
types.TextMessage? _newestText() {
  for (final m in messages) {
    if (m is types.TextMessage) return m;
  }
  return null;
}

/// Whether there is a message to attach an edited snapshot to.
bool get hasStateCarrier => _newestText() != null;

/// Applies an edited snapshot to the newest message, making it current.
/// Returns false when the chat has no text message yet.
bool applyStateEdit(Map<String, dynamic> state) {
  final m = _newestText();
  if (m == null) return false;
  attachState(m.id, state);
  return true;
}

/// Removes every stored snapshot, so the scene starts fresh.
void resetState() {
  for (var i = 0; i < messages.length; i++) {
    final m = messages[i];
    if (m is types.TextMessage && m.metadata?.containsKey("state") == true) {
      final meta = {...?m.metadata}..remove("state");
      messages[i] = m.copyWith(metadata: meta.isEmpty ? null : meta);
    }
  }
  updateRpStateNotifier();
}

/// Pretty-printed current snapshot for the viewer ("" when none).
String prettyState() {
  final s = currentState();
  if (s == null) return "";
  return const JsonEncoder.withIndent("  ").convert(s);
}

/// Parses an edited JSON object; null when invalid or not an object.
Map<String, dynamic>? parseState(String text) {
  try {
    final decoded = jsonDecode(text.trim());
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {}
  return null;
}
