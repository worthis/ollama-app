// Scene summaries: compact the RP context without touching the chat.
//
// "End scene" summarizes everything from the previous summary (or the
// start of the chat) to the newest message. The text is stored in the
// metadata of the LAST message of the scene (key "sceneSummary").
// getHistory() replaces finished scenes with one <story_so_far> block.

import 'dart:convert';

import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;

import 'package:ollama_app/l10n/gen/app_localizations.dart';

import '../main.dart';
import 'chat_store.dart';
import 'haptic.dart';
import 'llm.dart';
import 'rp_state.dart';
import 'setter.dart';
import 'thinking.dart';

Map<String, dynamic> summaryOptions() {
  return {"temperature": 0.2, "top_p": 0.9};
}

/// Metadata key: a message carrying it is the last message of a finished
/// scene; the value is the summary text of that scene.
const String sceneSummaryKey = "sceneSummary";

/// Bumped whenever a summary is added, edited or removed (drawer rebuilds).
final ValueNotifier<int> rpScenesNotifier = ValueNotifier<int>(0);

/// Progress of a running summarization ("part [done] of [total]"), [merge] - merging step.
typedef SceneProgress = ({int done, int total, bool merge});
final ValueNotifier<SceneProgress?> rpSceneProgress =
    ValueNotifier<SceneProgress?>(null);

/// Seconds left of a rate-limit backoff pause, null when not waiting.
final ValueNotifier<int?> rpSceneRetryWait = ValueNotifier<int?>(null);

/// Монотонный id текущего запуска саммаризации. Новый запуск (или новая
/// генерация ответа, см. [invalidateSceneSummaries]) делает старые запуски
/// «мёртвыми»: их паузы прерываются и они больше не трогают общее состояние.
int _sceneRun = 0;

/// Вызывается при старте обычной генерации, чтобы саммаризатор, переживший
/// Stop в rate-limit-паузе, не «ожил» после сброса флага отмены.
void invalidateSceneSummaries() => _sceneRun++;

// --- rate limiting ----------------------------------------------------------
// OpenAI-compatible providers (Google Gemini, ...) cap requests/tokens per
// minute. The map-reduce summarizer fires many requests back-to-back and can
// trip 429/quota. Retry with exponential backoff and, once a limit is hit,
// pace subsequent requests at the learned interval so we stop tripping it.

bool _isRateLimit(Object e) {
  final s = e.toString().toLowerCase();
  return s.contains('429') ||
      s.contains('rate limit') ||
      s.contains('rate_limit') ||
      s.contains('too many requests') ||
      s.contains('quota') ||
      s.contains('resource_exhausted') ||
      s.contains('resource exhausted') ||
      s.contains('resource has been exhausted');
}

Duration _pace =
    Duration.zero; // learned per run, reset in _requestSceneSummary
DateTime? _lastRequest;

/// Cancellable sleep: checks Stop every second.
Future<void> _pause(Duration d, bool Function() dead) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    if (dead()) return;
    final left = end.difference(DateTime.now());
    await Future.delayed(
      left > const Duration(seconds: 1) ? const Duration(seconds: 1) : left,
    );
  }
}

/// chatComplete for summarizer side requests, with rate-limit retry/pacing.
Future<String> _summaryComplete(
    List<LlmMessage> messages, bool Function() dead) async {
  var attempt = 0;
  while (true) {
    if (dead()) return "";
    if (_pace > Duration.zero && _lastRequest != null) {
      final wait = _pace - DateTime.now().difference(_lastRequest!);
      if (wait > Duration.zero) await _pause(wait, dead);
    }
    if (dead()) return "";
    try {
      final resp = await chatComplete(
        model: model!,
        options: summaryOptions(),
        messages: messages,
        cancellable: true, // Stop обрывает и in-flight запрос
      );
      if (dead()) return "";
      _lastRequest = DateTime.now();
      return resp;
    } catch (e) {
      if (dead()) return "";
      if (!_isRateLimit(e) || attempt >= 3) rethrow;
      final wait = Duration(seconds: 20 * (1 << attempt)); // 20/40/80 с
      _pace = wait;
      attempt++;
      // тикающий обратный отсчёт вместо статичного числа на всю паузу
      for (var left = wait.inSeconds; left > 0 && !dead(); left--) {
        rpSceneRetryWait.value = left;
        await Future.delayed(const Duration(seconds: 1));
      }
      if (!dead()) rpSceneRetryWait.value = null;
    }
  }
}

String? sceneSummaryOf(types.Message m) {
  final s = m.metadata?[sceneSummaryKey];
  return (s is String && s.trim().isNotEmpty) ? s : null;
}

