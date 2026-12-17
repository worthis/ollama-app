import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:ollama_app/l10n/gen/app_localizations.dart';

import 'screen_settings.dart';
import 'screen_voice.dart';
import 'screen_welcome.dart';
import 'worker/setter.dart';
import 'worker/haptic.dart';
import 'worker/sender.dart';
import 'worker/desktop.dart';
import 'worker/theme.dart';
import 'worker/update.dart';
import 'worker/clients.dart';
import 'worker/chat_store.dart';
import 'worker/composer.dart';
import 'worker/llm.dart';
import 'worker/servers.dart';
import 'worker/message_actions.dart';
import 'worker/message_stats.dart';
import 'worker/read_aloud.dart';
import 'worker/thinking.dart';
import 'worker/rp_state.dart';
import 'worker/rp_cards.dart';
import 'worker/rp_scenes.dart';
import 'widgets/scene_boundary.dart';
import 'widgets/chat_nav.dart';

import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
// ignore: depend_on_referenced_packages
import 'package:markdown/markdown.dart' as md;
import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:version/version.dart';
import 'package:pwa_install/pwa_install.dart' as pwa;
import 'package:universal_html/html.dart' as html;

// client configuration

// use host or not, if false dialog is shown
const bool useHost = false;
// host of ollama, must be accessible from the client, without trailing slash
// ! will always be accepted as valid, even if [useHost] is false
const String fixedHost = "http://example.com:11434";
// use model or not, if false selector is shown
const bool useModel = false;
// model name as string, must be valid ollama model!
const String fixedModel = "gemma";
// recommended models, shown with a star in model selector
const List<String> recommendedModels = ["gemma", "llama3"];
// allow opening of settings
const bool allowSettings = true;
// allow multiple chats
const bool allowMultipleChats = true;

// client configuration end

SharedPreferences? prefs;

String? model;

bool multimodal = false;

List<types.Message> messages = [];
String? chatUuid;
bool chatAllowed = true;
String hoveredChat = "";

GlobalKey<ChatState>? chatKey;
final user = types.User(id: const Uuid().v4());
final assistant = types.User(id: const Uuid().v4());

bool settingsOpen = false;
bool desktopTitleVisible = true;
bool logoVisible = true;
bool menuVisible = false;
bool sendable = false;
bool updateDetectedOnStart = false;
double sidebarIconSize = 1;

SpeechToText speech = SpeechToText();
FlutterTts voice = FlutterTts();
bool voiceSupported = false;

BuildContext? mainContext;
void Function(void Function())? setGlobalState;
void Function(void Function())? setMainAppState;

final ValueNotifier<Map<String, dynamic>?> rpStateNotifier = ValueNotifier(
  null,
);

