// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Ollama';

  @override
  String get optionNewChat => 'Новый чат';

  @override
  String get optionSettings => 'Настройки';

  @override
  String get optionInstallPwa => 'Установить веб-приложение';

  @override
  String get optionNoChatFound => 'Чаты не найдены';

  @override
  String get tipPrefix => 'Совет: ';

  @override
  String get tip0 => 'Редактируйте сообщения долгим нажатием';

  @override
  String get tip1 => 'Удаляйте сообщения двойным нажатием';

  @override
  String get tip2 => 'Вы можете изменить тему в настройках';

  @override
  String get tip3 => 'Выберите мультимодальную модель для отправки изображений';

  @override
  String get tip4 => 'Чаты сохраняются автоматически';

  @override
  String get deleteChat => 'Удалить чат';

  @override
  String get renameChat => 'Переименовать';

  @override
  String get takeImage => 'Сделать фото';

  @override
  String get uploadImage => 'Загрузить изображение';

  @override
  String get notAValidImage => 'Недопустимое изображение';

  @override
  String get imageOnlyConversation => 'Диалог только с изображениями';

  @override
  String get messageInputPlaceholder => 'Сообщение...';

  @override
  String get tooltipAttachment => 'Вложения';

  @override
  String get tooltipSend => 'Отправить';

  @override
  String get tooltipSave => 'Сохранить';

  @override
  String get tooltipLetAIThink => 'Дать ИИ подумать';

  @override
  String get tooltipAddHostHeaders => 'Добавить заголовки хоста';

  @override
  String get tooltipReset => 'Сбросить';

  @override
  String get tooltipOptions => 'Опции';

  @override
  String get noModelSelected => 'Модель не выбрана';

  @override
  String get noHostSelected => 'Хост не выбран';

  @override
  String get noSelectedModel => 'Модель не выбрана';

  @override
  String get newChatTitle => 'Новый чат';

  @override
  String get modelDialogAddModel => 'Добавить модель';

  @override
  String get modelDialogAddPromptTitle => 'Название промпта';

  @override
  String get modelDialogAddPromptDescription => 'Описание пользовательского промпта';

  @override
  String get modelDialogAddPromptAlreadyExists => 'Промпт с таким именем уже существует';

  @override
  String get modelDialogAddPromptInvalid => 'Недопустимое имя промпта';

  @override
  String get modelDialogAddAllowanceTitle => 'Разрешение модели';

  @override
  String get modelDialogAddAllowanceDescription => 'Разрешить загрузку этой модели?';

  @override
  String get modelDialogAddAllowanceAllow => 'Разрешить';

  @override
  String get modelDialogAddAllowanceDeny => 'Запретить';

  @override
  String modelDialogAddAssuranceTitle(String model) {
    return 'Добавить $model?';
  }

  @override
  String modelDialogAddAssuranceDescription(String model) {
    return 'Нажатие «Добавить» скачает модель «$model» с сервера Ollama на ваш хост.\nЭто может занять время. Действие нельзя отменить.\nЕсли приложение закроется во время загрузки, оно продолжится при повторном вводе имени.';
  }

  @override
  String get modelDialogAddAssuranceAdd => 'Скачать';

  @override
  String get modelDialogAddAssuranceCancel => 'Отмена';

  @override
  String get modelDialogAddDownloadPercentLoading => 'Подготовка...';

  @override
  String modelDialogAddDownloadPercent(String percent) {
    return 'Загрузка $percent%';
  }

  @override
  String get modelDialogAddDownloadFailed => 'Не удалось загрузить модель';

  @override
  String get modelDialogAddDownloadSuccess => 'Модель успешно загружена';

  @override
  String get deleteDialogTitle => 'Удалить';

  @override
  String get deleteDialogDescription => 'Вы уверены, что хотите удалить это?';

  @override
  String get deleteDialogDelete => 'Удалить';

  @override
  String get deleteDialogCancel => 'Отмена';

  @override
  String get dialogEnterNewTitle => 'Введите новое название';

  @override
  String get dialogEditMessageTitle => 'Редактировать сообщение';

  @override
  String get settingsTitleBehavior => 'Поведение';

  @override
  String get settingsDescriptionBehavior => 'Настройки поведения модели';

  @override
  String get settingsTitleInterface => 'Интерфейс';

  @override
  String get settingsDescriptionInterface => 'Настройки внешнего вида';

  @override
  String get settingsTitleVoice => 'Голос';

  @override
  String get settingsDescriptionVoice => 'Настройки голосового ввода и вывода';

  @override
  String get settingsTitleExport => 'Экспорт и импорт';

  @override
  String get settingsDescriptionExport => 'Управление данными чатов';

  @override
  String get settingsTitleAbout => 'О приложении';

  @override
  String get settingsDescriptionAbout => 'Информация о версии и лицензии';

  @override
  String get settingsSavedAutomatically => 'Настройки сохраняются автоматически';

  @override
  String get settingsExperimentalAlpha => 'Альфа-функции';

  @override
  String get settingsExperimentalAlphaDescription => 'Нестабильные функции на ранней стадии';

  @override
  String get settingsExperimentalAlphaFeature => 'Альфа';

  @override
  String get settingsExperimentalBeta => 'Бета-функции';

  @override
  String get settingsExperimentalBetaDescription => 'Функции в стадии тестирования';

  @override
  String get settingsExperimentalBetaFeature => 'Бета';

  @override
  String get settingsExperimentalDeprecated => 'Устаревшие';

  @override
  String get settingsExperimentalDeprecatedDescription => 'Функции, которые будут удалены';

  @override
  String get settingsExperimentalDeprecatedFeature => 'Устарело';

  @override
  String get settingsHost => 'Адрес хоста';

  @override
  String get settingsHostValid => 'Хост доступен';

  @override
  String get settingsHostChecking => 'Проверка...';

  @override
  String settingsHostInvalid(String type) {
    String _temp0 = intl.Intl.selectLogic(
      type,
      {
        'url': 'Неверный URL',
        'host': 'Неверный хост',
        'timeout': 'Сервер не отвечает',
        'ratelimit': 'Слишком много запросов',
        'other': 'Ошибка запроса',
      },
    );
    return '$_temp0';
  }

  @override
  String get settingsHostHeaderTitle => 'Пользовательские заголовки';

  @override
  String get settingsHostHeaderInvalid => 'Неверный формат заголовка';

  @override
  String settingsHostInvalidDetailed(String type) {
    String _temp0 = intl.Intl.selectLogic(
      type,
      {
        'url': 'Введённый URL имеет неверный формат.',
        'other': 'Указанный хост недоступен. Проверьте адрес и попробуйте снова.',
      },
    );
    return '$_temp0';
  }

  @override
  String get settingsSystemMessage => 'Инструкция по-умолчанию (обычные чаты)';

  @override
  String get settingsDisableMarkdown => 'Отключить Markdown';

  @override
  String get settingsBehaviorNotUpdatedForOlderChats => 'Не применяется к старым чатам';

  @override
  String get settingsShowModelTags => 'Показывать теги моделей';

  @override
  String get settingsPreloadModels => 'Предварительно загружать список моделей';

  @override
  String get settingsResetOnModelChange => 'Сбрасывать при смене модели';

  @override
  String get settingsRequestTypeStream => 'Потоковый запрос';

  @override
  String get settingsRequestTypeRequest => 'Обычный запрос';

  @override
  String get settingsGenerateTitles => 'Генерировать названия чатов';

  @override
  String get settingsEnableEditing => 'Разрешить редактирование';

  @override
  String get settingsAskBeforeDelete => 'Спрашивать перед удалением';

  @override
  String get settingsShowTips => 'Показывать советы';

  @override
  String get settingsKeepModelLoadedAlways => 'Всегда держать модель загруженной';

  @override
  String get settingsKeepModelLoadedNever => 'Никогда не держать модель загруженной';

  @override
  String get settingsKeepModelLoadedFor => 'Держать модель загруженной (мин)';

  @override
  String settingsKeepModelLoadedSet(String minutes) {
    return 'Держать модель загруженной $minutes мин';
  }

  @override
  String get settingsTimeoutMultiplier => 'Множитель таймаута';

  @override
  String get settingsTimeoutMultiplierDescription => 'Множитель для таймаутов запросов';

  @override
  String get settingsTimeoutMultiplierExample => 'Например: 2.0';

  @override
  String get settingsEnableHapticFeedback => 'Виброотклик';

  @override
  String get settingsMaximizeOnStart => 'Разворачивать при запуске';

  @override
  String get settingsBrightnessSystem => 'Системная';

  @override
  String get settingsBrightnessLight => 'Светлая';

  @override
  String get settingsBrightnessDark => 'Темная';

  @override
  String get settingsThemeDevice => 'Как в системе';

  @override
  String get settingsThemeOllama => 'Ollama';

  @override
  String get settingsTemporaryFixes => 'Временные исправления';

  @override
  String get settingsTemporaryFixesDescription => 'Обходные решения для известных проблем';

  @override
  String get settingsTemporaryFixesInstructions => 'Инструкции';

  @override
  String get settingsTemporaryFixesNoFixes => 'Нет доступных исправлений';

  @override
  String get settingsVoicePermissionLoading => 'Запрос разрешения...';

  @override
  String get settingsVoiceTtsNotSupported => 'TTS не поддерживается';

  @override
  String get settingsVoiceTtsNotSupportedDescription => 'Ваше устройство не поддерживает синтез речи';

  @override
  String get settingsVoicePermissionNot => 'Разрешение не предоставлено';

  @override
  String get settingsVoiceNotEnabled => 'Голос не включён';

  @override
  String get settingsVoiceNotSupported => 'Голос не поддерживается';

  @override
  String get settingsVoiceEnable => 'Включить голос';

  @override
  String get settingsVoiceNoLanguage => 'Язык не выбран';

  @override
  String get settingsVoiceLimitLanguage => 'Ограничить язык';

  @override
  String get settingsVoicePunctuation => 'Автоматическая пунктуация';

  @override
  String get settingsExportChats => 'Экспорт чатов';

  @override
  String get settingsExportChatsSuccess => 'Чаты успешно экспортированы';

  @override
  String get settingsImportChats => 'Импорт чатов';

  @override
  String get settingsImportChatsTitle => 'Импорт чатов';

  @override
  String get settingsImportChatsDescription => 'Импортировать чаты из файла';

  @override
  String get settingsImportChatsImport => 'Импортировать';

  @override
  String get settingsImportChatsCancel => 'Отмена';

  @override
  String get settingsImportChatsSuccess => 'Чаты успешно импортированы';

  @override
  String get settingsExportInfo => 'Информация об экспорте';

  @override
  String get settingsExportWarning => 'Предупреждение';

  @override
  String get messageActionEdit => 'Редактировать';

  @override
  String get messageActionDelete => 'Удалить';

  @override
  String get messageActionDeleteBelow => 'Удалить и всё ниже';

  @override
  String messagesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сообщений удалено',
      few: '$count сообщения удалены',
      one: 'Сообщение удалено',
    );
    return '$_temp0';
  }

  @override
  String get undo => 'Отменить';

  @override
  String get tipMessageActions => 'Долгое нажатие на сообщение — действия';

  @override
  String get statsTitle => 'Статистика';

  @override
  String get statsModel => 'Модель';

  @override
  String get statsSpeed => 'Скорость';

  @override
  String get statsOutputTokens => 'Сгенерировано токенов';

  @override
  String statsReasoningTokens(int count) {
    return '$count на размышления';
  }

  @override
  String get statsPromptTokens => 'Токенов промпта';

  @override
  String statsCachedTokens(int count) {
    return '$count из кэша';
  }

  @override
  String get statsPromptSpeed => 'Скорость промпта';

  @override
  String get statsFirstToken => 'Время до первого токена';

  @override
  String get statsGenerationTime => 'Время генерации';

  @override
  String get statsLoadTime => 'Время загрузки';

  @override
  String get statsTotalTime => 'Общее время';

  @override
  String get statsStopped => 'Остановлено';

  @override
  String get statsTruncated => 'Обрезано';

  @override
  String get statsEstimated => 'Примерно';

  @override
  String get statsNoTokens => 'Нет данных о токенах';

  @override
  String get attachmentNoApp => 'Нет приложения для открытия';

  @override
  String get attachmentOpenWith => 'Открыть с помощью';

  @override
  String get settingsImportChatsChoice => 'Выберите действие';

  @override
  String get settingsImportChatsMerge => 'Объединить';

  @override
  String get settingsImportChatsReplace => 'Заменить';

  @override
  String get settingsImportChatsFailed => 'Не удалось импортировать';

  @override
  String settingsImportChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Импортировано $count чатов',
      few: 'Импортировано $count чата',
      one: 'Импортирован 1 чат',
    );
    return '$_temp0';
  }

  @override
  String get settingsImportChatsMergeInfo => 'Существующие чаты будут сохранены';

  @override
  String get settingsUpdateCheck => 'Проверить обновления';

  @override
  String get settingsUpdateChecking => 'Проверка...';

  @override
  String get settingsUpdateLatest => 'У вас последняя версия';

  @override
  String settingsUpdateAvailable(String version) {
    return 'Доступно обновление (v$version)';
  }

  @override
  String get settingsUpdateRateLimit => 'Превышен лимит запросов';

  @override
  String get settingsUpdateIssue => 'Ошибка проверки обновлений';

  @override
  String get settingsUpdateDialogTitle => 'Доступно обновление';

  @override
  String get settingsUpdateDialogDescription => 'Новая версия готова к установке';

  @override
  String get settingsUpdateChangeLog => 'Список изменений';

  @override
  String get settingsUpdateDialogUpdate => 'Обновить';

  @override
  String get settingsUpdateDialogCancel => 'Позже';

  @override
  String get settingsCheckForUpdates => 'Проверять обновления';

  @override
  String get settingsGithub => 'GitHub';

  @override
  String get settingsReportIssue => 'Сообщить о проблеме';

  @override
  String get settingsLicenses => 'Лицензии';

  @override
  String settingsVersion(String version) {
    return 'Ollama App v$version';
  }

  @override
  String get attachFile => 'Прикрепить файл';

  @override
  String attachmentUnsupported(String name) {
    return '$name нельзя прикрепить. Поддерживаются текст, код, PDF и изображения.';
  }

  @override
  String get attachmentTruncated => 'Файл обрезан из-за размера';

  @override
  String get attachmentImageMaybeUnsupported => 'Изображение может не поддерживаться этой моделью';

  @override
  String get dictationStart => 'Начать запись';

  @override
  String get dictationStop => 'Остановить запись';

  @override
  String get dictationListening => 'Слушаю...';

  @override
  String get dictationPermissionDenied => 'Доступ к микрофону запрещён';

  @override
  String get dictationUnavailable => 'Голосовой ввод недоступен';

  @override
  String get stopGenerating => 'Остановить';

  @override
  String get retry => 'Повторить';

  @override
  String get readAloud => 'Прочитать вслух';

  @override
  String get readAloudStop => 'Остановить чтение';

  @override
  String get copyMessage => 'Копировать сообщение';

  @override
  String get copiedToClipboard => 'Скопировано в буфер обмена';

  @override
  String get noOpenAiHostSelected => 'Хост OpenAI не выбран';

  @override
  String get settingsOpenAiHost => 'Хост OpenAI';

  @override
  String get settingsOpenAiHostDescription => 'URL OpenAI-совместимого API';

  @override
  String get settingsOpenAiKeyTitle => 'API-ключ OpenAI';

  @override
  String get settingsOpenAiKeyDescription => 'Ваш API-ключ';

  @override
  String settingsOpenAiConnected(String count) {
    return 'Подключено, доступно моделей: $count';
  }

  @override
  String get settingsTitleSpeech => 'Речь';

  @override
  String get settingsDescriptionSpeech => 'Настройки распознавания и синтеза речи';

  @override
  String get speechSectionStt => 'Распознавание речи (STT)';

  @override
  String get speechSectionTts => 'Синтез речи (TTS)';

  @override
  String get speechSectionServers => 'Серверы речи';

  @override
  String get speechEngineDevice => 'Устройство';

  @override
  String get speechEngineDeviceSttDescription => 'Использовать системное распознавание речи';

  @override
  String get speechEngineDeviceTtsDescription => 'Использовать системный синтез речи';

  @override
  String get speechServersDescription => 'Добавить серверы для распознавания и синтеза речи';

  @override
  String get speechServerAdd => 'Добавить сервер';

  @override
  String get speechServerNew => 'Новый сервер';

  @override
  String get speechServerEdit => 'Редактировать сервер';

  @override
  String get speechServerDelete => 'Удалить сервер';

  @override
  String get speechServerName => 'Название';

  @override
  String get speechServerUrl => 'URL';

  @override
  String get speechServerUrlDescription => 'Адрес сервера, например http://localhost:8080';

  @override
  String get speechServerKey => 'API-ключ';

  @override
  String get speechServerSttModel => 'Модель STT';

  @override
  String get speechServerSttLanguage => 'Язык';

  @override
  String get speechServerSttLanguageDescription => 'Язык для распознавания речи';

  @override
  String get speechServerTtsModel => 'Модель TTS';

  @override
  String get speechServerTtsVoice => 'Голос';

  @override
  String get speechServerTtsFormat => 'Формат аудио';

  @override
  String get speechServerTestStt => 'Тест STT';

  @override
  String get speechServerTestListening => 'Слушаю...';

  @override
  String get speechServerTestNothing => 'Ничего не услышано';

  @override
  String get speechServerTestTts => 'Тест TTS';

  @override
  String get speechServerTestSample => 'Привет, это тест синтеза речи.';

  @override
  String get dictationTranscribing => 'Распознавание речи...';

  @override
  String speechServerTestHeard(String text) {
    return 'Распознано: $text';
  }

  @override
  String get thinkingActive => 'Размышляет...';

  @override
  String get thinkingDone => 'Размышление завершено';

  @override
  String get thinkingDoneBrief => 'Размышление';

  @override
  String thinkingDoneSeconds(int seconds) {
    return 'Думал $seconds сек';
  }

  @override
  String get thinkingToggleOn => 'Вкл. размышления';

  @override
  String get thinkingToggleOff => 'Выкл. размышления';

  @override
  String get settingsServers => 'Серверы';

  @override
  String get settingsServersEmpty => 'Нет добавленных серверов';

  @override
  String get serverAdd => 'Добавить сервер';

  @override
  String get serverNew => 'Новый сервер';

  @override
  String get serverEdit => 'Редактировать сервер';

  @override
  String get serverDelete => 'Удалить сервер';

  @override
  String serverDeleteTitle(String server) {
    return 'Удалить $server?';
  }

  @override
  String get serverDeleteDescription => 'Её модели исчезнут из списка. Чаты останутся, но продолжить их с этими моделями нельзя — нужно выбрать другую.';

  @override
  String get serverName => 'Название';

  @override
  String get serverNameDescription => 'Например: \'Мой домашний Ollama\'';

  @override
  String get serverTypeOllama => 'Ollama';

  @override
  String get serverTypeOpenAi => 'OpenAI-совместимый';

  @override
  String get serverTypeOpenAiShort => 'OpenAI';

  @override
  String get serverUrl => 'URL сервера';

  @override
  String get serverKeyDescription => 'Оставьте пустым, если не требуется';

  @override
  String get serverHeaders => 'Заголовки';

  @override
  String get serverHeaderName => 'Имя заголовка';

  @override
  String get serverHeaderValue => 'Значение';

  @override
  String get serverHeaderAdd => 'Добавить заголовок';

  @override
  String get serverHeaderRemove => 'Удалить';

  @override
  String get serverTest => 'Проверить';

  @override
  String get serverRecheck => 'Перепроверить';

  @override
  String get modelServerMissing => 'Сервер не выбран';

  @override
  String get modelPickerSearch => 'Поиск модели...';

  @override
  String get modelPickerClearSearch => 'Очистить поиск';

  @override
  String get modelPickerAllServers => 'Все серверы';

  @override
  String get modelPickerNoModels => 'Модели не найдены';

  @override
  String modelPickerNoMatch(String query) {
    return 'Нет моделей по запросу «$query»';
  }

  @override
  String get modelPickerRetry => 'Повторить';

  @override
  String get modelPickerVision => 'Зрение (изображения)';

  @override
  String get modelPickerThinking => 'Размышления';

  @override
  String get modelPickerPull => 'Скачать';

  @override
  String get modelPickerPullTarget => 'Целевая модель';

  @override
  String get settingsGenerationParams => 'Параметры генерации';

  @override
  String get settingsGenerationParamsDescription => 'Настройте поведение модели. Если выключено — используются настройки сервера по умолчанию.';

  @override
  String get settingsUseCustomParams => 'Использовать пользовательские параметры';

  @override
  String get settingsUseCustomParamsDescription => 'Если выключено, модель использует свои стандартные настройки. Включите для точной настройки качества и стиля.';

  @override
  String get settingsTemperature => 'Temperature';

  @override
  String get settingsTemperatureDescription => 'Контролирует случайность. Низкие значения (0.2–0.5) делают ответы предсказуемыми и сухими. Высокие (0.9–1.2) — разнообразными и креативными. Для RP рекомендуется 0.9–1.1.';

  @override
  String get settingsTopP => 'Top P';

  @override
  String get settingsTopPDescription => 'Ядерная выборка. Отсеивает токены с низкой совокупной вероятностью. 0.9–0.95 — хороший баланс между качеством и разнообразием.';

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopKDescription => 'Ограничивает выбор K наиболее вероятных токенов. 40 — стандартное значение для большинства задач.';

  @override
  String get settingsMinP => 'Min P';

  @override
  String get settingsMinPDescription => 'Минимальная вероятность относительно лучшего токена. Отсеивает странные токены (например, внезапные английские слова), не душа креативность. 0.05–0.1 — оптимально.';

  @override
  String get settingsRepeatPenalty => 'Repeat Penalty';

  @override
  String get settingsRepeatPenaltyDescription => 'Штраф за повторения. Низкие (1.0–1.05) — естественная речь с повторами. Высокие (1.15+) — модель избегает повторов, но речь становится деревянной. Для RP: 1.05–1.1.';

  @override
  String get settingsNumCtx => 'Размер контекста (num_ctx)';

  @override
  String get settingsNumCtxDescription => 'Максимальное количество токенов в запросе (история + ответ). Большие значения позволяют вести длинные диалоги, но требуют больше памяти. 32768 — хороший баланс.';

  @override
  String get settingsParamsReset => 'Сбросить к рекомендуемым';

  @override
  String get save => 'Сохранить';

  @override
  String get cancel => 'Отмена';

  @override
  String get chatCard => 'Карточка персонажа этого чата';

  @override
  String get chatCardHint => 'Переопределяет глобальную карточку для этого чата. Оставьте пустой, чтобы использовать глобальную.';

  @override
  String get chatCardSaved => 'Карточка сохранена';

  @override
  String get rpStateTitle => 'Состояние сцены';

  @override
  String get rpStateEmpty => 'Состояния пока нет';

  @override
  String get rpStateEditTitle => 'Состояние сцены (JSON)';

  @override
  String get rpStateEdit => 'Редактировать';

  @override
  String get rpStateReset => 'Сбросить';

  @override
  String get rpStateSaved => 'Состояние сохранено';

  @override
  String get rpStateInvalid => 'Неверный JSON-объект';

  @override
  String get rpStateResetDone => 'Состояние сброшено';

  @override
  String get rpRegenerate => 'Перегенерировать';

  @override
  String get rpStateToggle => 'Состояние сцены (RP)';

  @override
  String get rpStateToggleDescription => 'Внутри RP-режима модель ведёт скрытый JSON-снимок сцены <state> и обновляет его в каждом ответе.';

  @override
  String get rpStateRefresh => 'Обновить состояние сцены';

  @override
  String get rpStateRefreshDone => 'Состояние сцены обновлено';

  @override
  String get rpStateRefreshFailed => 'Не удалось обновить состояние сцены';

  @override
  String get rpStateUpdating => '*[обновление состояния сцены...]*';

  @override
  String get chatCards => 'RP карточки';

  @override
  String get chatCardsHint => 'Общие правила, описания мира и персонажей для этого чата.';

  @override
  String get chatCardsEmpty => 'Карточек пока нет. Если задана глобальная карточка, применяется она.';

  @override
  String get chatCardsNeedChat => 'Отправьте первое сообщение, чтобы создать чат, затем добавляйте карточки.';

  @override
  String get chatCardAdd => 'Добавить карточку';

  @override
  String get chatCardUntitled => 'Карточка без названия';

  @override
  String get chatCardTitle => 'Название';

  @override
  String get chatCardTitleHint => 'например: Правила мира, Алиса, Борис';

  @override
  String get chatCardTextLabel => 'Текст карточки';

  @override
  String get chatCardTextHint => 'Описание персонажа, правила мира, стиль повествования...';

  @override
  String get chatCardNewTitle => 'Новая карточка';

  @override
  String get chatCardEditTitle => 'Редактирование карточки';

  @override
  String get chatCardEdit => 'Редактировать карточку';

  @override
  String get chatCardDelete => 'Удалить карточку';

  @override
  String get chatCardDeleteTitle => 'Удалить эту карточку?';

  @override
  String get chatCardDeleteDescription => 'Её текст больше не будет отправляться модели.';

  @override
  String get chatCardDeleted => 'Карточка удалена';

  @override
  String get rpStateParams => 'Параметры состояния';

  @override
  String get rpStateParamsTitle => 'Параметры состояния сцены';

  @override
  String get rpStateParamsHint => 'Что отслеживать в снимке сцены, через запятую. Зависит от конкретного RP: внешность героев, инвентарь, отношения... Пустое поле — список по умолчанию.';

  @override
  String get rpStateParamsSaved => 'Параметры состояния сохранены';

  @override
  String get rpStatePromptLabel => 'Промпт правила состояния';

  @override
  String get rpStateParamsLabel => 'Отслеживаемые параметры';

  @override
  String rpStatePromptHint(String token) {
    return 'Инструкция для модели. $token подставляется из списка параметров ниже. Пустое поле или значение по умолчанию — встроенное правило.';
  }

  @override
  String get emptyAiResponse => '_Пустой ответ модели — попробуйте начать разговор заново_';

  @override
  String get rpScenesTitle => 'Сцены';

  @override
  String get rpScenesHint => 'Завершите сцену — её сообщения заменятся саммари в контексте модели. Сам чат останется нетронутым.';

  @override
  String get rpScene => 'Сцена';

  @override
  String get rpSceneEnd => 'Завершить сцену';

  @override
  String get rpSceneNothing => 'После последней суммаризации нет новых сообщений';

  @override
  String get rpSceneDone => 'Сцена суммаризирована';

  @override
  String get rpSceneFailed => 'Не удалось суммаризировать сцену';

  @override
  String get rpSceneEdit => 'Саммари сцены';

  @override
  String get rpSceneSave => 'Сохранить';

  @override
  String get rpSceneRegenerate => 'Пересобрать саммари';

  @override
  String get rpSceneDelete => 'Удалить саммари (сообщения вернутся в контекст)';

  @override
  String get rpModeToggle => 'Режим RP';

  @override
  String get rpModeToggleHint => 'Состояние сцены и саммари сцен. Работает и без карточек персонажей.';

  @override
  String rpSceneProgress(String part) {
    return 'Саммари сцены… часть $part';
  }

  @override
  String get rpSceneNoModel => 'Сначала выберите модель';

  @override
  String rpSceneRateLimit(int seconds) {
    return 'Лимит запросов провайдера — повтор через $seconds с…';
  }

  @override
  String get rpPrologue => 'Пролог';

  @override
  String get rpPrologueEmpty => 'Пусто — нажмите, чтобы вставить предысторию из другого чата';

  @override
  String get rpPrologueHint => 'Вставьте саммари из другого чата. Отправляется перед сценами этого чата; не привязано к сообщениям.';

  @override
  String rpSceneMergeProgress(String part) {
    return 'Саммари сцены… сведение частей $part';
  }

  @override
  String get chatNavEnds => 'Начало / конец';

  @override
  String get chatNavUser => 'По сообщениям пользователя';

  @override
  String get chatNavScenes => 'По границам сцен';
}