List<({String id, String text})> finishedScenes() {
  final result = <({String id, String text})>[];
  for (final m in messages.reversed) {
    final s = sceneSummaryOf(m);
    if (s != null) result.add((id: m.id, text: s));
  }
  return result;
}

int _scenesCacheKey = -1;
int _scenesCacheLen = -1;
List<({String id, String text})> _scenesCache = const [];

/// [finishedScenes] с кэшем для частых rebuild (границы сцен строятся на
/// каждый кадр стриминга). Инвалидация: rpScenesNotifier + длина списка.
List<({String id, String text})> finishedScenesCached() {
  if (_scenesCacheKey != rpScenesNotifier.value ||
      _scenesCacheLen != messages.length) {
    _scenesCache = finishedScenes();
    _scenesCacheKey = rpScenesNotifier.value;
    _scenesCacheLen = messages.length;
  }
  return _scenesCache;
}

String? newestTextId() {
  for (final m in messages) {
    if (m is types.TextMessage) return m.id;
  }
  return null;
}

/// The current scene has something new after the last summary AND contains
/// at least one character reply (a lone just-sent user message is not a scene).
bool get canEndScene {
  final id = newestTextId();
  if (id == null) return false;
  final m = messages.firstWhere((m) => m.id == id);
  if (sceneSummaryOf(m) != null) return false;
  return sceneMessages(
    id,
  ).any((m) => m is types.TextMessage && m.author.id != user.id);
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
    if (sceneSummaryOf(m) != null) break;
    result.add(m);
  }
  return result.reversed.toList();
}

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

/// Re-anchors summaries of deleted carriers onto the nearest surviving older
/// text message, so the plot is never lost silently. Call AFTER the
/// removal. [removed] is newest-first (like [messages]); [cutIndex] is the
/// position of the cut in [messages] AFTER removal. Collapsing boundaries
/// merges scenes into one - an acceptable degradation.
void reanchorRemovedSummaries(List<types.Message> removed, int cutIndex) {
  final older = messages.skip(cutIndex).whereType<types.TextMessage>();
  final all = messages.whereType<types.TextMessage>();
  final types.TextMessage? target =
      older.isNotEmpty ? older.first : (all.isNotEmpty ? all.last : null);
  if (target == null) return; // chat emptied - nowhere to carry the plot
  for (final m in removed.reversed) {
    final s = sceneSummaryOf(m);
    if (s == null) continue;
    final prev = sceneSummaryOf(target);
    setSceneSummary(target.id, prev == null ? s : "$prev\n\n$s");
  }
}

// --- summarization pipeline -------------------------------------------------

/// Chunk budget derived from the effective context window, so EVERY message
/// actually reaches the model. ~3 chars/token, conservative for CYR/CJK.
int _chunkCharsFor() {
  final ctx = (prefs?.getBool("useCustomParams") ?? false)
      ? (prefs?.getInt("numCtx") ?? 4096)
      : 4096; // server default is unknown; stay conservative
  const reserve = 1500; // system prompt + generated events/summary
  final tokens = (ctx - reserve).clamp(512, ctx);
  return tokens * 3;
}

const String _rules =
    'You are NOT a roleplay participant: never continue the story, never '
    'write in character, never add fiction.\n'
    '- Use ONLY what is explicitly written in the transcript. Do not invent '
    'events, names, places, motives, dialogue or details. Do not guess what '
    'happened between messages.\n'
    '- Cover the WHOLE given transcript, first message to last, in order - '
    'not just the ending.\n'
    '- Skip small talk and repetition; keep actions, decisions, new facts '
    'and changes of situation.\n'
    '- Length must match the amount of actual events: a short scene gets '
    'one or two sentences, never padding.\n'
    '- Language of the transcript, third person, past tense, plain text.\n';

/// Short scene: grounded extraction + summary in one request.
const String _summarizerSystem =
    'You are a precise archival summarizer of roleplay transcripts.\n$_rules'
    'Output format - exactly these two tags, nothing else:\n'
    '<events>numbered list of events actually present, each with the '
    'transcript message numbers it comes from, e.g. "[3-5] ..."</events>\n'
    '<summary>the summary, written ONLY from your events list</summary>';

/// Long scene, map step: events of one part, no prose.
const String _extractorSystem =
    'You extract events from roleplay transcripts for an archive.\n$_rules'
    'One line per event, with the message numbers it comes from, e.g. '
    '"[3-5] ...".\n'
    'Output ONLY <events>...</events>, nothing else.';

