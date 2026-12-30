import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'rp_scenes.dart';
import 'rp_state.dart';
import 'rp_cards.dart';
import 'chat_store.dart';
import 'composer.dart';
import 'haptic.dart';
import 'llm.dart';
import 'servers.dart';
import 'setter.dart';
import 'thinking.dart';
import '../main.dart';
import '../widgets/chat_nav.dart';

import 'package:ollama_app/l10n/gen/app_localizations.dart';

import 'package:uuid/uuid.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

/// Id of the assistant message that is currently streaming, if any.
String? streamingMessageId;

/// The character card that applies to the current chat: the combined text
/// of the chat's own RP cards. Returns null when neither is set.
String? activeCard() {
  final chatCard = combinedCardText(chatCards(chatUuid));
  if (chatCard != null) return chatCard;
  return null;
}

String systemPrompt([String? addToSystem]) {
  final parts = <String>[];
  final card = activeCard();

  // Global default instruction applies to PLAIN chats only: in an RP chat,
  // or whenever a card is active, it would fight the character/rules.
  if (!chatRpMode(chatUuid) && card == null) {
    final global = prefs?.getString("system")?.trim();
    if (global != null && global.isNotEmpty) parts.add(global);
  }

  // The card is content, not a mode switch: sent even in a non-RP chat.
  if (card != null) {
    parts.add("<character_card>\n$card\n</character_card>");
  }

  // RP machinery follows the per-chat RP mode, NOT the presence of a card.
  if (chatRpMode(chatUuid)) {
    parts.add(stateInstructionFor(chatStateParams()));
  }

  if (prefs?.getBool("noMarkdown") ?? false) {
    parts.add(
        "You must not use markdown or any other formatting language in any way!");
  }

  if (addToSystem != null && addToSystem.trim().isNotEmpty) {
    parts.add(addToSystem);
  }

  return parts.join("\n\n");
}

Future<String> _imageBase64(types.ImageMessage message) async {
  if (message.uri.startsWith("data:")) {
    return message.uri.substring(message.uri.indexOf(",") + 1);
  }
  return base64.encode(await File(message.uri).readAsBytes());
}

/// Builds the request history from the visible chat ([messages] is stored
/// newest first). Images and files are attached to the user message that
/// follows them.
Future<List<LlmMessage>> getHistory(
    [String? addToSystem, bool injectRpState = true]) async {
  final bool rpActive = chatRpMode(chatUuid);
  final bool rpState = rpActive;

  // System message is sent only when there is something to put in it.
  final sys = systemPrompt(addToSystem);
  final List<LlmMessage> history = [
    if (sys.trim().isNotEmpty) LlmMessage("system", sys),
  ];

  // Imported backstory goes first, then this chat's finished scenes.
  final backstory = rpActive ? findChat(chatUuid)?.backstory?.trim() : null;
  final hasBackstory = backstory != null && backstory.isNotEmpty;
  final scenes =
      rpActive ? finishedScenes() : const <({String id, String text})>[];
  if (hasBackstory || scenes.isNotEmpty) {
    final buf = StringBuffer("<story_so_far>\n");
    if (hasBackstory) {
      buf.writeln("## Prologue (earlier story, imported)\n$backstory\n");
    }
    for (var i = 0; i < scenes.length; i++) {
      buf.writeln("## Scene ${i + 1}\n${scenes[i].text}\n");
    }
    buf.write("</story_so_far>");
    if (history.isNotEmpty && history.first.role == "system") {
      history[0] = LlmMessage("system", "${history[0].content}\n\n$buf");
    } else {
      history.insert(0, LlmMessage("system", buf.toString()));
    }
  }
  // Backstory is NOT a cut boundary: every real message stays in context.
  final summarizedCut = scenes.isEmpty ? null : scenes.last.id;
  bool inSummarized = summarizedCut != null;

  List<String> images = [];
  List<types.FileMessage> files = [];

  String withFiles(String text) {
    if (files.isEmpty) return text;
    final buffer = StringBuffer();
    for (final file in files) {
      buffer.writeln("<file name=\"${file.name}\">");
      buffer.writeln(file.metadata?["text"]?.toString() ?? "");
      buffer.writeln("</file>");
      buffer.writeln();
    }
    buffer.write(text);
    return buffer.toString();
  }

  for (final message in messages.reversed) {
    if (inSummarized) {
      if (message.id == summarizedCut) inSummarized = false;
      continue;
    }
    if (message is types.ImageMessage) {
      try {
        images.add(await _imageBase64(message));
      } catch (_) {}
    } else if (message is types.FileMessage) {
      files.add(message);
    } else if (message is types.TextMessage) {
      if (message.author.id == user.id) {
        history.add(LlmMessage("user", withFiles(message.text), images));
        images = [];
        files = [];
      } else {
        history.add(LlmMessage(
            "assistant", splitState(splitThinking(message.text).answer).answer));
      }
    }
  }
  if (images.isNotEmpty || files.isNotEmpty) {
    history.add(LlmMessage("user", withFiles(""), images));
  }

  if (injectRpState && rpState) injectState(history);

  return history;
}

