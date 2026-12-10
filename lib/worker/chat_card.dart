import '../main.dart';

/// Получает карточку персонажа для конкретного чата
String? getChatCard(String uuid) {
  return prefs?.getString('chat_card_$uuid');
}

/// Сохраняет карточку персонажа для конкретного чата
void setChatCard(String uuid, String card) {
  if (card.trim().isEmpty) {
    prefs?.remove('chat_card_$uuid');
  } else {
    prefs?.setString('chat_card_$uuid', card);
  }
}