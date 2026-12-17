// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Ollama';

  @override
  String get optionNewChat => 'Neuer Chat';

  @override
  String get optionSettings => 'Einstellungen';

  @override
  String get optionInstallPwa => 'Webapp installieren';

  @override
  String get optionNoChatFound => 'Keine Chats gefunden';

  @override
  String get tipPrefix => 'Tipp: ';

  @override
  String get tip0 => 'Bearbeite Nachrichten durch langes Tippen';

  @override
  String get tip1 => 'Lösche Nachrichten durch Doppeltippen';

  @override
  String get tip2 => 'Das Thema kann in den Einstellungen geändert werden';

  @override
  String get tip3 => 'Wähle ein multimodales Modell zum Anhängen von Bildern';

  @override
  String get tip4 => 'Chats werden automatisch gespeichert';

  @override
  String get deleteChat => 'Löschen';

  @override
  String get renameChat => 'Umbenennen';

  @override
  String get takeImage => 'Bild Aufnehmen';

  @override
  String get uploadImage => 'Bild Hochladen';

  @override
  String get notAValidImage => 'Kein gültiges Bild';

  @override
  String get imageOnlyConversation => 'Nur Bild Unterhaltung';

  @override
  String get messageInputPlaceholder => 'Nachricht';

  @override
  String get tooltipAttachment => 'Anhang hinzufügen';

  @override
  String get tooltipSend => 'Senden';

  @override
  String get tooltipSave => 'Speichern';

  @override
  String get tooltipLetAIThink => 'Lass KI denken';

  @override
  String get tooltipAddHostHeaders => 'Host-Header festlegen';

  @override
  String get tooltipReset => 'Aktuellen Chat zurücksetzen';

  @override
  String get tooltipOptions => 'Optionen anzeigen';

  @override
  String get noModelSelected => 'Kein Modell ausgewählt';

  @override
  String get noHostSelected => 'Kein Host ausgewählt, öffne zum Auswählen die Einstellungen';

  @override
  String get noSelectedModel => '<selektor>';

  @override
  String get newChatTitle => 'Unbenannter Chat';

  @override
  String get modelDialogAddModel => 'Hinzufügen';

  @override
  String get modelDialogAddPromptTitle => 'Neues Modell hinzufügen';

  @override
  String get modelDialogAddPromptDescription => 'Das kann entweder ein normaler Name (z.B. \'llama3\') oder Name und Tag (z.B. \'llama3:70b\') sein.';

  @override
  String get modelDialogAddPromptAlreadyExists => 'Modell existiert bereits';

  @override
  String get modelDialogAddPromptInvalid => 'Ungültiger Modellname';

  @override
  String get modelDialogAddAllowanceTitle => 'Proxy erlauben';

  @override
  String get modelDialogAddAllowanceDescription => 'Ollama App muss überprüfen, ob das eingegebene Modell gültig ist. Dafür senden wir normalerweise eine Webanfrage an die Ollama-Modellliste und überprüfen den Statuscode, aber da gerade der Webclient verwendet wird, können wir das nicht direkt tun. Stattdessen sendet die App die Anfrage an eine andere API, gehostet von JHubi1, um dies für uns zu überprüfen.\nDies ist eine einmalige Anfrage und wird nur gesendet, wenn du ein neues Modell hinzufügst.\nIhre IP-Adresse wird mit der Anfrage gesendet und kann bis zu zehn Minuten gespeichert werden, um Spamming mit potenziell schädlichen Absichten zu verhindern.\nWenn du zustimmst, wird deine Auswahl für die Zukunft gespeichert; wenn nicht, wird nichts gesendet und das Modell wird nicht hinzugefügt.';

  @override
  String get modelDialogAddAllowanceAllow => 'Erlauben';

  @override
  String get modelDialogAddAllowanceDeny => 'Ablehnen';

  @override
  String modelDialogAddAssuranceTitle(String model) {
    return '$model hinzufügen?';
  }

  @override
  String modelDialogAddAssuranceDescription(String model) {
    return 'Durch Drücken von \'Hinzufügen\' wird das Modell \'$model\' direkt vom Ollama-Server auf deinen Host heruntergeladen.\nJe nach Internetverbindung kann dies eine Weile dauern. Der Vorgang kann nicht abgebrochen werden.\nWenn die App während des Downloads geschlossen wird, wird der Download fortgesetzt, wenn du den Namen erneut in den Modelldialog eingibst.';
  }

  @override
  String get modelDialogAddAssuranceAdd => 'Hinzufügen';

  @override
  String get modelDialogAddAssuranceCancel => 'Abbrechen';

  @override
  String get modelDialogAddDownloadPercentLoading => 'lade Fortschritt';

  @override
  String modelDialogAddDownloadPercent(String percent) {
    return 'Download bei $percent%';
  }

  @override
  String get modelDialogAddDownloadFailed => 'Getrennt, versuche es erneut';

  @override
  String get modelDialogAddDownloadSuccess => 'Download erfolgreich';

  @override
  String get deleteDialogTitle => 'Chat löschen';

  @override
  String get deleteDialogDescription => 'Bist du sicher, dass du fortfahren möchtest? Dies wird alle Erinnerungen dieses Chats löschen und kann nicht rückgängig gemacht werden.\nUm diesen Dialog zu deaktivieren, besuche die Einstellungen.';

  @override
  String get deleteDialogDelete => 'Löschen';

  @override
  String get deleteDialogCancel => 'Abbrechen';

  @override
  String get dialogEnterNewTitle => 'Gib bitte einen neuen Titel ein';

  @override
  String get dialogEditMessageTitle => 'Nachricht bearbeiten';

  @override
  String get settingsTitleBehavior => 'Verhalten';

  @override
  String get settingsDescriptionBehavior => 'Ändere das Verhalten der KI nach deinen Wünschen.';

  @override
  String get settingsTitleInterface => 'Oberfläche';

  @override
  String get settingsDescriptionInterface => 'Bearbeite das Aussehen und Verhalten von Ollama App.';

  @override
  String get settingsTitleVoice => 'Voice';

  @override
  String get settingsDescriptionVoice => 'Voice Mode aktivieren und Spracheinstellungen anpassen.';

  @override
  String get settingsTitleExport => 'Exportieren';

  @override
  String get settingsDescriptionExport => 'Exportiere und importiere deinen Chat-Verlauf.';

  @override
  String get settingsTitleAbout => 'Über';

  @override
  String get settingsDescriptionAbout => 'Suche nach Updates und erfahre mehr über Ollama App.';

  @override
  String get settingsSavedAutomatically => 'Einstellungen werden automatisch gespeichert';

  @override
  String get settingsExperimentalAlpha => 'alpha';

  @override
  String get settingsExperimentalAlphaDescription => 'Diese Funktion befindet sich im Alpha-Status und funktioniert möglicherweise nicht wie beabsichtigt oder erwartet.\nKritische Probleme und/oder dauerhafte kritische Schäden am Gerät und/oder den verwendeten Diensten können nicht ausgeschlossen werden.\nBenutzung auf eigene Gefahr. Keine Haftung seitens des App-Autors.';

  @override
  String get settingsExperimentalAlphaFeature => 'Alpha-Funktion, halte, um mehr zu erfahren';

  @override
  String get settingsExperimentalBeta => 'beta';

  @override
  String get settingsExperimentalBetaDescription => 'Diese Funktion befindet sich im Beta-Test und funktioniert möglicherweise nicht wie beabsichtigt oder erwartet.\nWeniger schwerwiegende Probleme können auftreten oder auch nicht. Schäden sollten nicht kritisch sein.\nVerwendung auf eigene Gefahr.';

  @override
  String get settingsExperimentalBetaFeature => 'Beta-Funktion, halte, um mehr zu erfahren';

  @override
  String get settingsExperimentalDeprecated => 'veraltet';

  @override
  String get settingsExperimentalDeprecatedDescription => 'Diese Funktion ist veraltet und wird in einer zukünftigen Version entfernt werden.\nEs funktioniert möglicherweise nicht wie beabsichtigt oder erwartet. Benutzung auf eigenes Gefahr.';

  @override
  String get settingsExperimentalDeprecatedFeature => 'Veraltete Funktion, halte, um mehr zu erfahren';

  @override
  String get settingsHost => 'Host';

  @override
  String get settingsHostValid => 'Gültiger Host';

  @override
  String get settingsHostChecking => 'Host wird Überprüft';

  @override
  String settingsHostInvalid(String type) {
    String _temp0 = intl.Intl.selectLogic(
      type,
      {
        'url': 'Ungültige URL',
        'host': 'Ungültiger Host',
        'timeout': 'Request Fehlgeschlagen. Server Fehler',
        'ratelimit': 'Zu viele Anfragen',
        'other': 'Request Fehlgeschlagen',
      },
    );
    return 'Fehler: $_temp0';
  }

  @override
  String get settingsHostHeaderTitle => 'Host-Header festlegen';

  @override
  String get settingsHostHeaderInvalid => 'Der eingegebene Text ist kein gültiges Header-JSON-Objekt';

  @override
  String settingsHostInvalidDetailed(String type) {
    String _temp0 = intl.Intl.selectLogic(
      type,
      {
        'url': 'Die eingegebene URL ist ungültig. Es handelt sich nicht um ein standardisiertes URL-Format.',
        'other': 'Der eingegebene Host ist ungültig. Er kann nicht erreicht werden. Bitte überprüfe den Host und versuche es erneut.',
      },
    );
    return '$_temp0';
  }

  @override
  String get settingsSystemMessage => 'Systemnachricht';

  @override
  String get settingsDisableMarkdown => 'Markdown deaktivieren';

  @override
  String get settingsBehaviorNotUpdatedForOlderChats => 'Verhaltenseinstellungen werden nicht für ältere Chats aktualisiert';

  @override
  String get settingsShowModelTags => 'Model-Tags anzeigen';

  @override
  String get settingsPreloadModels => 'Modelle vorladen';

  @override
  String get settingsResetOnModelChange => 'Zurücksetzen bei Modelländerung';

  @override
  String get settingsRequestTypeStream => 'Stream';

  @override
  String get settingsRequestTypeRequest => 'Request';

  @override
  String get settingsGenerateTitles => 'Titel generieren';

  @override
  String get settingsEnableEditing => 'Nachrichtenbearbeitung aktivieren';

  @override
  String get settingsAskBeforeDelete => 'Vor Löschung des Chats fragen';

  @override
  String get settingsShowTips => 'Tipps in der Seitenleiste anzeigen';

  @override
  String get settingsKeepModelLoadedAlways => 'Modell immer geladen lassen';

  @override
  String get settingsKeepModelLoadedNever => 'Modell nicht dauerhaft laden';

  @override
  String get settingsKeepModelLoadedFor => 'Bestimmte Modell-Ladedauer festlegen';

  @override
  String settingsKeepModelLoadedSet(String minutes) {
    return 'Modell für $minutes Minuten geladen behalten';
  }

  @override
  String get settingsTimeoutMultiplier => 'Timeout Multiplikator';

  @override
  String get settingsTimeoutMultiplierDescription => 'Wähle den Multiplikator aus, der auf jeden Timeout-Wert in der App angewendet wird. Kann bei einer langsamen Internetverbindung oder einem langsamen Host nützlich sein.';

  @override
  String get settingsTimeoutMultiplierExample => 'Z.b. Nachrichten-Timeout:';

  @override
  String get settingsEnableHapticFeedback => 'Haptisches Feedback aktivieren';

  @override
  String get settingsMaximizeOnStart => 'Maximiert starten';

  @override
  String get settingsBrightnessSystem => 'System';

  @override
  String get settingsBrightnessLight => 'Hell';

  @override
  String get settingsBrightnessDark => 'Dunkel';

  @override
  String get settingsThemeDevice => 'Gerät';

  @override
  String get settingsThemeOllama => 'Ollama';

  @override
  String get settingsTemporaryFixes => 'Temporäre Interface Korrekturen';

  @override
  String get settingsTemporaryFixesDescription => 'Temporäre Korrekturen für Interface-Probleme aktivieren.\nDrücke lange auf die einzelnen Optionen, um mehr zu erfahren.';

  @override
  String get settingsTemporaryFixesInstructions => 'Aktiviere keine dieser Einstellungen, solltest du nicht wissen, was sie machen! Die gegebene Lösung funktioniert möglicherweise nicht wie erwartet.\nSie können nicht als final gesehen werden und sollten nicht als dieses bewertet werden. Probleme können auftreten.';

  @override
  String get settingsTemporaryFixesNoFixes => 'Keine Korrekturen verfügbar';

  @override
  String get settingsVoicePermissionLoading => 'Lade Sprachberechtigungen ...';

  @override
  String get settingsVoiceTtsNotSupported => 'Sprachausgabe nicht unterstützt';

  @override
  String get settingsVoiceTtsNotSupportedDescription => 'Sprachausgabedienste sind nicht für die ausgewählte Sprache verfügbar. Wähle eine andere Sprache im Sprachwähler, um diese wieder zu aktivieren.\nAndere Dienste, wie Spracherkennung und KI-Denken werden noch immer wie gewohnt funktionieren, doch die Interaktion könnte möglicherweise nicht gleich fließend sein.';

  @override
  String get settingsVoicePermissionNot => 'Berechtigungen nicht erteilt';

  @override
  String get settingsVoiceNotEnabled => 'Voice Mode nicht aktiviert';

  @override
  String get settingsVoiceNotSupported => 'Voice-Modus wird nicht unterstützt';

  @override
  String get settingsVoiceEnable => 'Voice-Modus aktivieren';

  @override
  String get settingsVoiceNoLanguage => 'Keine Sprache ausgewählt';

  @override
  String get settingsVoiceLimitLanguage => 'Auf gewählte Sprache beschränken';

  @override
  String get settingsVoicePunctuation => 'KI Satzzeichen aktivieren';

  @override
  String get settingsExportChats => 'Chats exportieren';

  @override
  String get settingsExportChatsSuccess => 'Chats erfolgreich exportiert';

  @override
  String get settingsImportChats => 'Chats importieren';

  @override
  String get settingsImportChatsTitle => 'Importieren';

  @override
  String get settingsImportChatsDescription => 'Der folgende Schritt importiert die Chats aus der ausgewählten Datei. Dadurch werden alle aktuell verfügbaren Chats überschrieben.\nMöchtest du fortfahren?';

  @override
  String get settingsImportChatsImport => 'Importieren und Löschen';

  @override
  String get settingsImportChatsCancel => 'Abbrechen';

  @override
  String get settingsImportChatsSuccess => 'Chats erfolgreich importiert';

  @override
  String get settingsExportInfo => 'Diese Optionen ermöglichen es dir, deinen Chat-Verlauf zu exportieren und zu importieren. Dies kann nützlich sein, wenn du deinen Chat-Verlauf auf ein anderes Gerät übertragen oder deinen Chat-Verlauf sichern möchtest';

  @override
  String get settingsExportWarning => 'Mehrere Chatverläufe werden nicht zusammengeführt! Du verlierst deinen aktuellen Chatverlauf, wenn du einen neuen importierst';

  @override
  String get messageActionEdit => 'Edit';

  @override
  String get messageActionDelete => 'Delete this message';

  @override
  String get messageActionDeleteBelow => 'Delete this and everything below';

  @override
  String messagesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages deleted',
      one: 'Message deleted',
    );
    return '$_temp0';
  }

  @override
  String get undo => 'Undo';

  @override
  String get tipMessageActions => 'Long press a message to copy, edit or delete it';

  @override
  String get statsTitle => 'Response details';

  @override
  String get statsModel => 'Model';

  @override
  String get statsSpeed => 'Speed';

  @override
  String get statsOutputTokens => 'Output tokens';

  @override
  String statsReasoningTokens(int count) {
    return '$count reasoning';
  }

  @override
  String get statsPromptTokens => 'Prompt tokens';

  @override
  String statsCachedTokens(int count) {
    return '$count cached';
  }

  @override
  String get statsPromptSpeed => 'Prompt speed';

  @override
  String get statsFirstToken => 'Time to first token';

  @override
  String get statsGenerationTime => 'Generation time';

  @override
  String get statsLoadTime => 'Model load time';

  @override
  String get statsTotalTime => 'Total time';

  @override
  String get statsStopped => 'The answer was stopped before it was finished.';

  @override
  String get statsTruncated => 'The answer hit the output token limit.';

  @override
  String get statsEstimated => 'Speed measured by the app; it includes network time.';

  @override
  String get statsNoTokens => 'The server didn\'t report token counts.';

  @override
  String get attachmentNoApp => 'No app on this device can open this file';

  @override
  String get attachmentOpenWith => 'Open in another app';

  @override
  String get settingsImportChatsChoice => 'Add the chats from the file to your chats, or replace all your chats with them? Chats that exist in both are overwritten with the version from the file.';

  @override
  String get settingsImportChatsMerge => 'Add';

  @override
  String get settingsImportChatsReplace => 'Replace all';

  @override
  String get settingsImportChatsFailed => 'This file isn\'t a chat export';

  @override
  String settingsImportChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count chats',
      one: 'Imported 1 chat',
    );
    return '$_temp0';
  }

  @override
  String get settingsImportChatsMergeInfo => 'Importing can add the chats to your current ones or replace them';

  @override
  String get settingsUpdateCheck => 'Nach Updates suchen';

  @override
  String get settingsUpdateChecking => 'Suchen nach Updates ...';

  @override
  String get settingsUpdateLatest => 'Du verwendest die neueste Version';

  @override
  String settingsUpdateAvailable(String version) {
    return 'Update verfügbar (v$version)';
  }

  @override
  String get settingsUpdateRateLimit => 'Kann nicht überprüfen, API-Limit';

  @override
  String get settingsUpdateIssue => 'Ein Problem ist aufgetreten';

  @override
  String get settingsUpdateDialogTitle => 'Neue Version verfügbar';

  @override
  String get settingsUpdateDialogDescription => 'Eine neue Version von Ollama ist verfügbar. Möchtest du sie jetzt herunterladen und installieren?';

  @override
  String get settingsUpdateChangeLog => 'Versionshinweise';

  @override
  String get settingsUpdateDialogUpdate => 'Aktualisieren';

  @override
  String get settingsUpdateDialogCancel => 'Abbrechen';

  @override
  String get settingsCheckForUpdates => 'Beim Öffnen nach Updates suchen';

  @override
  String get settingsGithub => 'GitHub';

  @override
  String get settingsReportIssue => 'Einen Fehler melden';

  @override
  String get settingsLicenses => 'Lizenzen';

  @override
  String settingsVersion(String version) {
    return 'Ollama App v$version';
  }

  @override
  String get attachFile => 'Attach file';

  @override
  String attachmentUnsupported(String name) {
    return '$name can\'t be attached. Text, code, PDF and image files are supported.';
  }

  @override
  String get attachmentTruncated => 'The file is very long and was shortened to fit.';

  @override
  String get attachmentImageMaybeUnsupported => 'The selected model may not support images.';

  @override
  String get dictationStart => 'Dictate';

  @override
  String get dictationStop => 'Stop dictation';

  @override
  String get dictationListening => 'Listening...';

  @override
  String get dictationPermissionDenied => 'Microphone access is needed for dictation.';

  @override
  String get dictationUnavailable => 'Speech recognition isn\'t available on this device.';

  @override
  String get stopGenerating => 'Stop';

  @override
  String get retry => 'Retry';

  @override
  String get readAloud => 'Read aloud';

  @override
  String get readAloudStop => 'Stop reading';

  @override
  String get copyMessage => 'Copy';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get noOpenAiHostSelected => 'No OpenAI-compatible server set. Add one in the settings.';

  @override
  String get settingsOpenAiHost => 'OpenAI-compatible server (optional)';

  @override
  String get settingsOpenAiHostDescription => 'For vLLM, LM Studio, llama.cpp or API proxies. Its models appear in the model picker.';

  @override
  String get settingsOpenAiKeyTitle => 'API key';

  @override
  String get settingsOpenAiKeyDescription => 'Optional. Sent as a Bearer token to the OpenAI-compatible server.';

  @override
  String settingsOpenAiConnected(String count) {
    return 'Connected, $count models available';
  }

  @override
  String get settingsTitleSpeech => 'Speech engines';

  @override
  String get settingsDescriptionSpeech => 'Use the device or your own servers for speech recognition and reading aloud.';

  @override
  String get speechSectionStt => 'Speech to text';

  @override
  String get speechSectionTts => 'Text to speech';

  @override
  String get speechSectionServers => 'Speech servers';

  @override
  String get speechEngineDevice => 'Device';

  @override
  String get speechEngineDeviceSttDescription => 'The system speech recognition service';

  @override
  String get speechEngineDeviceTtsDescription => 'The system text-to-speech engine';

  @override
  String get speechServersDescription => 'Speech servers use the OpenAI audio API (/audio/transcriptions and /audio/speech), as offered by Speaches, vLLM, LocalAI or Kokoro-FastAPI. The selected engines are used for dictation, read aloud and voice mode.';

  @override
  String get speechServerAdd => 'Add server';

  @override
  String get speechServerNew => 'New speech server';

  @override
  String get speechServerEdit => 'Edit speech server';

  @override
  String get speechServerDelete => 'Delete server';

  @override
  String get speechServerName => 'Name';

  @override
  String get speechServerUrl => 'Server URL';

  @override
  String get speechServerUrlDescription => 'Base URL of an OpenAI-compatible server, usually ending in /v1';

  @override
  String get speechServerKey => 'API key (optional)';

  @override
  String get speechServerSttModel => 'Transcription model';

  @override
  String get speechServerSttLanguage => 'Transcription language';

  @override
  String get speechServerSttLanguageDescription => 'Leave empty to detect it automatically, or set a code like he or en';

  @override
  String get speechServerTtsModel => 'Speech model';

  @override
  String get speechServerTtsVoice => 'Voice';

  @override
  String get speechServerTtsFormat => 'Audio format';

  @override
  String get speechServerTestStt => 'Test speech to text';

  @override
  String get speechServerTestListening => 'Listening, tap to stop';

  @override
  String get speechServerTestNothing => 'Nothing was recognized';

  @override
  String get speechServerTestTts => 'Test text to speech';

  @override
  String get speechServerTestSample => 'This is a test of the speech server.';

  @override
  String get dictationTranscribing => 'Transcribing…';

  @override
  String speechServerTestHeard(String text) {
    return 'Recognized: $text';
  }

  @override
  String get thinkingActive => 'Thinking…';

  @override
  String get thinkingDone => 'Thoughts';

  @override
  String get thinkingDoneBrief => 'Thought briefly';

  @override
  String thinkingDoneSeconds(int seconds) {
    return 'Thought for ${seconds}s';
  }

  @override
  String get thinkingToggleOn => 'Thinking on: tap to answer directly';

  @override
  String get thinkingToggleOff => 'Thinking off: tap to let the model think first';

  @override
  String get settingsServers => 'Servers';

  @override
  String get settingsServersEmpty => 'No server yet. Add your Ollama server or any OpenAI-compatible server (vLLM, LM Studio, llama.cpp, ...).';

  @override
  String get serverAdd => 'Add server';

  @override
  String get serverNew => 'New server';

  @override
  String get serverEdit => 'Edit server';

  @override
  String get serverDelete => 'Delete server';

  @override
  String serverDeleteTitle(String server) {
    return 'Delete $server?';
  }

  @override
  String get serverDeleteDescription => 'Its models disappear from the model picker. Chats stay, but can\'t continue with its models until you pick another one.';

  @override
  String get serverName => 'Name';

  @override
  String get serverNameDescription => 'Optional. Shown in the model picker; the address is used if empty.';

  @override
  String get serverTypeOllama => 'Ollama';

  @override
  String get serverTypeOpenAi => 'OpenAI-compatible';

  @override
  String get serverTypeOpenAiShort => 'OpenAI API';

  @override
  String get serverUrl => 'Address';

  @override
  String get serverKeyDescription => 'Optional. Sent as a Bearer token.';

  @override
  String get serverHeaders => 'Headers';

  @override
  String get serverHeaderName => 'Header';

  @override
  String get serverHeaderValue => 'Value';

  @override
  String get serverHeaderAdd => 'Add header';

  @override
  String get serverHeaderRemove => 'Remove header';

  @override
  String get serverTest => 'Test connection';

  @override
  String get serverRecheck => 'Check again';

  @override
  String get modelServerMissing => 'The server of this model was removed. Pick another model.';

  @override
  String get modelPickerSearch => 'Search models';

  @override
  String get modelPickerClearSearch => 'Clear search';

  @override
  String get modelPickerAllServers => 'All';

  @override
  String get modelPickerNoModels => 'No models on this server';

  @override
  String modelPickerNoMatch(String query) {
    return 'No model matches \"$query\"';
  }

  @override
  String get modelPickerRetry => 'Try again';

  @override
  String get modelPickerVision => 'Understands images';

  @override
  String get modelPickerThinking => 'Can think before answering';

  @override
  String get modelPickerPull => 'Download a model';

  @override
  String get modelPickerPullTarget => 'Download onto which server?';

  @override
  String get settingsGenerationParams => 'Generation Parameters';

  @override
  String get settingsGenerationParamsDescription => 'Fine-tune model behavior. When disabled, server defaults are used.';

  @override
  String get settingsUseCustomParams => 'Use custom parameters';

  @override
  String get settingsUseCustomParamsDescription => 'When disabled, the model uses its default settings. Enable for precise control over quality and style.';

  @override
  String get settingsTemperature => 'Temperature';

  @override
  String get settingsTemperatureDescription => 'Controls randomness. Low values (0.2–0.5) make responses predictable and dry. High values (0.9–1.2) — diverse and creative. For RP: 0.9–1.1 recommended.';

  @override
  String get settingsTopP => 'Top P';

  @override
  String get settingsTopPDescription => 'Nucleus sampling. Filters out tokens with low cumulative probability. 0.9–0.95 — good balance of quality and diversity.';

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopKDescription => 'Limits selection to K most probable tokens. 40 — standard value for most tasks.';

  @override
  String get settingsMinP => 'Min P';

  @override
  String get settingsMinPDescription => 'Minimum probability relative to the best token. Filters out strange tokens (e.g., sudden English words) without killing creativity. 0.05–0.1 is optimal.';

  @override
  String get settingsRepeatPenalty => 'Repeat Penalty';

  @override
  String get settingsRepeatPenaltyDescription => 'Penalty for repetitions. Low (1.0–1.05) — natural speech with repetitions. High (1.15+) — model avoids repetitions but speech becomes wooden. For RP: 1.05–1.1.';

  @override
  String get settingsNumCtx => 'Context size (num_ctx)';

  @override
  String get settingsNumCtxDescription => 'Maximum tokens in request (history + response). Larger values allow longer conversations but require more memory. 32768 — good balance.';

  @override
  String get settingsParamsReset => 'Reset to recommended';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get chatCard => 'Character card of this chat';

  @override
  String get chatCardHint => 'Overrides the global card for this chat. Leave empty to use the global one.';

  @override
  String get chatCardSaved => 'Card saved';

  @override
  String get rpStateTitle => 'Scene state';

  @override
  String get rpStateEmpty => 'No state yet';

  @override
  String get rpStateEditTitle => 'Scene state (JSON)';

  @override
  String get rpStateEdit => 'Edit';

  @override
  String get rpStateReset => 'Reset';

  @override
  String get rpStateSaved => 'State saved';

  @override
  String get rpStateInvalid => 'Invalid JSON object';

  @override
  String get rpStateResetDone => 'State reset';

  @override
  String get rpRegenerate => 'Regenerate';

  @override
  String get rpStateToggle => 'Scene state (RP)';

  @override
  String get rpStateToggleDescription => 'RP Mode: The model keeps a hidden <state> JSON snapshot of the scene and updates it with every reply.';

  @override
  String get rpStateRefresh => 'Refresh scene state';

  @override
  String get rpStateRefreshDone => 'Scene state updated';

  @override
  String get rpStateRefreshFailed => 'Couldn\'t update scene state';

  @override
  String get rpStateUpdating => '*[updating scene state...]*';

  @override
  String get chatCards => 'RP cards';

  @override
  String get chatCardsHint => 'General rules, world and character descriptions for this chat.';

  @override
  String get chatCardsEmpty => 'No cards yet. The global card applies if set.';

  @override
  String get chatCardsNeedChat => 'Send the first message to create the chat, then add cards.';

  @override
  String get chatCardAdd => 'Add card';

  @override
  String get chatCardUntitled => 'Untitled card';

  @override
  String get chatCardTitle => 'Title';

  @override
  String get chatCardTitleHint => 'e.g. World rules, Alice, Bob';

  @override
  String get chatCardTextLabel => 'Card text';

  @override
  String get chatCardTextHint => 'Character description, world rules, writing style...';

  @override
  String get chatCardNewTitle => 'New card';

  @override
  String get chatCardEditTitle => 'Edit card';

  @override
  String get chatCardEdit => 'Edit card';

  @override
  String get chatCardDelete => 'Delete card';

  @override
  String get chatCardDeleteTitle => 'Delete this card?';

  @override
  String get chatCardDeleteDescription => 'Its text will no longer be sent to the model.';

  @override
  String get chatCardDeleted => 'Card deleted';

  @override
  String get rpStateParams => 'State parameters';

  @override
  String get rpStateParamsTitle => 'Scene state parameters';

  @override
  String get rpStateParamsHint => 'What the snapshot should track, comma-separated. Depends on the RP: appearance, inventory, relationships... Leave empty for the default list.';

  @override
  String get rpStateParamsSaved => 'State parameters saved';

  @override
  String get rpStatePromptLabel => 'State rule prompt';

  @override
  String get rpStateParamsLabel => 'Tracked parameters';

  @override
  String rpStatePromptHint(String token) {
    return 'Instruction sent to the model. $token is replaced with the parameters below. Empty or unchanged = built-in rule.';
  }

  @override
  String get emptyAiResponse => '_Empty AI response, try restarting conversation_';

  @override
  String get rpScenesTitle => 'Scenes';

  @override
  String get rpScenesHint => 'End a scene to replace its messages in the model\'s context with a summary. The chat itself stays untouched.';

  @override
  String get rpScene => 'Scene';

  @override
  String get rpSceneEnd => 'End scene';

  @override
  String get rpSceneNothing => 'No new messages since the last summary';

  @override
  String get rpSceneDone => 'Scene summarized';

  @override
  String get rpSceneFailed => 'Couldn\'t summarize the scene';

  @override
  String get rpSceneEdit => 'Scene summary';

  @override
  String get rpSceneSave => 'Save';

  @override
  String get rpSceneRegenerate => 'Regenerate summary';

  @override
  String get rpSceneDelete => 'Delete summary (messages return to the context)';

  @override
  String get rpModeToggle => 'Roleplay mode';

  @override
  String get rpModeToggleHint => 'Scene state and scene summaries. Works without character cards too.';

  @override
  String rpSceneProgress(String part) {
    return 'Summarizing scene… part $part';
  }

  @override
  String get rpSceneNoModel => 'Select a model first';

  @override
  String rpSceneRateLimit(int seconds) {
    return 'Provider request limit hit — retrying in ${seconds}s…';
  }

  @override
  String get rpPrologue => 'Prologue';

  @override
  String get rpPrologueEmpty => 'Empty — tap to paste a backstory from another chat';

  @override
  String get rpPrologueHint => 'Paste a summary from another chat. Sent before this chat\'s scenes; not tied to any message.';

  @override
  String rpSceneMergeProgress(String part) {
    return 'Summarizing scene… merging parts $part';
  }

  @override
  String get chatNavEnds => 'Start / end';

  @override
  String get chatNavUser => 'By user messages';

  @override
  String get chatNavScenes => 'By scene boundaries';
}