/// The stored chat [uuid] as plain role/content pairs, for title generation.
Future<List> getHistoryString([String? uuid]) async {
  uuid ??= chatUuid!;
  final List messages = (await chatMessages(uuid))
      .map((m) => {
            "role": m.role,
            "content": m.content,
            if (m.type != messageText) "type": m.type,
            if (m.name != null) "name": m.name
          })
      .toList();

  if (messages.isNotEmpty && messages[0]["role"] == "system") {
    messages.removeAt(0);
  }
  for (var i = 0; i < messages.length; i++) {
    if (messages[i]["type"] == "image") {
      messages[i] = {
        "role": messages[i]["role"]!,
        "content": "<${messages[i]["role"]} inserted an image>"
      };
    } else if (messages[i]["type"] == "file") {
      messages[i] = {
        "role": messages[i]["role"]!,
        "content": "<${messages[i]["role"]} attached ${messages[i]["name"]}>"
      };
    }
  }

  return messages;
}

Future<String> getTitleAi(List history) async {
  var title = await chatComplete(model: model!, messages: [
    const LlmMessage("system",
        "Generate a three to six word title for the conversation provided by the user. If an object or person is very important in the conversation, put it in the title as well; keep the focus on the main subject. You must not put the assistant in the focus and you must not put the word 'assistant' in the title! Do preferably use title case. Use a formal tone, don't use dramatic words, like 'mystery' Use spaces between words, do not use camel case! You must not use markdown or any other formatting language! You must not use emojis or any other symbols! You must not use general clauses like 'assistance', 'help' or 'session' in your title! \n\n~~User Introduces Themselves~~ -> User Introduction\n~~User Asks for Help with a Problem~~ -> Problem Help\n~~User has a _**big**_ Problem~~ -> Big Problem"),
    LlmMessage("user", "```\n${jsonEncode(history)}\n```")
  ]);
  title = title.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), "");
  title = title.replaceAll("\n", " ");

  var terms = [
    "\"",
    "'",
    "*",
    "_",
    ".",
    ",",
    "!",
    "?",
    ":",
    ";",
    "(",
    ")",
    "[",
    "]",
    "{",
    "}"
  ];
  for (var i = 0; i < terms.length; i++) {
    title = title.replaceAll(terms[i], "");
  }

  title = title.replaceAll(RegExp(r'<.*?>', dotAll: true), "");
  if (title.split(":").length == 2) {
    title = title.split(":")[1];
  }

  while (title.contains("  ")) {
    title = title.replaceAll("  ", " ");
  }
  return title.trim();
}

Future<void> setTitleAi(List history, String uuid) async {
  try {
    var title = await getTitleAi(history);
    if (title.isEmpty) return;
    renameChat(uuid, title);
  } catch (_) {}
}

