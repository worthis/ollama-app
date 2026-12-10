import 'dart:convert';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import '../main.dart';
import 'llm.dart';

/// Current state = most recent snapshot in message metadata.
/// Messages are stored newest-first, so we iterate from the start.
Map<String, dynamic>? currentState() {
  for (final m in messages) {
    final s = m.metadata?["state"];
    if (s is Map) return Map<String, dynamic>.from(s);
  }
  return null;
}

/// Attaches a state snapshot to a specific message.
void attachState(String messageId, Map<String, dynamic> state) {
  final i = messages.indexWhere((m) => m.id == messageId);
  if (i == -1) return;
  final m = messages[i];
  if (m is! types.TextMessage) return;
  
  final newMetadata = {...?m.metadata, "state": state};
  messages[i] = types.TextMessage(
    author: m.author,
    id: m.id,
    text: m.text,
    createdAt: m.createdAt,
    metadata: newMetadata,
  );
}

/// Injects current state into the history before the last user message.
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