/// Long scene, reduce step: merge the event lists.
const String _mergerSystem =
    'You merge chronological event lists from consecutive parts of one '
    'roleplay scene into a single faithful summary.\n'
    '- Use ONLY the listed events: add nothing, invent nothing, drop '
    'nothing important; merge duplicates of the same event.\n'
    '- Keep chronological order. Length proportional to the event count - '
    'never pad.\n'
    '- Language of the events, third person, past tense, plain text.\n'
    'Output ONLY the summary text: no tags, no headings, no comments.';

final RegExp _eventsBlock = RegExp(
  r'<events>([\s\S]*?)</events>',
  caseSensitive: false,
);
final RegExp _summaryBlock = RegExp(
  r'<summary>([\s\S]*?)</summary>',
  caseSensitive: false,
);

String _clean(String resp) =>
    splitState(splitThinking(resp).answer).answer.trim();

String _parseEvents(String resp) {
  final clean = _clean(resp);
  final m = _eventsBlock.firstMatch(clean);
  return (m != null ? m.group(1)! : clean).trim();
}

String _parseSummary(String resp) {
  final clean = _clean(resp);
  final m = _summaryBlock.firstMatch(clean);
  if (m != null) return m.group(1)!.trim();
  return clean
      .replaceAll(RegExp(r'</?(events|summary)>', caseSensitive: false), '')
      .trim();
}

/// Numbered transcript lines, split into parts of whole messages. Numbering
/// is global across parts so event citations stay meaningful.
List<String> _transcriptChunks(List<types.Message> scene) {
  final chunkChars = _chunkCharsFor();
  final lines = <String>[];
  var n = 0;
  for (final m in scene) {
    if (m is types.TextMessage) {
      final who = m.author.id == user.id ? "Player" : "Character";
      lines.add(
          "[${++n}] $who: ${splitState(splitThinking(m.text).answer).answer}");
    } else if (m is types.ImageMessage) {
      lines.add("[${++n}] <image attached>");
    } else if (m is types.FileMessage) {
      lines.add("[${++n}] <file attached: ${m.name}>");
    }
  }
  final chunks = <String>[];
  final buf = StringBuffer();
  for (final line in lines) {
    if (buf.isNotEmpty && buf.length + line.length > chunkChars) {
      chunks.add(buf.toString());
      buf.clear();
    }
    if (buf.isNotEmpty) buf.write("\n\n");
    buf.write(line);
  }
  if (buf.isNotEmpty) chunks.add(buf.toString());
  return chunks;
}

Future<String> _mergeRequest(String input, bool Function() dead) async {
  final resp = await _summaryComplete([
    LlmMessage("system", _mergerSystem),
    LlmMessage("user", input),
  ], dead);
  return _parseSummary(resp);
}

/// Reduce: merge in budget-sized batches, then merge the partial summaries,
/// repeating until everything fits ONE final request. Every input is bounded,
/// so the server never silently truncates it against its context window.
Future<String> _mergeEvents(List<String> events, bool Function() dead) async {
  final budget = _chunkCharsFor();
  var lists = events;
  var round = 0;
  while (true) {
    if (dead()) return "";

    // Ни один элемент не больше бюджета: oversized режем по строкам.
    final normalized = <String>[];
    for (final e in lists) {
      if (e.length <= budget) {
        normalized.add(e);
      } else {
        normalized.addAll(_splitOversized(e, budget));
      }
    }
    lists = normalized;
    if (lists.isEmpty) return "";

    final joined = lists.join("\n\n");
    if (joined.length <= budget) {
      rpSceneProgress.value = (done: 1, total: 1, merge: true);
      return _mergeRequest(
        "Event lists of the scene parts, in chronological order:\n\n$joined",
        dead,
      );
    }

    round++;
    var total = 0, size = 0; // сколько батчей будет в этом раунде
    for (final e in lists) {
      if (size > 0 && size + e.length + 2 > budget) {
        total++;
        size = 0;
      }
      size += e.length + 2;
    }
    if (size > 0) total++;

    final partial = <String>[];
    final buf = StringBuffer();
    var done = 0;
    Future<void> flush() async {
      if (buf.isEmpty) return;
      rpSceneProgress.value = (done: ++done, total: total, merge: true);
      final merged = await _mergeRequest(
        "Event lists of the scene parts, in chronological order:\n\n$buf",
        dead,
      );
      buf.clear();
      if (merged.isNotEmpty) partial.add(merged);
    }

    for (final e in lists) {
      if (dead()) return "";
      if (buf.isNotEmpty && buf.length + e.length + 2 > budget) await flush();
      if (buf.isNotEmpty) buf.write("\n\n");
      buf.write(e);
    }
    await flush();
    if (dead()) return "";
    if (partial.isEmpty) return "";

    // Если модель перестала сжимать (выход >= входа), раунды не сойдутся:
    // жёстко ограничиваем каждый partial, чтобы сумма всё равно уменьшилась.
    if (partial.length >= lists.length) {
      final cap = (budget ~/ partial.length).clamp(200, budget);
      lists =
          partial.map((p) => p.length > cap ? p.substring(0, cap) : p).toList();
    } else {
      lists = partial;
    }

    if (round >= 8) {
      // патологический случай: берём что влезает, финальный merge
      final b = StringBuffer();
      for (final p in lists) {
        if (b.length + p.length > budget) break;
        if (b.isNotEmpty) b.write("\n\n");
        b.write(p);
      }
      rpSceneProgress.value = (done: 1, total: 1, merge: true);
      return _mergeRequest(
        "Event lists of the scene parts, in chronological order:\n\n$b",
        dead,
      );
    }
  }
}