/// Sends [value] (plus [attachments]) and streams the answer into the chat.
///
/// If the request fails before any answer arrived, the message is taken out
/// of the chat again and put back into the input field together with its
/// attachments, and a snackbar offers to retry. Nothing the user wrote is
/// lost.
Future<String> send(String value, BuildContext context, Function setState,
    {void Function(String currentText, bool done)? onStream,
    String? addToSystem,
    List<PendingAttachment> attachments = const []}) async {
  selectionHaptic();
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final bool fromComposer = onStream == null;

  void abort(String text) {
    messenger.showSnackBar(SnackBar(content: Text(text), showCloseIcon: true));
    if (onStream != null) onStream("", true);
  }

  if (modelServer == null) {
    abort(llmServers.isEmpty ? l10n.noHostSelected : l10n.modelServerMissing);
    return "";
  }
  if (!chatAllowed || model == null) {
    if (model == null) {
      abort(l10n.noModelSelected);
    } else if (onStream != null) {
      onStream("", true);
    }
    return "";
  }

  if (value.trim().isEmpty && attachments.isEmpty) {
    if (onStream != null) onStream("", true);
    return "";
  }

  // the composer's text and attachments now belong to this request
  if (fromComposer) {
    inputController.clear();
    pendingAttachments = [];
    refreshComposer?.call();
  }

  bool newChat = false;
  if (chatUuid == null) {
    newChat = true;
    chatUuid = const Uuid().v4();
    createChat(chatUuid!, l10n.newChatTitle);
  }
  final String uuid = chatUuid!;

  // attachments can be sent without any text
  final List<types.Message> sentMessages = [
    ...attachments.map((a) => a.toMessage()),
    if (value.trim().isNotEmpty)
      types.TextMessage(
          author: user,
          id: const Uuid().v4(),
          createdAt: DateTime.now().millisecondsSinceEpoch,
          text: value.trim())
  ];
  for (final message in sentMessages) {
    messages.insert(0, message);
  }

  invalidateSceneSummaries();
  chatAllowed = false;
  setState(() {});
  final history = await getHistory(addToSystem);
  saveChat(uuid, setState);

  final String newId = const Uuid().v4();
  final int answerCreatedAt = DateTime.now().millisecondsSinceEpoch;
  streamingMessageId = newId;
  setState(() {});

  final bool streamUi =
      (prefs!.getString("requestType") ?? "stream") == "stream";
  String raw = ""; // answer as streamed, may contain inline  tags
  String fieldThinking = ""; // reasoning delivered in its own field
  String text = "";
  String thinking = "";
  Map<String, dynamic>? latestState; // last valid RP scene snapshot
  final stopwatch = Stopwatch();
  int? thinkingMs;
  String? error;
  // statistics shown by the message's info button
  final String usedModel = model!;
  final String usedProvider = modelServer!.id;
  final String usedServer = modelServer!.displayName;
  final clock = Stopwatch()..start();
  int lastUiMs = 0;
  int? firstTokenMs;
  Map<String, dynamic> serverUsage = {};

  void update({bool streaming = true}) {
    final split = splitThinking(raw);
    final stateSplit = splitState(split.answer, streaming: streaming);
    text = stateSplit.answer;
    if (stateSplit.state != null) latestState = stateSplit.state;
    thinking = [fieldThinking.trim(), split.thinking]
        .where((t) => t.isNotEmpty)
        .join("\n\n");
    if (thinking.isNotEmpty && !stopwatch.isRunning && thinkingMs == null) {
      stopwatch.start();
    }
    if (text.trim().isNotEmpty && stopwatch.isRunning) {
      stopwatch.stop();
      thinkingMs = stopwatch.elapsedMilliseconds;
    }
  }

  Map<String, dynamic> usage({required bool stopped}) => {
        "model": usedModel,
        "provider": usedProvider,
        "server": usedServer,
        ...serverUsage,
        if (firstTokenMs != null) "firstTokenMs": firstTokenMs,
        "totalMs": clock.elapsedMilliseconds,
        if (stopped) "stopped": true,
      };

  void showAnswer({bool done = false, bool stopped = false}) {
    if (done && stopwatch.isRunning) {
      stopwatch.stop();
      thinkingMs = stopwatch.elapsedMilliseconds;
    }
    if (chatUuid != uuid) return;

    // Высота пузыря ДО обновления — для компенсации скролла.
    double? oldHeight;
    final oldRo = chatNavKeys[newId]?.currentContext?.findRenderObject();
    if (oldRo is RenderBox && oldRo.hasSize) oldHeight = oldRo.size.height;

    final updated = types.TextMessage(
        author: assistant,
        id: newId,
        createdAt: answerCreatedAt,
        text: text,
        metadata: {
          ...?thinkingMetadata(thinking, thinkingMs),
          if (done) "usage": usage(stopped: stopped)
        });
    final i = messages.indexWhere((m) => m.id == newId);
    if (i >= 0) {
      messages[i] = updated; // на месте, без remove+insert
    } else {
      messages.insert(0, updated);
    }

    // Список reversed: растущий ответ внизу сдвигает читаемую историю вверх.
    // Если пользователь ушёл выше стрима — держим его позицию (pixels += delta).
    final h = oldHeight;
    if (h != null && !done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (chatNavJumpInProgress || !chatScrollController.hasClients) return;
        final ro = chatNavKeys[newId]?.currentContext?.findRenderObject();
        if (ro is! RenderBox || !ro.hasSize) return;
        final delta = ro.size.height - h;
        final p = chatScrollController.position;
        if (delta > 0 && p.pixels > h + 8) {
          chatScrollController.jumpTo(
              (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent));
        }
      });
    }
  }

  try {
    // Параметры генерации из настроек. По умолчанию выключено, чтобы не
    // навязывать серверу свои значения. num_ctx НЕ передаём: контекст
    // задаётся на сервере (см. settingsNumCtxDescription).
    Map<String, dynamic>? options;
    if (prefs?.getBool("useCustomParams") ?? false) {
      options = {
        "temperature": prefs?.getDouble("temperature") ?? 1.0,
        "top_p": prefs?.getDouble("topP") ?? 0.95,
        "top_k": prefs?.getInt("topK") ?? 40,
        "min_p": prefs?.getDouble("minP") ?? 0.05,
        "repeat_penalty": prefs?.getDouble("repeatPenalty") ?? 1.05,
        // 0 = server default; >0 caps the answer length (OpenAI max_tokens)
        if ((prefs?.getInt("numPredict") ?? 0) > 0)
          "num_predict": prefs!.getInt("numPredict"),
      };
    }

    await for (final delta
        in chatStream(model: model!, messages: history, options: options)) {
      if (delta.usage != null) serverUsage = delta.usage!;
      if (firstTokenMs == null &&
          (delta.content.isNotEmpty || delta.thinking.isNotEmpty)) {
        firstTokenMs = clock.elapsedMilliseconds;
      }
      raw += delta.content;
      fieldThinking += delta.thinking;
      if (clock.elapsedMilliseconds - lastUiMs >= 80) {
        lastUiMs = clock.elapsedMilliseconds;
        update();
        if (streamUi) {
          showAnswer();
          if (onStream != null) onStream(text, false);
          setState(() {});
        }
      }
    }
    if (streamUi) {
      lightHaptic();
    }
  } catch (e) {
    error = e.toString();
  }
  // the stream is over: a trailing partial "<state" prefix (if any) never
  // became a block, so it is literal text - show it again
  final bool cancelled = generationCancelled;
  update(streaming: cancelled || error != null);
  clock.stop();
  streamingMessageId = null;
  chatAllowed = true;

  if (text.trim().isEmpty && (error != null || cancelled)) {
    // nothing came back: undo the send and give the text back
    messages.removeWhere(
        (m) => m.id == newId || sentMessages.any((s) => s.id == m.id));
    if (messages.isEmpty && chatUuid == uuid) {
      removeChat(uuid);
      chatUuid = null;
    } else {
      saveChat(uuid, setState);
    }

    if (fromComposer) {
      inputController.text = value;
      inputController.selection =
          TextSelection.collapsed(offset: inputController.text.length);
      pendingAttachments = [...attachments, ...pendingAttachments];
      refreshComposer?.call();
    }
    setState(() {});

    if (error != null) {
      messenger.showSnackBar(SnackBar(
          content: Text(error),
          duration: const Duration(seconds: 12),
          showCloseIcon: true,
          action: fromComposer
              ? SnackBarAction(
                  label: l10n.retry,
                  onPressed: () {
                    if (!chatAllowed) return;
                    final retryAttachments = [...pendingAttachments];
                    final retryText = inputController.text.trim();
                    if (retryText.isEmpty && retryAttachments.isEmpty) {
                      return;
                    }
                    send(retryText, mainContext ?? context, setState,
                        attachments: retryAttachments);
                  })
              : null));
    }
    if (onStream != null) onStream("", true);
    return "";
  }

  // got an answer (possibly partial)
  showAnswer(done: true, stopped: cancelled || error != null);
  if (latestState != null) attachState(newId, latestState!);
  collapseThinkingBlock(newId);
  updateRpStateNotifier();
  if (onStream != null) onStream(text, true);
  saveChat(uuid, setState);
  setState(() {});
  heavyHaptic();

  // RP: блок <state> был, но JSON битый -> чиним фоновым запросом, чат не блокируем.
  if (latestState == null && !cancelled && chatRpMode(uuid)) {
    final broken = lastStateBlockRaw(splitThinking(raw).answer);
    if (broken != null && parseState(broken) == null) {
      repairStateJson(broken, text).then((repaired) {
        if (repaired != null && chatUuid == uuid) {
          // чат мог смениться за время запроса
          attachState(newId, repaired);
          saveChat(uuid, setState);
          setState(() {});
        }
      });
    }
  }

  if (error != null) {
    messenger.showSnackBar(SnackBar(
        content: Text(error),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  } else if (serverUsage["doneReason"] == "length") {
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.answerTruncated),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  }

  if (newChat && (prefs!.getBool("generateTitles") ?? true)) {
    void setTitle() async {
      await setTitleAi(await getHistoryString(uuid), uuid);
      setState(() {});
    }

    setTitle();
  }

  return text;
}

