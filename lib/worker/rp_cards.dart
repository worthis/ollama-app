// Multiple RP cards per chat.
//
// A chat can hold any number of cards: general rules, world description,
// one card per character, ... Each card has a title (for the panel) and a
// text (what the model sees). The list is stored as JSON in ChatInfo.cards;
// the combined text of all cards is mirrored into the legacy ChatInfo.card
// field so exports remain readable by older app versions.
//
// A chat without stored cards falls back to its legacy single `card` (chats
// created before multi-card support), and a chat without any card falls
// back to the global card (see activeCard() in sender.dart).

import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'chat_store.dart';

class RpCard {
  final String id;
  String title;
  String text;

  RpCard({String? id, this.title = "", this.text = ""})
      : id = id ?? const Uuid().v4();

  factory RpCard.fromMap(Map map) => RpCard(
      id: map["id"]?.toString(),
      title: map["title"]?.toString() ?? "",
      text: map["text"]?.toString() ?? "");

  Map<String, dynamic> toMap() => {"id": id, "title": title, "text": text};

  bool get isEmpty => text.trim().isEmpty;
}

/// Parses the stored JSON card list. Broken JSON falls back to the legacy
/// single card, so a damaged entry never loses the character entirely.
List<RpCard> parseCards(String? json, {String? legacy}) {
  if (json != null && json.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(RpCard.fromMap)
            .where((c) => !c.isEmpty || c.title.trim().isNotEmpty)
            .toList();
      }
    } catch (_) {}
  }
  if (legacy != null && legacy.trim().isNotEmpty) {
    return [RpCard(text: legacy)];
  }
  return [];
}

/// The cards of chat [uuid]; empty when the chat has none.
List<RpCard> chatCards(String? uuid) {
  final chat = findChat(uuid);
  if (chat == null) return [];
  return parseCards(chat.cards, legacy: chat.card);
}

/// The stored form of a card list; null when the list is empty.
String? encodeCards(List<RpCard> cards) => cards.isEmpty
    ? null
    : jsonEncode(cards.map((c) => c.toMap()).toList());

/// The combined text sent to the model (and mirrored into the legacy
/// `card` field). Titled cards get a markdown heading so the model can
/// tell the characters / rule blocks apart. Null when nothing is left.
String? combinedCardText(List<RpCard> cards) {
  final parts = <String>[];
  for (final card in cards) {
    if (card.isEmpty) continue;
    final title = card.title.trim();
    final text = card.text.trim();
    parts.add(title.isEmpty ? text : "## $title\n$text");
  }
  return parts.isEmpty ? null : parts.join("\n\n");
}

/// Persists the card list of chat [uuid], keeping the legacy single-card
/// field in sync for older versions and exports.
void saveChatCards(String uuid, List<RpCard> cards) =>
    setChatCards(uuid, encodeCards(cards), combinedCardText(cards));