void main() {
  pwa.PWAInstall().setup(installCallback: () {});

  try {
    HttpOverrides.global = OllamaHttpOverrides();
  } catch (_) {}

  runApp(const App());

  if (desktopFeature()) {
    doWhenWindowReady(() {
      appWindow.minSize = const Size(600, 450);
      appWindow.size = const Size(1200, 650);
      appWindow.alignment = Alignment.center;
      if (prefs!.getBool("maximizeOnStart") ?? false) {
        appWindow.maximize();
      }
      appWindow.show();
    });
  }
}

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  @override
  void initState() {
    super.initState();

    void load() async {
      try {
        await FlutterDisplayMode.setHighRefreshRate();
      } catch (_) {}

      SharedPreferences.setPrefix("ollama.");
      SharedPreferences tmp = await SharedPreferences.getInstance();
      final started = DateTime.now();
      await initChatStore(tmp);
      // files of deleted messages and leftover copies of picked files
      sweepChatFiles();
      cleanTemporaryAttachments(started);
      setState(() {
        prefs = tmp;
      });

      try {
        if ((await Permission.bluetoothConnect.isGranted) &&
            (await Permission.microphone.isGranted)) {
          voiceSupported = await speech.initialize();
        } else {
          prefs!.setBool("voiceModeEnabled", false);
          voiceSupported = false;
        }
      } catch (_) {
        prefs!.setBool("voiceModeEnabled", false);
        voiceSupported = false;
      }
    }

    load();
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        colorSchemeLight = lightDynamic;
        colorSchemeDark = darkDynamic;
        return StatefulBuilder(
          builder: (context, setState) {
            setMainAppState = setState;
            return MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              localeListResolutionCallback: (deviceLocales, supportedLocales) {
                if (deviceLocales != null) {
                  for (final locale in deviceLocales) {
                    var newLocale = Locale(locale.languageCode);
                    if (supportedLocales.contains(newLocale)) {
                      return locale;
                    }
                  }
                }
                return const Locale("en");
              },
              onGenerateTitle: (context) {
                return AppLocalizations.of(context)!.appTitle;
              },
              theme: themeLight(),
              darkTheme: themeDark(),
              themeMode: themeMode(),
              home: const MainApp(),
            );
          },
        );
      },
    );
  }
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  int tipId = Random().nextInt(5);

  double _drawerSwipeDx = 0;
  // one gesture opens a drawer only once
  bool _drawerSwipeFired = false;

  List<Widget> sidebar(BuildContext context, Function setState) {
    var padding = EdgeInsets.only(
      left: desktopLayoutRequired(context) ? 17 : 12,
      right: desktopLayoutRequired(context) ? 17 : 12,
    );
    return List.from([
      (desktopLayoutNotRequired(context) || kIsWeb)
          ? const SizedBox(height: 8)
          : const SizedBox.shrink(),
      desktopLayoutNotRequired(context)
          ? const SizedBox.shrink()
          : (Padding(
            padding: padding,
            child: InkWell(
              enableFeedback: false,
              customBorder: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
              onTap: () async {
                // ester egg? gimmick? not sure if it should be kept
                return;
                // ignore: dead_code
                if (sidebarIconSize != 1) return;
                setState(() {
                  sidebarIconSize = 0.8;
                });
                await Future.delayed(const Duration(milliseconds: 200));
                setState(() {
                  sidebarIconSize = 1.2;
                });
                await Future.delayed(const Duration(milliseconds: 200));
                setState(() {
                  sidebarIconSize = 1;
                });
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 12),
                      child: AnimatedScale(
                        scale: sidebarIconSize,
                        duration: const Duration(milliseconds: 400),
                        child: const ImageIcon(
                          AssetImage("assets/logo512.png"),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.appTitle,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          )),
      (desktopLayoutNotRequired(context) ||
              (!allowMultipleChats && !allowSettings))
          ? const SizedBox.shrink()
          : Divider(
            color:
                desktopLayout(context)
                    ? Theme.of(context).colorScheme.onSurface.withAlpha(20)
                    : null,
          ),
      (allowMultipleChats)
          ? (Padding(
            padding: padding,
            child: InkWell(
              enableFeedback: false,
              customBorder: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
              onTap: () {
                selectionHaptic();
                if (!desktopLayout(context)) {
                  Navigator.of(context).pop();
                }
                if (!chatAllowed && model != null) return;
                chatUuid = null;
                messages = [];
                clearChatNavKeys();
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 16, right: 12),
                      child: Icon(Icons.add_rounded),
                    ),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.optionNewChat,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ))
          : const SizedBox.shrink(),
      (allowSettings)
          ? (Padding(
            padding: padding,
            child: InkWell(
              enableFeedback: false,
              customBorder: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
              onTap: () {
                selectionHaptic();
                if (!desktopLayout(context)) {
                  Navigator.of(context).pop();
                }
                setState(() {
                  settingsOpen = true;
                });
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ScreenSettings(),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 12),
                      child:
                          (updateStatus == "ok" &&
                                  updateDetectedOnStart &&
                                  (Version.parse(latestVersion ?? "1.0.0") >
                                      Version.parse(currentVersion ?? "2.0.0")))
                              ? const Badge(child: Icon(Icons.dns_rounded))
                              : const Icon(Icons.dns_rounded),
                    ),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.optionSettings,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ))
          : const SizedBox.shrink(),
      (pwa.PWAInstall().installPromptEnabled &&
              pwa.PWAInstall().launchMode == pwa.LaunchMode.browser)
          ? (Padding(
            padding: padding,
            child: InkWell(
              enableFeedback: false,
              customBorder: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
              onTap: () {
                selectionHaptic();
                if (!desktopLayout(context)) {
                  Navigator.of(context).pop();
                }
                pwa.PWAInstall().onAppInstalled = () {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    pwa.setLaunchModePWA();
                    setMainAppState!(() {});
                  });
                };
                pwa.PWAInstall().promptInstall_();
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 12),
                      child:
                          desktopLayoutNotRequired(context)
                              ? const Icon(Icons.install_desktop_rounded)
                              : const Icon(Icons.install_mobile_rounded),
                    ),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.optionInstallPwa,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ))
          : const SizedBox.shrink(),
      (desktopLayoutNotRequired(context) &&
              (!allowMultipleChats && !allowSettings))
          ? const SizedBox.shrink()
          : Divider(
            color:
                desktopLayout(context)
                    ? Theme.of(context).colorScheme.onSurface.withAlpha(20)
                    : null,
          ),
      (chatList.isNotEmpty)
          ? const SizedBox.shrink()
          : (Padding(
            padding: padding,
            child: InkWell(
              enableFeedback: false,
              customBorder: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(50)),
              ),
              onTap: () {
                selectionHaptic();
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 16),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 16, right: 12),
                      child: Icon(
                        Icons.question_mark_rounded,
                        color: Colors.grey,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.optionNoChatFound,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          )),
      Builder(
        builder: (context) {
          String tip =
              (tipId == 0)
                  ? AppLocalizations.of(context)!.tip0
                  : (tipId == 1)
                  ? AppLocalizations.of(context)!.tipMessageActions
                  : (tipId == 2)
                  ? AppLocalizations.of(context)!.tip2
                  : (tipId == 3)
                  ? AppLocalizations.of(context)!.tip3
                  : AppLocalizations.of(context)!.tip4;
          return (!(prefs?.getBool("tips") ?? true) ||
                  chatList.isNotEmpty ||
                  !allowSettings)
              ? const SizedBox.shrink()
              : (Padding(
                padding: padding,
                child: InkWell(
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                  enableFeedback: false,
                  hoverColor: Colors.transparent,
                  onTap: () {
                    selectionHaptic();
                    var tmpTip = tipId;
                    while (tmpTip == tipId) {
                      tipId = Random().nextInt(5);
                    }
                    setState(() {});
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 16),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 16, right: 12),
                          child: Icon(
                            Icons.tips_and_updates_rounded,
                            color: Colors.grey,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context)!.tipPrefix + tip,
                            softWrap: true,
                            maxLines: 3,
                            overflow: TextOverflow.fade,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                    ),
                  ),
                ),
              ));
        },
      ),
    ])..addAll(
      chatList.map((chat) {
        var child = Padding(
          padding: padding,
          child: InkWell(
            enableFeedback: false,
            customBorder: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(50)),
            ),
            onTap: () {
              selectionHaptic();
              if (!desktopLayoutRequired(context)) {
                Navigator.of(context).pop();
              }
              if (!chatAllowed) return;
              if (chatUuid == chat.uuid) return;
              chatUuid = chat.uuid;
              loadChat(chat.uuid, setState);
            },
            onHover: (value) {
              setState(() {
                if (value) {
                  hoveredChat = chat.uuid;
                } else {
                  hoveredChat = "";
                }
              });
            },
            onLongPress:
                (desktopFeature() ||
                        (kIsWeb && desktopLayoutNotRequired(context)))
                    ? null
                    : () async {
                      selectionHaptic();
                      if (!chatAllowed && chatUuid == chat.uuid) {
                        return;
                      }
                      if (!allowSettings) return;
                      String oldTitle = chat.title;
                      var newTitle = await prompt(
                        context,
                        title:
                            AppLocalizations.of(context)!.dialogEnterNewTitle,
                        value: oldTitle,
                        uuid: chat.uuid,
                      );
                      renameChat(chat.uuid, newTitle);
                      setState(() {});
                    },
            child: Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 16),
              child: Row(
                children: [
                  allowMultipleChats
                      ? Padding(
                        padding: const EdgeInsets.only(left: 16, right: 16),
                        child: Icon(
                          (chatUuid == chat.uuid)
                              ? Icons.location_on_rounded
                              : Icons.restore_rounded,
                        ),
                      )
                      : const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      chat.title,
                      softWrap: false,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 100),
                    child:
                        (((desktopFeature() ||
                                        (kIsWeb &&
                                            desktopLayoutNotRequired(
                                              context,
                                            ))) &&
                                    (hoveredChat == chat.uuid)) ||
                                !allowMultipleChats)
                            ? Padding(
                              padding: const EdgeInsets.only(
                                left: 16,
                                right: 16,
                              ),
                              child: SizedBox(
                                height: 24,
                                width: 24,
                                child: IconButton(
                                  tooltip:
                                      allowMultipleChats
                                          ? allowSettings
                                              ? AppLocalizations.of(
                                                context,
                                              )!.tooltipOptions
                                              : AppLocalizations.of(
                                                context,
                                              )!.deleteChat
                                          : AppLocalizations.of(
                                            context,
                                          )!.tooltipReset,
                                  onPressed: () {
                                    if (!chatAllowed && chatUuid == chat.uuid) {
                                      return;
                                    }
                                    if (!allowMultipleChats) {
                                      removeChat(chat.uuid);
                                      messages = [];
                                      chatUuid = null;
                                      if (!desktopLayoutRequired(context)) {
                                        Navigator.of(context).pop();
                                      }
                                      setState(() {});
                                      return;
                                    }
                                    if (!allowSettings) {
                                      deleteChatDialog(
                                        context,
                                        setState,
                                        additionalCondition: false,
                                        uuid: chat.uuid,
                                        popSidebar: true,
                                      );
                                      return;
                                    }
                                    if (!desktopLayoutRequired(context)) {
                                      Navigator.of(context).pop();
                                    }
                                    showModalBottomSheet(
                                      context: context,
                                      builder: (context) {
                                        return Container(
                                          padding: EdgeInsets.only(
                                            left: 16,
                                            right: 16,
                                            top: 16,
                                            bottom:
                                                MediaQuery.of(
                                                  context,
                                                ).padding.bottom,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: double.infinity,
                                                child: OutlinedButton.icon(
                                                  onPressed: () {
                                                    Navigator.of(context).pop();
                                                    deleteChatDialog(
                                                      context,
                                                      setState,
                                                      uuid: chat.uuid,
                                                      popSidebar: true,
                                                    );
                                                  },
                                                  icon: const Icon(
                                                    Icons
                                                        .delete_forever_rounded,
                                                  ),
                                                  label: Text(
                                                    AppLocalizations.of(
                                                      context,
                                                    )!.deleteChat,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              SizedBox(
                                                width: double.infinity,
                                                child: OutlinedButton.icon(
                                                  onPressed: () async {
                                                    Navigator.of(context).pop();
                                                    String oldTitle =
                                                        chat.title;
                                                    var newTitle = await prompt(
                                                      context,
                                                      title:
                                                          AppLocalizations.of(
                                                            context,
                                                          )!.dialogEnterNewTitle,
                                                      value: oldTitle,
                                                      uuid: chat.uuid,
                                                    );
                                                    renameChat(
                                                      chat.uuid,
                                                      newTitle,
                                                    );
                                                    setState(() {});
                                                  },
                                                  icon: const Icon(
                                                    Icons.edit_rounded,
                                                  ),
                                                  label: Text(
                                                    AppLocalizations.of(
                                                      context,
                                                    )!.renameChat,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                            ],
                                          ),
                                        );
                                      },
                                    );
                                  },
                                  hoverColor: Colors.transparent,
                                  highlightColor: Colors.transparent,
                                  icon: Transform.translate(
                                    offset: const Offset(-8, -8),
                                    // ignore const suggestion, because values could be not const
                                    // ignore: prefer_const_constructors
                                    child: Icon(
                                      allowMultipleChats
                                          ? allowSettings
                                              ? Icons.more_horiz_rounded
                                              : Icons.close_rounded
                                          : Icons.restart_alt_rounded,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            : const SizedBox(width: 16),
                  ),
                ],
              ),
            ),
          ),
        );
        return (desktopFeature() ||
                    (kIsWeb && desktopLayoutNotRequired(context))) ||
                !allowMultipleChats
            ? child
            : Dismissible(
              key: Key(chat.uuid),
              direction:
                  (chatAllowed)
                      ? DismissDirection.startToEnd
                      : DismissDirection.none,
              confirmDismiss: (direction) async {
                if (!chatAllowed && chatUuid == chat.uuid) {
                  return false;
                }
                return await deleteChatDialog(
                  context,
                  setState,
                  takeAction: false,
                  uuid: chat.uuid,
                );
              },
              onDismissed: (direction) {
                selectionHaptic();
                removeChat(chat.uuid);
                if (chatUuid == chat.uuid) {
                  messages = [];
                  chatUuid = null;
                  if (!desktopLayoutRequired(context)) {
                    Navigator.of(context).pop();
                  }
                }
                setState(() {});
              },
              child: child,
            );
      }).toList(),
    );
  }

  @override
  void initState() {
    super.initState();
    mainContext = context;
    setGlobalState = setState;
    onReadAloudChanged = () {
      if (mounted) setState(() {});
    };

    if (kIsWeb) {
      html.querySelector(".loader")?.remove();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (prefs == null) {
        await Future.doWhile(
          () => Future.delayed(const Duration(milliseconds: 1)).then((_) {
            return prefs == null;
          }),
        );
      }

      if (!(allowSettings || useHost)) {
        showDialog(
          // ignore: use_build_context_synchronously
          context: context,
          builder: (context) {
            // ignore: prefer_const_constructors
            return PopScope(
              canPop: false,
              // ignore: prefer_const_constructors
              child: Dialog.fullscreen(
                backgroundColor: Colors.black,
                // ignore: prefer_const_constructors
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  // ignore: prefer_const_constructors
                  child: Text(
                    "*Build Error:*\n\nuseHost: $useHost\nallowSettings: $allowSettings\n\nYou created this build? One of them must be set to true or the app is not functional!\n\nYou received this build by someone else? Please contact them and report the issue.",
                    style: const TextStyle(
                      color: Colors.red,
                      fontFamily: "monospace",
                    ),
                  ),
                ),
              ),
            );
          },
        );
      }

      // prefs!.remove("welcomeFinished");
      if (!(prefs!.getBool("welcomeFinished") ?? false) && allowSettings) {
        // ignore: use_build_context_synchronously
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const ScreenWelcome()),
        );
        return;
      }

      if (!allowMultipleChats && chatList.isNotEmpty) {
        chatUuid = chatList.first.uuid;
        loadChat(chatUuid!, setState);
      }

      setState(() {
        model = useModel ? fixedModel : prefs!.getString("model");
        // older versions stored "ollama" or "openai" instead of an id
        final stored = prefs!.getString("modelProvider");
        modelProvider = serverById(stored)?.id ?? stored ?? legacyOllamaId;
        chatAllowed = !(model == null);
        multimodal = prefs?.getBool("multimodal") ?? false;
      });

      // Разовая миграция: карточки персонажа раньше хранились в отдельных
      // prefs-ключах (chat_card_<uuid>). Переносим их в хранилище чатов,
      // чтобы они экспортировались/импортировались и удалялись вместе с чатом.
      for (final key
          in prefs!
              .getKeys()
              .where((k) => k.startsWith('chat_card_'))
              .toList()) {
        final uuid = key.substring('chat_card_'.length);
        final card = prefs!.getString(key);
        if (card != null && findChat(uuid) != null) {
          setChatCard(uuid, card);
          await chatMessages(uuid);
        }
        prefs!.remove(key);
      }

      if (llmServers.isEmpty) {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // ignore: use_build_context_synchronously
            content: Text(AppLocalizations.of(context)!.noHostSelected),
            showCloseIcon: true,
          ),
        );
      }

      setState(() {});
      refreshThinkingSupport(setState);
      if (prefs!.getBool("checkUpdateOnSettingsOpen") ?? true) {
        updateDetectedOnStart = await checkUpdate(setState);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool swipeAnywhere =
        !(prefs?.getBool("fixCodeblockScroll") ?? false) &&
        !desktopLayout(context);
    Widget selector = InkWell(
      onTap:
          !useModel
              ? () {
                if (!chatAllowed && model != null) return;
                if (llmServers.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.of(context)!.noHostSelected,
                      ),
                      showCloseIcon: true,
                    ),
                  );
                  return;
                }
                setModel(context, setState);
              }
              : null,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      enableFeedback: false,
      hoverColor: Colors.transparent,
      child: SizedBox(
        height: 200,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    (model ?? AppLocalizations.of(context)!.noSelectedModel)
                        .split(":")[0],
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: const TextStyle(
                      fontFamily: "monospace",
                      fontSize: 16,
                    ),
                  ),
                  // with several servers, say which one answers
                  if (model != null &&
                      llmServers.length > 1 &&
                      modelServer != null)
                    Text(
                      modelServer!.displayName,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withAlpha(150),
                      ),
                    ),
                ],
              ),
            ),
            useModel
                ? const SizedBox.shrink()
                : const Icon(Icons.expand_more_rounded),
          ],
        ),
      ),
    );

    return WindowBorder(
      color: Theme.of(context).colorScheme.surface,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children:
                desktopFeature()
                    ? desktopLayoutRequired(context)
                        ? [
                          SizedBox(
                            width: 304,
                            height: 200,
                            child: MoveWindow(),
                          ),
                          SizedBox(
                            height: 200,
                            child: AnimatedOpacity(
                              opacity: menuVisible ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: VerticalDivider(
                                width: 2,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withAlpha(20),
                              ),
                            ),
                          ),
                          AnimatedOpacity(
                            opacity: desktopTitleVisible ? 1.0 : 0.0,
                            duration:
                                desktopTitleVisible
                                    ? const Duration(milliseconds: 300)
                                    : const Duration(milliseconds: 0),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: selector,
                            ),
                          ),
                          Expanded(
                            child: SizedBox(height: 200, child: MoveWindow()),
                          ),
                        ]
                        : [
                          SizedBox(width: 90, height: 200, child: MoveWindow()),
                          Expanded(
                            child: SizedBox(height: 200, child: MoveWindow()),
                          ),
                          selector,
                          Expanded(
                            child: SizedBox(height: 200, child: MoveWindow()),
                          ),
                        ]
                    : desktopLayoutRequired(context)
                    ? [
                      // bottom left tile
                      const SizedBox(width: 304, height: 200),
                      SizedBox(
                        height: 200,
                        child: AnimatedOpacity(
                          opacity: menuVisible ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 300),
                          child: VerticalDivider(
                            width: 2,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withAlpha(20),
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: desktopTitleVisible ? 1.0 : 0.0,
                        duration:
                            desktopTitleVisible
                                ? const Duration(milliseconds: 300)
                                : const Duration(milliseconds: 0),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: selector,
                        ),
                      ),
                      const Expanded(child: SizedBox(height: 200)),
                    ]
                    : [Expanded(child: selector)],
          ),
          actions: desktopControlsActions(context, [
            const SizedBox(width: 4),
            allowMultipleChats
                ? Builder(
                  // Builder даёт context ниже Scaffold,
                  // иначе Scaffold.of() не найдёт его отсюда.
                  builder:
                      (context) => IconButton(
                        enableFeedback: false,
                        tooltip: AppLocalizations.of(context)!.tooltipOptions,
                        onPressed: () {
                          selectionHaptic();
                          Scaffold.of(context).openEndDrawer();
                        },
                        icon: const Icon(Icons.tune_rounded),
                      ),
                )
                : const SizedBox.shrink(),
          ]),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child:
                (!chatAllowed && model != null)
                    ? const LinearProgressIndicator()
                    : desktopLayout(context)
                    ? AnimatedOpacity(
                      opacity: menuVisible ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: Divider(
                        height: 2,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withAlpha(20),
                      ),
                    )
                    : const SizedBox.shrink(),
          ),
          automaticallyImplyLeading: !desktopLayoutRequired(context),
        ),
        body: Builder(
          builder:
              (scaffoldContext) => GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart:
                    swipeAnywhere
                        ? (_) {
                          _drawerSwipeDx = 0;
                          _drawerSwipeFired = false;
                        }
                        : null,
                onHorizontalDragUpdate:
                    swipeAnywhere
                        ? (details) {
                          if (_drawerSwipeFired) return;
                          _drawerSwipeDx += details.primaryDelta ?? 0;
                          if (_drawerSwipeDx > 70) {
                            _drawerSwipeFired = true;
                            Scaffold.of(scaffoldContext).openDrawer();
                          } else if (_drawerSwipeDx < -70) {
                            _drawerSwipeFired = true;
                            Scaffold.of(scaffoldContext).openEndDrawer();
                          }
                        }
                        : null,
                child: Row(
                  children: [
                    desktopLayoutRequired(context)
                        ? SizedBox(
                          width: 304,
                          height: double.infinity,
                          child: VisibilityDetector(
                            key: const Key("menuVisible"),
                            onVisibilityChanged: (VisibilityInfo info) {
                              if (settingsOpen) return;
                              menuVisible = info.visibleFraction > 0;
                              try {
                                setState(() {});
                              } catch (_) {}
                            },
                            child: AnimatedOpacity(
                              opacity: menuVisible ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: ListView(
                                children: sidebar(context, setState),
                              ),
                            ),
                          ),
                        )
                        : const SizedBox.shrink(),
                    desktopLayout(context)
                        ? AnimatedOpacity(
                          opacity: menuVisible ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 300),
                          child: VerticalDivider(
                            width: 2,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withAlpha(20),
                          ),
                        )
                        : const SizedBox.shrink(),
                    Expanded(
                      child: Center(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisSize: MainAxisSize.max,
                          children: [
                            Flexible(
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 1000,
                                ),
                                child: ChatNavOverlay(
                                  child: Chat(
                                    messages: messages,
                                    key: chatKey,
                                    bubbleBuilder: (
                                      child, {
                                      required message,
                                      required nextMessageInGroup,
                                    }) {
                                      final light =
                                          Theme.of(context).brightness ==
                                          Brightness.light;
                                      final primary =
                                          light
                                              ? themeLight().colorScheme.primary
                                              : themeDark().colorScheme.primary
                                                  .withAlpha(40);
                                      final secondary =
                                          light
                                              ? const DefaultChatTheme()
                                                  .secondaryColor
                                              : themeDark().colorScheme.primary
                                                  .withAlpha(20);
                                      final isUser =
                                          message.author.id == user.id;
                                      final rad =
                                          const DefaultChatTheme()
                                              .messageBorderRadius;
                                      final radius = BorderRadius.only(
                                        topLeft: Radius.circular(rad),
                                        topRight: Radius.circular(rad),
                                        bottomLeft: Radius.circular(
                                          isUser || nextMessageInGroup
                                              ? rad
                                              : 0,
                                        ),
                                        bottomRight: Radius.circular(
                                          !isUser || nextMessageInGroup
                                              ? rad
                                              : 0,
                                        ),
                                      );
                                      final bubble = Container(
                                        decoration: BoxDecoration(
                                          borderRadius: radius,
                                          color:
                                              (!isUser ||
                                                      message
                                                          is types.ImageMessage)
                                                  ? secondary
                                                  : primary,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: radius,
                                          child: child,
                                        ),
                                      );
                                      return navWrap(
                                        message,
                                        withSceneBoundary(message, bubble),
                                      );
                                    },
                                    textMessageBuilder: (
                                      p0, {
                                      required messageWidth,
                                      required showName,
                                    }) {
                                      var white = const TextStyle(
                                        color: Colors.white,
                                      );
                                      bool greyed = false;
                                      String text = p0.text;
                                      String thinking = messageThinking(p0);
                                      if (thinking.isEmpty &&
                                          p0.author != user) {
                                        // older chats kept the reasoning inline
                                        final split = splitThinking(text);
                                        thinking = split.thinking;
                                        text = split.answer;
                                      }
                                      if (p0.author != user) {
                                        text = stripState(text);
                                      }
                                      final bool streaming =
                                          p0.id == streamingMessageId;
                                      final bool stillThinking =
                                          streaming && text.trim().isEmpty;
                                      if (text.trim() == "" && !stillThinking) {
                                        text =
                                            AppLocalizations.of(
                                              context,
                                            )!.emptyAiResponse;
                                        greyed = true;
                                      }
                                      final int lastAnswerIdx = messages
                                          .indexWhere((m) => m.author != user);
                                      final bool isLastAnswer =
                                          p0.author != user &&
                                          lastAnswerIdx != -1 &&
                                          messages[lastAnswerIdx].id == p0.id;
                                      final bool showActions =
                                          p0.author != user &&
                                          !greyed &&
                                          !streaming;
                                      final bool reading =
                                          speakingMessageId == p0.id;
                                      final Color actionColor = Theme.of(
                                        context,
                                      ).colorScheme.onSurface.withAlpha(160);
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          left: 20,
                                          right: 23,
                                          top: 17,
                                          bottom: 17,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (thinking.isNotEmpty)
                                              ThinkingBlock(
                                                messageId: p0.id,
                                                thinking: thinking,
                                                thinkingMs: messageThinkingMs(
                                                  p0,
                                                ),
                                                active: stillThinking,
                                              ),
                                            if (!stillThinking)
                                              Theme(
                                                data: Theme.of(
                                                  context,
                                                ).copyWith(
                                                  scrollbarTheme:
                                                      const ScrollbarThemeData(
                                                        thumbColor:
                                                            WidgetStatePropertyAll(
                                                              Colors.grey,
                                                            ),
                                                      ),
                                                ),
                                                child: MarkdownBody(
                                                  data: text,
                                                  selectable: true,
                                                  onTapLink: (
                                                    text,
                                                    href,
                                                    title,
                                                  ) async {
                                                    selectionHaptic();
                                                    try {
                                                      var url = Uri.parse(
                                                        href!,
                                                      );
                                                      if (await canLaunchUrl(
                                                        url,
                                                      )) {
                                                        launchUrl(
                                                          mode:
                                                              LaunchMode
                                                                  .inAppBrowserView,
                                                          url,
                                                        );
                                                      } else {
                                                        throw Exception();
                                                      }
                                                    } catch (_) {
                                                      // ignore: use_build_context_synchronously
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            AppLocalizations.of(
                                                              // ignore: use_build_context_synchronously
                                                              context,
                                                            )!.settingsHostInvalid(
                                                              "url",
                                                            ),
                                                          ),
                                                          showCloseIcon: true,
                                                        ),
                                                      );
                                                    }
                                                  },
                                                  extensionSet: md.ExtensionSet(
                                                    md
                                                        .ExtensionSet
                                                        .gitHubFlavored
                                                        .blockSyntaxes,
                                                    <md.InlineSyntax>[
                                                      md.EmojiSyntax(),
                                                      ...md
                                                          .ExtensionSet
                                                          .gitHubFlavored
                                                          .inlineSyntaxes,
                                                    ],
                                                  ),
                                                  imageBuilder: (
                                                    uri,
                                                    title,
                                                    alt,
                                                  ) {
                                                    Widget errorImage = InkWell(
                                                      onTap: () {
                                                        selectionHaptic();
                                                        ScaffoldMessenger.of(
                                                          context,
                                                        ).showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              AppLocalizations.of(
                                                                context,
                                                              )!.notAValidImage,
                                                            ),
                                                            showCloseIcon: true,
                                                          ),
                                                        );
                                                      },
                                                      child: Container(
                                                        decoration: BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                          color:
                                                              Theme.of(
                                                                        context,
                                                                      ).brightness ==
                                                                      Brightness
                                                                          .light
                                                                  ? Colors.white
                                                                  : Colors
                                                                      .black,
                                                        ),
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 100,
                                                              right: 100,
                                                              top: 32,
                                                            ),
                                                        child: const Image(
                                                          image: AssetImage(
                                                            "assets/logo512error.png",
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                    if (uri.isAbsolute) {
                                                      return Image.network(
                                                        uri.toString(),
                                                        errorBuilder: (
                                                          context,
                                                          error,
                                                          stackTrace,
                                                        ) {
                                                          return errorImage;
                                                        },
                                                      );
                                                    } else {
                                                      return errorImage;
                                                    }
                                                  },
                                                  styleSheet:
                                                      (p0.author == user)
                                                          ? MarkdownStyleSheet(
                                                            p: const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                            blockquoteDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .grey[800],
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            code: const TextStyle(
                                                              color:
                                                                  Colors.black,
                                                              backgroundColor:
                                                                  Colors.white,
                                                            ),
                                                            codeblockDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            h1: white,
                                                            h2: white,
                                                            h3: white,
                                                            h4: white,
                                                            h5: white,
                                                            h6: white,
                                                            listBullet: white,
                                                            horizontalRuleDecoration:
                                                                BoxDecoration(
                                                                  border: Border(
                                                                    top: BorderSide(
                                                                      color:
                                                                          Colors
                                                                              .grey[800]!,
                                                                      width: 1,
                                                                    ),
                                                                  ),
                                                                ),
                                                            tableBorder:
                                                                TableBorder.all(
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                            tableBody: white,
                                                          )
                                                          : (Theme.of(
                                                                context,
                                                              ).brightness ==
                                                              Brightness.light)
                                                          ? MarkdownStyleSheet(
                                                            p: TextStyle(
                                                              color:
                                                                  greyed
                                                                      ? Colors
                                                                          .grey
                                                                      : Colors
                                                                          .black,
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                            blockquoteDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .grey[200],
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            code: const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              backgroundColor:
                                                                  Colors.black,
                                                            ),
                                                            codeblockDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .black,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            horizontalRuleDecoration:
                                                                BoxDecoration(
                                                                  border: Border(
                                                                    top: BorderSide(
                                                                      color:
                                                                          Colors
                                                                              .grey[200]!,
                                                                      width: 1,
                                                                    ),
                                                                  ),
                                                                ),
                                                          )
                                                          : MarkdownStyleSheet(
                                                            p: const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                            blockquoteDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .grey[800]!,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            code: const TextStyle(
                                                              color:
                                                                  Colors.black,
                                                              backgroundColor:
                                                                  Colors.white,
                                                            ),
                                                            codeblockDecoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                            horizontalRuleDecoration:
                                                                BoxDecoration(
                                                                  border: Border(
                                                                    top: BorderSide(
                                                                      color:
                                                                          Colors
                                                                              .grey[200]!,
                                                                      width: 1,
                                                                    ),
                                                                  ),
                                                                ),
                                                          ),
                                                ),
                                              ),
                                            if (showActions)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 6,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      iconSize: 20,
                                                      color:
                                                          reading
                                                              ? Theme.of(
                                                                    context,
                                                                  )
                                                                  .colorScheme
                                                                  .primary
                                                              : actionColor,
                                                      tooltip:
                                                          reading
                                                              ? AppLocalizations.of(
                                                                context,
                                                              )!.readAloudStop
                                                              : AppLocalizations.of(
                                                                context,
                                                              )!.readAloud,
                                                      onPressed: () {
                                                        selectionHaptic();
                                                        toggleReadAloud(
                                                          p0.id,
                                                          text,
                                                        );
                                                      },
                                                      icon: Icon(
                                                        reading
                                                            ? Icons
                                                                .stop_circle_rounded
                                                            : Icons
                                                                .volume_up_rounded,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      iconSize: 20,
                                                      color: actionColor,
                                                      tooltip:
                                                          AppLocalizations.of(
                                                            context,
                                                          )!.copyMessage,
                                                      onPressed: () {
                                                        selectionHaptic();
                                                        Clipboard.setData(
                                                          ClipboardData(
                                                            text: text,
                                                          ),
                                                        );
                                                        ScaffoldMessenger.of(
                                                          context,
                                                        ).showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              AppLocalizations.of(
                                                                context,
                                                              )!.copiedToClipboard,
                                                            ),
                                                            showCloseIcon: true,
                                                          ),
                                                        );
                                                      },
                                                      icon: const Icon(
                                                        Icons.copy_rounded,
                                                      ),
                                                    ),
                                                    if (isLastAnswer &&
                                                        messages.isNotEmpty &&
                                                        messages.first.id ==
                                                            p0.id)
                                                      IconButton(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        iconSize: 20,
                                                        color: actionColor,
                                                        tooltip:
                                                            AppLocalizations.of(
                                                              context,
                                                            )!.rpRegenerate,
                                                        onPressed: () {
                                                          selectionHaptic();
                                                          regenerateLast(
                                                            context,
                                                            setState,
                                                          );
                                                        },
                                                        icon: const Icon(
                                                          Icons.refresh_rounded,
                                                        ),
                                                      ),
                                                    if (messageUsage(p0) !=
                                                        null)
                                                      IconButton(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        iconSize: 20,
                                                        color: actionColor,
                                                        tooltip:
                                                            AppLocalizations.of(
                                                              context,
                                                            )!.statsTitle,
                                                        onPressed: () {
                                                          selectionHaptic();
                                                          showMessageStats(
                                                            context,
                                                            p0,
                                                          );
                                                        },
                                                        icon: const Icon(
                                                          Icons
                                                              .info_outline_rounded,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                    imageMessageBuilder: (
                                      p0, {
                                      required messageWidth,
                                    }) {
                                      return ChatImage(
                                        message: p0,
                                        width:
                                            desktopLayout(context)
                                                ? 360.0
                                                : 160.0,
                                      );
                                    },
                                    disableImageGallery: true,
                                    emptyState: Center(
                                      child: VisibilityDetector(
                                        key: const Key("logoVisible"),
                                        onVisibilityChanged: (
                                          VisibilityInfo info,
                                        ) {
                                          if (settingsOpen) return;
                                          logoVisible =
                                              info.visibleFraction > 0;
                                          try {
                                            setState(() {});
                                          } catch (_) {}
                                        },
                                        child: AnimatedOpacity(
                                          opacity: logoVisible ? 1.0 : 0.0,
                                          duration: const Duration(
                                            milliseconds: 500,
                                          ),
                                          child: const ImageIcon(
                                            AssetImage("assets/logo512.png"),
                                            size: 44,
                                          ),
                                        ),
                                      ),
                                    ),
                                    onSendPressed: (p0) {
                                      send(p0.text, context, setState);
                                    },
                                    customBottomWidget: ChatComposer(
                                      generating: !chatAllowed && model != null,
                                      imagesSupported:
                                          multimodal ||
                                          !(modelServer?.isOllama ?? true),
                                      thinkingSupported: modelCanThink(),
                                      onVoiceMode:
                                          (prefs?.getBool("voiceModeEnabled") ??
                                                      false) &&
                                                  model != null
                                              ? () {
                                                setGlobalState = setState;
                                                settingsOpen = true;
                                                logoVisible = false;
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder:
                                                        (context) =>
                                                            const ScreenVoice(),
                                                  ),
                                                );
                                              }
                                              : null,
                                      onSend: (text) {
                                        stopReadAloud();
                                        final attachments = [
                                          ...pendingAttachments,
                                        ];
                                        send(
                                          text,
                                          context,
                                          setState,
                                          attachments: attachments,
                                        );
                                      },
                                    ),
                                    onMessageTap: (context, p1) {
                                      if (p1 is types.ImageMessage) {
                                        selectionHaptic();
                                        openImageViewer(context, p1);
                                      } else if (p1 is types.FileMessage) {
                                        selectionHaptic();
                                        openFileMessage(context, p1);
                                      }
                                    },
                                    onMessageLongPress: (context, p1) {
                                      selectionHaptic();
                                      showMessageActions(context, p1, setState);
                                    },
                                    l10n: ChatL10nEn(
                                      inputPlaceholder:
                                          AppLocalizations.of(
                                            context,
                                          )!.messageInputPlaceholder,
                                      attachmentButtonAccessibilityLabel:
                                          AppLocalizations.of(
                                            context,
                                          )!.tooltipAttachment,
                                      sendButtonAccessibilityLabel:
                                          AppLocalizations.of(
                                            context,
                                          )!.tooltipSend,
                                    ),
                                    inputOptions: InputOptions(
                                      keyboardType: TextInputType.multiline,
                                      onTextChanged: (p0) {
                                        setState(() {
                                          sendable = p0.trim().isNotEmpty;
                                        });
                                      },
                                      sendButtonVisibilityMode:
                                          desktopFeature()
                                              ? SendButtonVisibilityMode.always
                                              : (sendable)
                                              ? SendButtonVisibilityMode.always
                                              : SendButtonVisibilityMode.hidden,
                                    ),
                                    user: user,
                                    hideBackgroundOnEmojiMessages: false,
                                    theme:
                                        (Theme.of(context).brightness ==
                                                Brightness.light)
                                            ? DefaultChatTheme(
                                              backgroundColor:
                                                  themeLight()
                                                      .colorScheme
                                                      .surface,
                                              primaryColor:
                                                  themeLight()
                                                      .colorScheme
                                                      .primary,
                                              attachmentButtonIcon:
                                                  !multimodal
                                                      ? (prefs?.getBool(
                                                                "voiceModeEnabled",
                                                              ) ??
                                                              false)
                                                          ? Icon(
                                                            Icons
                                                                .headphones_rounded,
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .iconTheme
                                                                    .color,
                                                          )
                                                          : null
                                                      : Icon(
                                                        Icons
                                                            .add_a_photo_rounded,
                                                        color:
                                                            Theme.of(
                                                              context,
                                                            ).iconTheme.color,
                                                      ),
                                              sendButtonIcon: SizedBox(
                                                height: 24,
                                                child: CircleAvatar(
                                                  backgroundColor:
                                                      Theme.of(
                                                        context,
                                                      ).iconTheme.color,
                                                  radius: 12,
                                                  child: Icon(
                                                    Icons.arrow_upward_rounded,
                                                    color:
                                                        (prefs?.getBool(
                                                                  "useDeviceTheme",
                                                                ) ??
                                                                false)
                                                            ? Theme.of(context)
                                                                .colorScheme
                                                                .surface
                                                            : null,
                                                  ),
                                                ),
                                              ),
                                              sendButtonMargin: EdgeInsets.zero,
                                              attachmentButtonMargin:
                                                  EdgeInsets.zero,
                                              inputBackgroundColor: themeLight()
                                                  .colorScheme
                                                  .onSurface
                                                  .withAlpha(10),
                                              inputTextColor:
                                                  themeLight()
                                                      .colorScheme
                                                      .onSurface,
                                              inputBorderRadius:
                                                  BorderRadius.circular(32),
                                              inputPadding:
                                                  const EdgeInsets.all(16),
                                              inputMargin: EdgeInsets.only(
                                                left:
                                                    !desktopFeature(web: true)
                                                        ? 8
                                                        : 6,
                                                right:
                                                    !desktopFeature(web: true)
                                                        ? 8
                                                        : 6,
                                                bottom:
                                                    (MediaQuery.of(context)
                                                                    .viewInsets
                                                                    .bottom ==
                                                                0.0 &&
                                                            !desktopFeature(
                                                              web: true,
                                                            ))
                                                        ? 0
                                                        : 8,
                                              ),
                                              messageMaxWidth:
                                                  (MediaQuery.of(
                                                            context,
                                                          ).size.width >=
                                                          1000)
                                                      ? (MediaQuery.of(
                                                                context,
                                                              ).size.width >=
                                                              1600)
                                                          ? (MediaQuery.of(
                                                                        context,
                                                                      )
                                                                      .size
                                                                      .width >=
                                                                  2200)
                                                              ? 1900
                                                              : 1300
                                                          : 700
                                                      : 440,
                                            )
                                            : DarkChatTheme(
                                              backgroundColor:
                                                  themeDark()
                                                      .colorScheme
                                                      .surface,
                                              primaryColor: themeDark()
                                                  .colorScheme
                                                  .primary
                                                  .withAlpha(40),
                                              secondaryColor: themeDark()
                                                  .colorScheme
                                                  .primary
                                                  .withAlpha(20),
                                              attachmentButtonIcon:
                                                  !multimodal
                                                      ? (prefs?.getBool(
                                                                "voiceModeEnabled",
                                                              ) ??
                                                              false)
                                                          ? Icon(
                                                            Icons
                                                                .headphones_rounded,
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .iconTheme
                                                                    .color,
                                                          )
                                                          : null
                                                      : Icon(
                                                        Icons
                                                            .add_a_photo_rounded,
                                                        color:
                                                            Theme.of(
                                                              context,
                                                            ).iconTheme.color,
                                                      ),
                                              sendButtonIcon: SizedBox(
                                                height: 24,
                                                child: CircleAvatar(
                                                  backgroundColor:
                                                      Theme.of(
                                                        context,
                                                      ).iconTheme.color,
                                                  radius: 12,
                                                  child: Icon(
                                                    Icons.arrow_upward_rounded,
                                                    color:
                                                        (prefs?.getBool(
                                                                  "useDeviceTheme",
                                                                ) ??
                                                                false)
                                                            ? Theme.of(context)
                                                                .colorScheme
                                                                .surface
                                                            : null,
                                                  ),
                                                ),
                                              ),
                                              sendButtonMargin: EdgeInsets.zero,
                                              attachmentButtonMargin:
                                                  EdgeInsets.zero,
                                              inputBackgroundColor: themeDark()
                                                  .colorScheme
                                                  .onSurface
                                                  .withAlpha(40),
                                              inputTextColor:
                                                  themeDark()
                                                      .colorScheme
                                                      .onSurface,
                                              inputBorderRadius:
                                                  BorderRadius.circular(32),
                                              inputPadding:
                                                  const EdgeInsets.all(16),
                                              inputMargin: EdgeInsets.only(
                                                left:
                                                    !desktopFeature(web: true)
                                                        ? 8
                                                        : 6,
                                                right:
                                                    !desktopFeature(web: true)
                                                        ? 8
                                                        : 6,
                                                bottom:
                                                    (MediaQuery.of(context)
                                                                    .viewInsets
                                                                    .bottom ==
                                                                0.0 &&
                                                            !desktopFeature(
                                                              web: true,
                                                            ))
                                                        ? 0
                                                        : 8,
                                              ),
                                              messageMaxWidth:
                                                  (MediaQuery.of(
                                                            context,
                                                          ).size.width >=
                                                          1000)
                                                      ? (MediaQuery.of(
                                                                context,
                                                              ).size.width >=
                                                              1600)
                                                          ? (MediaQuery.of(
                                                                        context,
                                                                      )
                                                                      .size
                                                                      .width >=
                                                                  2200)
                                                              ? 1900
                                                              : 1300
                                                          : 700
                                                      : 440,
                                            ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ),
        drawerEdgeDragWidth: desktopLayout(context) ? null : 36,
        drawer: Builder(
          builder: (context) {
            if (desktopLayoutRequired(context) && !settingsOpen) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              });
            }
            return NavigationDrawer(
              onDestinationSelected: (value) {
                if (value == 1) {
                } else if (value == 2) {}
              },
              selectedIndex: 1,
              children: sidebar(context, setState),
            );
          },
        ),
        endDrawer: ChatCardDrawer(
          key: ValueKey(chatUuid),
          refresh: (fn) {
            if (mounted) setState(fn);
          },
        ),
      ),
    );
  }
}