/// Regenerates the last assistant answer in place. The previous answer is
/// removed (its scene snapshot rolls back to the previous one, since state
/// lives in message metadata) and a fresh answer is streamed from the same
/// history. A scene summary on the removed answer is carried over to the
/// new one, so a finished scene stays finished. On failure the removed
/// answer is restored, so nothing is lost.
Future<void> regenerateLast(BuildContext context, Function setState) async {
  selectionHaptic();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (!chatAllowed || model == null || chatUuid == null) return;
  if (modelServer == null) return;
  final a =
      messages.indexWhere((m) => m.author != user && m is types.TextMessage);
  if (a == -1) return;
  if (a != 0) return;
  final removed = messages[a];
  final carriedSummary = sceneSummaryOf(removed);
  final uuid = chatUuid!;
  messages.removeAt(a);
  updateRpStateNotifier();
  invalidateSceneSummaries();
  chatAllowed = false;
  final newId = const Uuid().v4();
  final int answerCreatedAt = DateTime.now().millisecondsSinceEpoch;
  streamingMessageId = newId;
  setState(() {});

  final history = await getHistory();
  final bool streamUi =
      (prefs!.getString("requestType") ?? "stream") == "stream";
  String raw = "";
  String fieldThinking = "";
  String text = "";
  String thinking = "";
  Map<String, dynamic>? latestState;
  final stopwatch = Stopwatch();
  int? thinkingMs;
  String? error;
  final usedModel = model!;
  final usedProvider = modelServer!.id;
  final usedServer = modelServer!.displayName;
  final clock = Stopwatch()..start();
  int lastUiMs = 0;
  int? firstTokenMs;
  Map<String, dynamic> serverUsage = {};

  void update({bool streaming = true}) {
    final split = splitThinking(raw);
    final stateSplit = splitState(split.answer, streaming: streaming);
    text = stateSplit.answer;

    if (stateSplit.state != null) latestState = stateSplit.state;
    thinking = [fieldThinking.trim(), split.thinking]
        .where((t) => t.isNotEmpty)
        .join("\n\n");
    if (thinking.isNotEmpty && !stopwatch.isRunning && thinkingMs == null) {
      stopwatch.start();
    }
    if (text.trim().isNotEmpty && stopwatch.isRunning) {
      stopwatch.stop();
      thinkingMs = stopwatch.elapsedMilliseconds;
    }
  }

  void showAnswer({bool done = false, bool stopped = false}) {
    if (done && stopwatch.isRunning) {
      stopwatch.stop();
      thinkingMs = stopwatch.elapsedMilliseconds;
    }
    if (chatUuid != uuid) return;

    double? oldHeight;
    final oldRo = chatNavKeys[newId]?.currentContext?.findRenderObject();
    if (oldRo is RenderBox && oldRo.hasSize) oldHeight = oldRo.size.height;

    final updated = types.TextMessage(
        author: assistant,
        id: newId,
        createdAt: answerCreatedAt,
        text: text,
        metadata: {
          ...?thinkingMetadata(thinking, thinkingMs),
          if (carriedSummary != null) sceneSummaryKey: carriedSummary,
          if (done)
            "usage": {
              "model": usedModel,
              "provider": usedProvider,
              "server": usedServer,
              ...serverUsage,
              if (firstTokenMs != null) "firstTokenMs": firstTokenMs,
              "totalMs": clock.elapsedMilliseconds,
              if (stopped) "stopped": true,
            }
        });
    final i = messages.indexWhere((m) => m.id == newId);
    if (i >= 0) {
      messages[i] = updated;
    } else {
      messages.insert(0, updated);
    }

    final h = oldHeight;
    if (h != null && !done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (chatNavJumpInProgress || !chatScrollController.hasClients) return;
        final ro = chatNavKeys[newId]?.currentContext?.findRenderObject();
        if (ro is! RenderBox || !ro.hasSize) return;
        final delta = ro.size.height - h;
        final p = chatScrollController.position;
        if (delta > 0 && p.pixels > h + 8) {
          chatScrollController.jumpTo(
              (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent));
        }
      });
    }
  }

  try {
    Map<String, dynamic>? options;
    if (prefs?.getBool("useCustomParams") ?? false) {
      options = {
        "temperature": prefs?.getDouble("temperature") ?? 1.0,
        "top_p": prefs?.getDouble("topP") ?? 0.95,
        "top_k": prefs?.getInt("topK") ?? 40,
        "min_p": prefs?.getDouble("minP") ?? 0.05,
        "repeat_penalty": prefs?.getDouble("repeatPenalty") ?? 1.05,
        // 0 = server default; >0 caps the answer length (OpenAI max_tokens)
        if ((prefs?.getInt("numPredict") ?? 0) > 0)
          "num_predict": prefs!.getInt("numPredict"),
      };
    }
    await for (final delta
        in chatStream(model: model!, messages: history, options: options)) {
      if (delta.usage != null) serverUsage = delta.usage!;
      if (firstTokenMs == null &&
          (delta.content.isNotEmpty || delta.thinking.isNotEmpty)) {
        firstTokenMs = clock.elapsedMilliseconds;
      }
      raw += delta.content;
      fieldThinking += delta.thinking;
      if (clock.elapsedMilliseconds - lastUiMs >= 80) {
        lastUiMs = clock.elapsedMilliseconds;
        update();
        if (streamUi) {
          showAnswer();
          setState(() {});
        }
      }
    }
    if (streamUi) {
      lightHaptic();
    }
  } catch (e) {
    error = e.toString();
  }
  final bool cancelled = generationCancelled;
  update(streaming: cancelled || error != null);
  clock.stop();
  streamingMessageId = null;
  chatAllowed = true;

  if (text.trim().isEmpty && (error != null || cancelled)) {
    // nothing came back: restore the previous answer
    messages.removeWhere((m) => m.id == newId);
    if (chatUuid == uuid) messages.insert(a, removed);
    saveChat(uuid, setState);
    setState(() {});
    if (error != null) {
      messenger.showSnackBar(SnackBar(
          content: Text(error),
          duration: const Duration(seconds: 12),
          showCloseIcon: true));
    }
    return;
  }

  showAnswer(done: true, stopped: cancelled || error != null);
  if (latestState != null) attachState(newId, latestState!);
  collapseThinkingBlock(newId);
  saveChat(uuid, setState);
  updateRpStateNotifier();
  rpScenesNotifier.value++;
  setState(() {});
  heavyHaptic();

  // RP: блок <state> был, но JSON битый -> чиним фоновым запросом, чат не блокируем.
  if (latestState == null && !cancelled && chatRpMode(uuid)) {
    final broken = lastStateBlockRaw(splitThinking(raw).answer);
    if (broken != null && parseState(broken) == null) {
      repairStateJson(broken, text).then((repaired) {
        if (repaired != null && chatUuid == uuid) {
          // чат мог смениться за время запроса
          attachState(newId, repaired);
          saveChat(uuid, setState);
          setState(() {});
        }
      });
    }
  }

  if (error != null) {
    messenger.showSnackBar(SnackBar(
        content: Text(error),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  } else if (serverUsage["doneReason"] == "length") {
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.answerTruncated),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  }
}