/// Режет один oversized-список на куски <= budget по границам строк.
List<String> _splitOversized(String text, int budget) {
  final parts = <String>[];
  final buf = StringBuffer();
  for (final line in text.split("\n")) {
    if (line.length > budget) {
      if (buf.isNotEmpty) {
        parts.add(buf.toString());
        buf.clear();
      }
      for (var i = 0; i < line.length; i += budget) {
        parts.add(line.substring(i, (i + budget).clamp(0, line.length)));
      }
      continue;
    }
    if (buf.isNotEmpty && buf.length + line.length + 1 > budget) {
      parts.add(buf.toString());
      buf.clear();
    }
    if (buf.isNotEmpty) buf.write("\n");
    buf.write(line);
  }
  if (buf.isNotEmpty) parts.add(buf.toString());
  return parts;
}

Future<String> _requestSceneSummary(
    String carrierId, bool Function() dead) async {
  _pace = Duration.zero;
  _lastRequest = null;
  final chunks = _transcriptChunks(sceneMessages(carrierId));
  if (chunks.isEmpty) return "";

  // Short scene: one grounded request.
  if (chunks.length == 1) {
    final input =
        "Transcript of the scene:\n<transcript>\n${chunks.single}\n</transcript>";
    final resp = await _summaryComplete([
      LlmMessage("system", _summarizerSystem),
      LlmMessage("user", input),
    ], dead);
    return _parseSummary(resp);
  }

  // Long scene: map-reduce. Every part fits the window, so EVERY message is
  // actually read; requests are paced/retried to respect provider RPM/TPM.
  final events = <String>[];
  for (var i = 0; i < chunks.length; i++) {
    if (dead()) return "";
    rpSceneProgress.value = (done: i + 1, total: chunks.length, merge: false);
    final input = "Part ${i + 1} of ${chunks.length} of the scene transcript. "
        "Extract events from THIS part only.\n"
        "<transcript>\n${chunks[i]}\n</transcript>";
    final resp = await _summaryComplete([
      LlmMessage("system", _extractorSystem),
      LlmMessage("user", input),
    ], dead);
    events.add(_parseEvents(resp));
  }
  rpSceneProgress.value = null;
  return _mergeEvents(events, dead);
}

Future<bool> summarizeScene(
  BuildContext context,
  Function setState,
  String carrierId,
) async {
  selectionHaptic();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (!chatRpMode(chatUuid)) return false;
  if (!chatAllowed || chatUuid == null) return false;
  if (model == null) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.rpSceneNoModel), showCloseIcon: true),
    );
    return false;
  }
  final uuid = chatUuid!;
  final run = ++_sceneRun;
  bool dead() => generationCancelled || run != _sceneRun;
  chatAllowed = false;
  setState(() {});
  try {
    final text = await _requestSceneSummary(carrierId, dead);
    if (dead()) return false;
    if (text.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.rpSceneFailed), showCloseIcon: true),
      );
      return false;
    }
    setSceneSummary(carrierId, text);
    saveChat(uuid, setState);
    setState(() {});
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.rpSceneDone), showCloseIcon: true),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(e.toString()),
        duration: const Duration(seconds: 8),
        showCloseIcon: true,
      ),
    );
    return false;
  } finally {
    // не трогаем общее состояние, если этот запуск уже сменили новым
    if (run == _sceneRun) {
      rpSceneProgress.value = null;
      rpSceneRetryWait.value = null;
      chatAllowed = true;
      setState(() {});
    }
  }
}

Future<String?> endScene(BuildContext context, Function setState) async {
  final l10n = AppLocalizations.of(context)!;
  if (!chatRpMode(chatUuid)) return null;
  final id = newestTextId();
  if (id == null || !canEndScene) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.rpSceneNothing), showCloseIcon: true),
    );
    return null;
  }
  return await summarizeScene(context, setState, id) ? id : null;
}