/// Панель настроек чата (endDrawer): RP-карточки (общие правила, описания
/// персонажей — любое количество), состояние сцены, переименование и
/// удаление чата. Вынесена в отдельный StatefulWidget, чтобы список
/// карточек перечитывался при открытии панели и не зависел от rebuild
/// во время стриминга ответа.
class ChatCardDrawer extends StatefulWidget {
  const ChatCardDrawer({super.key, required this.refresh});

  /// setState родительского экрана — для обновления после переименования.
  final void Function(void Function()) refresh;

  @override
  State<ChatCardDrawer> createState() => _ChatCardDrawerState();
}

class _ChatCardDrawerState extends State<ChatCardDrawer> {
  late List<RpCard> _cards;

  @override
  void initState() {
    super.initState();
    // Карточки хранятся в самом чате (chat_store), а не в отдельном
    // prefs-ключе: так они попадают в экспорт/импорт и удаляются вместе
    // с чатом.
    _cards = chatCards(chatUuid);
  }

  void _snack(String text) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), showCloseIcon: true));
  }

  void _persistCards() {
    final uuid = chatUuid;
    if (uuid == null) return;
    final chat = findChat(uuid);
    if (chat != null && chat.rpMode == null) {
      setChatRpMode(uuid, chatRpMode(uuid));
    }
    saveChatCards(uuid, _cards);
    widget.refresh(() {});
  }

  /// Редактор карточки в отдельном окне (шторке), как редактор глобального
  /// промта в Behavior: TextField здесь — единственный скролл, поэтому
  /// курсор и выделение работают без конфликтов. Без [card] создаёт новую.
  Future<void> _openCardEditor({RpCard? card}) async {
    final l10n = AppLocalizations.of(context)!;
    final titleController = TextEditingController(text: card?.title ?? "");
    final textController = TextEditingController(text: card?.text ?? "");
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card == null ? l10n.chatCardNewTitle : l10n.chatCardEditTitle,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Divider(),
              TextField(
                controller: titleController,
                autofocus: card == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.chatCardTitle,
                  hintText: l10n.chatCardTitleHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.5,
                ),
                child: TextField(
                  controller: textController,
                  autofocus: card != null,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: null,
                  minLines: 6,
                  decoration: InputDecoration(
                    labelText: l10n.chatCardTextLabel,
                    hintText: l10n.chatCardTextHint,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      child: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    final title = titleController.text.trim();
    final text = textController.text.trim();
    titleController.dispose();
    textController.dispose();
    if (saved != true || !mounted) return;
    // пустую карточку не создаём и не сохраняем
    if (title.isEmpty && text.isEmpty) return;
    selectionHaptic();
    setState(() {
      if (card == null) {
        _cards.add(RpCard(title: title, text: text));
      } else {
        card.title = title;
        card.text = text;
      }
    });
    _persistCards();
    _snack(l10n.chatCardSaved);
  }

  Future<void> _deleteCard(RpCard card) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(l10n.chatCardDeleteTitle),
            content: Text(l10n.chatCardDeleteDescription),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.deleteDialogCancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.deleteDialogDelete),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    selectionHaptic();
    setState(() => _cards.removeWhere((c) => c.id == card.id));
    _persistCards();
    _snack(l10n.chatCardDeleted);
  }

  /// Редактор правила состояния сцены: промпт-инструкция (шаблон с {params})
  /// и отслеживаемые параметры. Поля предзаполнены ДЕЙСТВУЮЩИМИ значениями
  /// (кастомными или встроенными) — захардкоженную инструкцию теперь видно
  /// и можно изменить. Пустое поле или значение по умолчанию = встроенное
  /// (rp_state.dart); в чат при этом пишется null.
  Future<void> _openStateParamsEditor() async {
    final l10n = AppLocalizations.of(context)!;
    final uuid = chatUuid;
    if (uuid == null) return;
    final chat = findChat(uuid);
    final promptController = TextEditingController(
      text: chat?.statePrompt ?? defaultStatePrompt,
    );
    final paramsController = TextEditingController(
      text: chat?.stateParams ?? defaultStateParams,
    );
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.rpStateParamsTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.settingsParamsReset,
                    onPressed: () {
                      selectionHaptic();
                      promptController.text = defaultStatePrompt;
                      paramsController.text = defaultStateParams;
                    },
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                ],
              ),
              const Divider(),
              Text(
                l10n.rpStatePromptHint('{params}'),
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(
                    sheetContext,
                  ).colorScheme.onSurface.withAlpha(170),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.65,
                ),
                child: TextField(
                  controller: promptController,
                  autofocus: true,
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  minLines: 3,
                  decoration: InputDecoration(
                    labelText: l10n.rpStatePromptLabel,
                    hintText: defaultStatePrompt,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.35,
                ),
                child: TextField(
                  controller: paramsController,
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.rpStateParamsLabel,
                    hintText: defaultStateParams,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      child: Text(l10n.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    // Текст читаем ДО dispose контроллеров.
    final promptText = promptController.text.trim();
    final paramsText = paramsController.text.trim();
    promptController.dispose();
    paramsController.dispose();
    if (saved != true) return;
    // Панель могли закрыть, пока шторка открыта: пишем в тот же чат по uuid,
    // а не по mounted панели — данные принадлежат чату, не шторке.
    if (chatUuid != uuid || findChat(uuid) == null) return;
    selectionHaptic();
    setChatStatePrompt(
      uuid,
      (promptText.isEmpty || promptText == defaultStatePrompt)
          ? null
          : promptText,
    );
    setChatStateParams(
      uuid,
      (paramsText.isEmpty || paramsText == defaultStateParams)
          ? null
          : paramsText,
    );
    widget.refresh(() {});
    if (mounted) setState(() {});
    final ctx = mainContext ?? context;
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text(l10n.rpStateParamsSaved), showCloseIcon: true),
    );
  }

  /// Правка JSON-снимка сцены в отдельном окне.
  Future<void> _editState() async {
    final l10n = AppLocalizations.of(context)!;
    final uuid = chatUuid;
    if (uuid == null) return;
    final controller = TextEditingController(
      text: currentState() == null ? "{\n  \n}" : prettyState(),
    );
    String? error;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder:
          (sheetContext) => StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              void save() {
                if (parseState(controller.text) == null) {
                  setSheetState(() => error = l10n.rpStateInvalid);
                  return;
                }
                Navigator.of(sheetContext).pop(true);
              }

              return Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.rpStateEditTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Divider(),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                            MediaQuery.of(sheetContext).size.height * 0.5,
                      ),
                      child: TextField(
                        controller: controller,
                        autofocus: true,
                        keyboardType: TextInputType.multiline,
                        maxLines: null,
                        minLines: 6,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          hintText: '{"location": "...", "time": "..."}',
                          errorText: error,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (error != null) setSheetState(() => error = null);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed:
                                () => Navigator.of(sheetContext).pop(false),
                            child: Text(l10n.cancel),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: save,
                            child: Text(l10n.save),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
    );
    final text = controller.text;
    controller.dispose();
    if (saved != true || chatUuid != uuid) return;
    final parsed = parseState(text);
    if (parsed == null) return;
    selectionHaptic();
    final applied = applyStateEdit(parsed);
    saveChat(uuid, widget.refresh);
    if (mounted) setState(() {});
    widget.refresh(() {});
    final ctx = mainContext ?? context;
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(applied ? l10n.rpStateSaved : l10n.rpStateRefreshFailed),
        showCloseIcon: true,
      ),
    );
  }

  /// Карточка-превью в списке: тап или иконка карандаша открывают редактор,
  /// корзина удаляет карточку (с подтверждением).
  Widget _cardTile(RpCard card) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final title = card.title.trim();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openCardEditor(card: card),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outline.withAlpha(80)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.description_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title.isEmpty ? l10n.chatCardUntitled : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  tooltip: l10n.chatCardEdit,
                  onPressed: () => _openCardEditor(card: card),
                  icon: const Icon(Icons.edit_rounded),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  tooltip: l10n.chatCardDelete,
                  onPressed: () => _deleteCard(card),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 26, right: 8),
              child: Text(
                card.isEmpty ? l10n.chatCardTextHint : card.text.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurface.withAlpha(card.isEmpty ? 110 : 200),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSceneEditor(String id) async {
    final l10n = AppLocalizations.of(context)!;
    final m = messages.firstWhere((m) => m.id == id);
    final controller = TextEditingController(text: sceneSummaryOf(m) ?? "");
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder:
          (sheetContext) => Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.rpSceneEdit,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  minLines: 8,
                  maxLines: 16,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: () {
                        setSceneSummary(id, controller.text);
                        saveChat(chatUuid!, widget.refresh);
                        Navigator.pop(sheetContext);
                      },
                      child: Text(l10n.rpSceneSave),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: l10n.rpSceneRegenerate,
                      onPressed:
                          !chatAllowed
                              ? null
                              : () {
                                Navigator.pop(sheetContext);
                                summarizeScene(
                                  mainContext ?? context,
                                  widget.refresh,
                                  id,
                                );
                              },
                      icon: const Icon(Icons.autorenew_rounded),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: l10n.rpSceneDelete,
                      onPressed: () {
                        setSceneSummary(
                          id,
                          null,
                        ); // сцена снова уходит в контекст сырой
                        saveChat(chatUuid!, widget.refresh);
                        Navigator.pop(sheetContext);
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
    );
    controller.dispose();
  }

  Future<void> _openBackstoryEditor() async {
    final l10n = AppLocalizations.of(context)!;
    final uuid = chatUuid;
    if (uuid == null) return;
    final controller = TextEditingController(
      text: findChat(uuid)?.backstory ?? "",
    );
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder:
          (sheetContext) => Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.rpPrologue,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.rpPrologueHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withAlpha(150),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  minLines: 8,
                  maxLines: 16,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: () {
                        setChatBackstory(uuid, controller.text);
                        rpScenesNotifier.value++;
                        Navigator.pop(sheetContext);
                        setState(() {});
                        widget.refresh(() {});
                      },
                      child: Text(l10n.rpSceneSave),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: l10n.rpSceneDelete,
                      onPressed: () {
                        setChatBackstory(uuid, null);
                        rpScenesNotifier.value++;
                        Navigator.pop(sheetContext);
                        setState(() {});
                        widget.refresh(() {});
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
    );
    controller.dispose();
  }

  Future<void> _renameFromDrawer() async {
    final l10n = AppLocalizations.of(context)!;
    final uuid = chatUuid;
    if (uuid == null) return;
    selectionHaptic();
    final sheetContext = mainContext ?? context;
    Navigator.of(context).pop();
    final title = await prompt(
      sheetContext,
      title: l10n.dialogEnterNewTitle,
      value: findChat(uuid)?.title ?? "",
      uuid: uuid,
    );
    if (findChat(uuid) == null || title.trim().isEmpty) return;
    renameChat(uuid, title.trim());
    widget.refresh(() {});
  }

  void _deleteFromDrawer() {
    final uuid = chatUuid;
    final sheetContext = mainContext ?? context;
    Navigator.of(context).pop();
    if (!chatAllowed) return;
    deleteChatDialog(
      sheetContext,
      widget.refresh,
      additionalCondition: messages.isNotEmpty,
      uuid: uuid,
    );
  }

  void _resetSceneState() {
    final uuid = chatUuid;
    if (uuid == null) return;
    selectionHaptic();
    resetState();
    saveChat(uuid, widget.refresh);
    setState(() {});
    _snack(AppLocalizations.of(context)!.rpStateResetDone);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasChat = chatUuid != null;
    final bool rpActive = chatRpMode(chatUuid);
    return NavigationDrawer(
      children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Tooltip(
                        message: l10n.renameChat,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onLongPress: !hasChat ? null : _renameFromDrawer,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Text(
                              findChat(chatUuid)?.title ?? l10n.newChatTitle,
                              maxLines: 1,
                              softWrap: false,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.deleteChat,
                      onPressed: !hasChat ? null : _deleteFromDrawer,
                      icon: const Icon(Icons.delete_forever_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.chatCards,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.chatCardAdd,
                      onPressed: !hasChat ? null : () => _openCardEditor(),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.chatCardsHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withAlpha(150),
                  ),
                ),
                const SizedBox(height: 8),
                if (_cards.isEmpty)
                  Text(
                    hasChat ? l10n.chatCardsEmpty : l10n.chatCardsNeedChat,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withAlpha(120),
                    ),
                  )
                else
                  for (final card in _cards) ...[
                    _cardTile(card),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.rpModeToggle),
                  subtitle: Text(l10n.rpModeToggleHint),
                  value: rpActive,
                  onChanged:
                      !hasChat
                          ? null
                          : (v) {
                            setChatRpMode(chatUuid!, v);
                            updateRpStateNotifier();
                            widget.refresh(() {});
                            setState(() {});
                          },
                ),
                if (rpActive && rpStateEnabled) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.rpStateTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<Map<String, dynamic>?>(
                    valueListenable: rpStateNotifier,
                    builder: (context, state, child) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outline.withAlpha(80),
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child:
                                currentState() == null
                                    ? Text(
                                      l10n.rpStateEmpty,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurface.withAlpha(120),
                                      ),
                                    )
                                    : SelectableText(
                                      prettyState(),
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12,
                                      ),
                                    ),
                          ),
                          const SizedBox(height: 8),
                          // Кнопки состояния сцены — только иконки;
                          // подписи продублированы в тултипах.
                          Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: l10n.rpStateParams,
                                onPressed:
                                    !hasChat ? null : _openStateParamsEditor,
                                icon: const Icon(Icons.tune_rounded),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: l10n.rpStateEdit,
                                onPressed: !hasStateCarrier ? null : _editState,
                                icon: const Icon(Icons.edit_rounded),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: l10n.rpStateRefresh,
                                onPressed:
                                    (!hasStateCarrier || !chatAllowed)
                                        ? null
                                        : () => refreshSceneState(
                                          mainContext ?? context,
                                          widget.refresh,
                                        ),
                                icon: const Icon(Icons.autorenew_rounded),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: l10n.rpStateReset,
                                onPressed:
                                    state == null ? null : _resetSceneState,
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
                // Scenes: summarize finished parts of the RP without
                // touching the chat. Shown whenever a card is active -
                // independent of rpStateEnabled (useful with state off too).
                if (rpActive) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.rpScenesTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: rpScenesNotifier,
                        builder:
                            (context, _, __) => IconButton(
                              tooltip: l10n.rpSceneEnd,
                              onPressed:
                                  (!hasChat || !chatAllowed || !canEndScene)
                                      ? null
                                      : () async {
                                        final id = await endScene(
                                          mainContext ?? context,
                                          widget.refresh,
                                        );
                                        // сразу открываем саммари на проверку/правку
                                        if (id != null && mounted) {
                                          _openSceneEditor(id);
                                        }
                                      },
                              icon: const Icon(Icons.flag_rounded),
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.rpScenesHint,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withAlpha(150),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<int>(
                    valueListenable: rpScenesNotifier,
                    builder: (context, _, __) {
                      final scenes = finishedScenes();
                      final backstory = findChat(chatUuid)?.backstory;
                      final hasBackstory =
                          backstory != null && backstory.trim().isNotEmpty;
                      final muted = Theme.of(
                        context,
                      ).colorScheme.onSurface.withAlpha(120);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = scenes.length - 1; i >= 0; i--)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.movie_outlined),
                              title: Text("${l10n.rpScene} ${i + 1}"),
                              subtitle: Text(
                                scenes[i].text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _openSceneEditor(scenes[i].id),
                            ),
                          // Prologue: always present in RP mode, styled like a scene, editable.
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.movie_outlined),
                            title: Text(l10n.rpPrologue),
                            subtitle: Text(
                              hasBackstory ? backstory! : l10n.rpPrologueEmpty,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  hasBackstory
                                      ? null
                                      : TextStyle(
                                        fontStyle: FontStyle.italic,
                                        color: muted,
                                      ),
                            ),
                            onTap: () => _openBackstoryEditor(),
                          ),
                          ValueListenableBuilder<int?>(
                            valueListenable: rpSceneRetryWait,
                            builder: (context, wait, _) {
                              if (wait != null) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l10n.rpSceneRateLimit(wait),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }
                              return ValueListenableBuilder<SceneProgress?>(
                                valueListenable: rpSceneProgress,
                                builder:
                                    (context, progress, _) =>
                                        progress == null
                                            ? const SizedBox.shrink()
                                            : Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              child: Row(
                                                children: [
                                                  const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    progress.merge
                                                        ? l10n.rpSceneMergeProgress(
                                                          "${progress.done}/${progress.total}",
                                                        )
                                                        : l10n.rpSceneProgress(
                                                          "${progress.done}/${progress.total}",
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