/// Continues the last assistant answer that was cut off (output token limit
/// or a lost connection): the continuation is appended to the SAME message.
/// Text, reasoning, scene snapshot and statistics are preserved; token counts
/// and timings of the continuation are added to the old ones.
Future<void> continueLastAnswer(BuildContext context, Function setState) async {
  selectionHaptic();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (!chatAllowed || model == null || chatUuid == null) return;
  if (modelServer == null || messages.isEmpty) return;
  final original = messages.first;
  if (original is! types.TextMessage || original.author.id == user.id) return;

  final uuid = chatUuid!;
  final String id = original.id;
  final String baseText = original.text;
  final baseSplit = splitState(splitThinking(baseText).answer);
  final baseVisible = baseSplit.answer;
  final baseState = baseSplit.state;
  final oldMeta = {...?original.metadata};
  final oldThinking = messageThinking(original);
  final oldUsage = original.metadata?["usage"] is Map
      ? Map<String, dynamic>.from(original.metadata!["usage"] as Map)
      : <String, dynamic>{};

  invalidateSceneSummaries();
  chatAllowed = false;
  streamingMessageId = id;
  setState(() {});

  final history = await getHistory();
  history.add(const LlmMessage(
      "user",
      "[System note: your previous reply was cut off mid-text. Continue it "
      "exactly where it stopped - repeat nothing, no preamble, no quotes, "
      "just the continuation. If it was actually complete, reply with a "
      "single word: DONE.]"));

  String raw = baseText;
  String fieldThinking = "";
  String text = baseVisible;
  String thinking = oldThinking;
  Map<String, dynamic>? latestState;
  String? error;
  final usedModel = model!;
  final usedProvider = modelServer!.id;
  final clock = Stopwatch()..start();
  int lastUiMs = 0;
  Map<String, dynamic> serverUsage = {};

  void update({bool streaming = true}) {
    final split = splitThinking(raw);
    final st = splitState(split.answer, streaming: streaming);
    text = st.answer;
    if (st.state != null) latestState = st.state;
    final nt = [fieldThinking.trim(), split.thinking]
        .where((t) => t.isNotEmpty)
        .join("\n\n");
    thinking = [oldThinking, nt].where((t) => t.isNotEmpty).join("\n\n");
  }

  int? sum(String key, {bool round = false}) {
    final a = oldUsage[key], b = serverUsage[key];
    num? v;
    if (a is num && b is num) {
      v = a + b;
    } else if (b is num) {
      v = b;
    } else if (a is num) {
      v = a;
    }
    return v == null ? null : (round ? v.round() : v.toInt());
  }

  Map<String, dynamic> mergedUsage({required bool stopped}) {
    final m = <String, dynamic>{
      ...oldUsage,
      ...serverUsage,
      "model": usedModel,
      "provider": usedProvider,
    };
    final t = sum("tokens");
    if (t != null) m["tokens"] = t;
    final r = sum("reasoningTokens");
    if (r != null) m["reasoningTokens"] = r;
    final g = sum("genMs", round: true);
    if (g != null) m["genMs"] = g;
    final tot = sum("totalMs", round: true);
    if (tot != null) m["totalMs"] = tot;
    if (stopped) {
      m["stopped"] = true;
    } else {
      m.remove("stopped");
    }
    return m;
  }

  void showAnswer({bool done = false, bool stopped = false}) {
    if (chatUuid != uuid) return;
    double? oldHeight;
    final oldRo = chatNavKeys[id]?.currentContext?.findRenderObject();
    if (oldRo is RenderBox && oldRo.hasSize) oldHeight = oldRo.size.height;
    final updated = types.TextMessage(
        author: original.author,
        id: id,
        createdAt: original.createdAt,
        text: text,
        metadata: {
          ...oldMeta,
          ...?thinkingMetadata(thinking, messageThinkingMs(original)),
          if (done) "usage": mergedUsage(stopped: stopped),
        });
    final i = messages.indexWhere((m) => m.id == id);
    if (i >= 0) {
      messages[i] = updated;
    } else {
      messages.insert(0, updated);
    }
    final h = oldHeight;
    if (h != null && !done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (chatNavJumpInProgress || !chatScrollController.hasClients) return;
        final ro = chatNavKeys[id]?.currentContext?.findRenderObject();
        if (ro is! RenderBox || !ro.hasSize) return;
        final delta = ro.size.height - h;
        final p = chatScrollController.position;
        if (delta > 0 && p.pixels > h + 8) {
          chatScrollController.jumpTo(
              (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent));
        }
      });
    }
  }

  try {
    Map<String, dynamic>? options;
    if (prefs?.getBool("useCustomParams") ?? false) {
      options = {
        "temperature": prefs?.getDouble("temperature") ?? 1.0,
        "top_p": prefs?.getDouble("topP") ?? 0.95,
        "top_k": prefs?.getInt("topK") ?? 40,
        "min_p": prefs?.getDouble("minP") ?? 0.05,
        "repeat_penalty": prefs?.getDouble("repeatPenalty") ?? 1.05,
        if ((prefs?.getInt("numPredict") ?? 0) > 0)
          "num_predict": prefs!.getInt("numPredict"),
      };
    }
    await for (final delta
        in chatStream(model: model!, messages: history, options: options)) {
      if (delta.usage != null) serverUsage = delta.usage!;
      raw += delta.content;
      fieldThinking += delta.thinking;
      if (clock.elapsedMilliseconds - lastUiMs >= 80) {
        lastUiMs = clock.elapsedMilliseconds;
        update();
        showAnswer();
        setState(() {});
      }
    }
  } catch (e) {
    error = e.toString();
  }
  final bool cancelled = generationCancelled;
  update(streaming: cancelled || error != null);
  clock.stop();
  // the model may report that the answer was already complete
  if (!cancelled &&
      error == null &&
      text.length > baseVisible.length &&
      text.substring(baseVisible.length).trim() == "DONE") {
    raw = baseText;
    update(streaming: false);
  }
  streamingMessageId = null;
  chatAllowed = true;

  // a re-parsed OLD snapshot is not a new one
  final newState =
      latestState != null && jsonEncode(latestState) != jsonEncode(baseState)
          ? latestState
          : null;
  final bool added = text != baseVisible || newState != null;
  if (!added) {
    // nothing new: keep the original message exactly as it was
    final i = messages.indexWhere((m) => m.id == id);
    if (i >= 0 && chatUuid == uuid) messages[i] = original;
    saveChat(uuid, setState);
    setState(() {});
    if (error != null) {
      messenger.showSnackBar(SnackBar(
          content: Text(error),
          duration: const Duration(seconds: 8),
          showCloseIcon: true,
          action: SnackBarAction(
              label: l10n.continueAnswer,
              onPressed: () =>
                  continueLastAnswer(mainContext ?? context, setState))));
    }
    return;
  }

  showAnswer(done: true, stopped: cancelled || error != null);
  if (newState != null) attachState(id, newState);
  collapseThinkingBlock(id);
  updateRpStateNotifier();
  saveChat(uuid, setState);
  setState(() {});
  selectionHaptic();

  // RP: a <state> block arrived but its JSON is broken -> repair in background
  if (newState == null &&
      !cancelled &&
      chatRpMode(uuid) &&
      raw.length > baseText.length) {
    final broken = lastStateBlockRaw(splitThinking(raw).answer);
    if (broken != null && parseState(broken) == null) {
      repairStateJson(broken, text).then((repaired) {
        if (repaired != null && chatUuid == uuid) {
          attachState(id, repaired);
          saveChat(uuid, setState);
          setState(() {});
        }
      });
    }
  }

  if (error != null) {
    messenger.showSnackBar(SnackBar(
        content: Text(error),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  } else if (serverUsage["doneReason"] == "length") {
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.answerTruncated),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
        action: SnackBarAction(
            label: l10n.continueAnswer,
            onPressed: () =>
                continueLastAnswer(mainContext ?? context, setState))));
  }
}

/// Forces a fresh scene snapshot via a hidden side request - nothing is added
/// to the chat. Asks the model to emit one <state>{...}</state> block for the
/// current scene and stores it, replacing the previous snapshot. On failure
/// the previous snapshot is kept.
Future<void> refreshSceneState(BuildContext context, Function setState) async {
  selectionHaptic();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (!chatRpMode(chatUuid)) return;
  if (!chatAllowed || model == null || chatUuid == null) return;
  if (!hasStateCarrier) {
    messenger.showSnackBar(SnackBar(
        content: Text(l10n.rpStateRefreshFailed), showCloseIcon: true));
    return;
  }
  final uuid = chatUuid!;
  invalidateSceneSummaries();
  chatAllowed = false;
  setState(() {});
  try {
    final snapshot = currentState();
    final history = await getHistory(null, false);
    final command = stateRefreshCommandFor(chatStateParams(), snapshot);
    if (history.isNotEmpty && history.last.role == "user") {
      final last = history.last;
      history[history.length - 1] =
          LlmMessage("user", "${last.content}\n\n$command", last.images);
    } else {
      history.add(LlmMessage("user", command));
    }
    final resp = await chatComplete(
      model: model!,
      cancellable: true,
      options: summaryOptions(),
      messages: history,
    );
    if (generationCancelled) return;
    final st = splitState(resp).state ?? parseState(resp);
    if (st != null && st.isNotEmpty && applyStateEdit(st)) {
      saveChat(uuid, setState);
      setState(() {});
      messenger.showSnackBar(SnackBar(
          content: Text(l10n.rpStateRefreshDone), showCloseIcon: true));
    } else {
      messenger.showSnackBar(SnackBar(
          content: Text(l10n.rpStateRefreshFailed), showCloseIcon: true));
    }
  } catch (e) {
    messenger.showSnackBar(
        SnackBar(content: Text(e.toString()), showCloseIcon: true));
  } finally {
    chatAllowed = true;
    setState(() {});
  }
}
