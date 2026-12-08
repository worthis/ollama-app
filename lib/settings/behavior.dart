import 'package:flutter/material.dart';

import '../main.dart';
import '../worker/haptic.dart';
import '../worker/desktop.dart';
import '../screen_settings.dart';

import 'package:ollama_app/l10n/gen/app_localizations.dart';

import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:dynamic_color/dynamic_color.dart';

class ScreenSettingsBehavior extends StatefulWidget {
  const ScreenSettingsBehavior({super.key});

  @override
  State<ScreenSettingsBehavior> createState() => _ScreenSettingsBehaviorState();
}

class _ScreenSettingsBehaviorState extends State<ScreenSettingsBehavior> {
  final systemInputController = TextEditingController(
      text: prefs?.getString("system") ?? "You are a helpful assistant");
  final FocusNode _systemFocusNode = FocusNode();

  final TextEditingController _globalCardController = TextEditingController(
    text: prefs?.getString("globalCharacterCard") ?? "");
  final FocusNode _globalCardFocusNode = FocusNode();

  bool _useCustomParams = prefs?.getBool("useCustomParams") ?? true;
  double _temperature = (prefs?.getDouble("temperature") ?? 1.0);
  double _topP = (prefs?.getDouble("topP") ?? 0.95);
  int _topK = (prefs?.getInt("topK") ?? 40);
  double _minP = (prefs?.getDouble("minP") ?? 0.05);
  double _repeatPenalty = (prefs?.getDouble("repeatPenalty") ?? 1.05);
  int _numCtx = (prefs?.getInt("numCtx") ?? 32768);

  @override
  void dispose() {
    _systemFocusNode.dispose();
    systemInputController.dispose();
    _globalCardFocusNode.dispose();
    _globalCardController.dispose();
    super.dispose();
  }

  void _saveDouble(String key, double value) {
    prefs?.setDouble(key, value);
  }

  void _saveInt(String key, int value) {
    prefs?.setInt(key, value);
  }

  void _resetToRecommended() {
    selectionHaptic();
    setState(() {
      _temperature = 1.0;
      _topP = 0.95;
      _topK = 40;
      _minP = 0.05;
      _repeatPenalty = 1.05;
      _numCtx = 32768;
    });
    _saveDouble("temperature", 1.0);
    _saveDouble("topP", 0.95);
    _saveInt("topK", 40);
    _saveDouble("minP", 0.05);
    _saveDouble("repeatPenalty", 1.05);
    _saveInt("numCtx", 32768);
  }

  Widget _paramSlider({
    required String label,
    required String description,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String Function(double) displayValue,
    required ValueChanged<double> onChanged,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            Text(
              displayValue(value),
              style: TextStyle(
                fontFamily: "monospace",
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: displayValue(value),
          onChanged: _useCustomParams ? onChanged : null,
          onChangeEnd: (v) {
            selectionHaptic();
            onChanged(v);
          },
        ),
        InkWell(
          onLongPress: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(description),
                showCloseIcon: true,
                duration: const Duration(seconds: 6),
              ),
            );
          },
          child: Text(
            description.length > 80 ? "${description.substring(0, 77)}..." : description,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface.withAlpha(150),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return WindowBorder(
      color: Theme.of(context).colorScheme.surface,
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [
            Text(AppLocalizations.of(context)!.settingsTitleBehavior),
            Expanded(child: SizedBox(height: 200, child: MoveWindow()))
          ]),
          actions: desktopControlsActions(context)),
        body: SafeArea(
          top: false,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 1000),
              padding: const EdgeInsets.only(left: 16, right: 16),
              child: Column(children: [
                Expanded(
                  child: ListView(children: [
                    const SizedBox(height: 8),
                    TextField(
                      controller: systemInputController,
                      focusNode: _systemFocusNode, // 3. Привязываем FocusNode
                      keyboardType: TextInputType.multiline,
                      maxLines: 15,
                      minLines: 8,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)!
                            .settingsSystemMessage,
                        alignLabelWithHint: true,
                        hintText: "You are a helpful assistant",
                        suffixIcon: IconButton(
                          enableFeedback: false,
                          tooltip:
                              AppLocalizations.of(context)!.tooltipSave,
                          onPressed: () {
                            selectionHaptic();
                            prefs?.setString(
                                "system",
                                (systemInputController.text.isNotEmpty)
                                    ? systemInputController.text
                                    : "You are a helpful assistant");
                          },
                          icon: const Icon(Icons.save_rounded),
                        ),
                        border: const OutlineInputBorder())),
                    const SizedBox(height: 16),
                    /// Global RP card
                    TextField(
                      controller: _globalCardController,
                      focusNode: _globalCardFocusNode,
                      keyboardType: TextInputType.multiline,
                      maxLines: 15,
                      minLines: 8,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)!
                          .settingsGlobalCard,
                        alignLabelWithHint: true,
                        hintText: "Name: Max\nAge: 30 yrs\nWorld: ...",
                        helperText: AppLocalizations.of(context)!.settingsGlobalCardHint,
                        helperMaxLines: 3,
                        suffixIcon: IconButton(
                          enableFeedback: false,
                          tooltip: AppLocalizations.of(context)!.tooltipSave,
                          onPressed: () {
                            selectionHaptic();
                            prefs?.setString("globalCharacterCard", _globalCardController.text);
                          },
                          icon: const Icon(Icons.save_rounded),
                        ),
                        border: const OutlineInputBorder())),
                    const SizedBox(height: 16),
                    toggle(
                      context,
                      AppLocalizations.of(context)!.settingsUseSystem,
                      (prefs!.getBool("useSystem") ?? true),
                      (value) {
                        selectionHaptic();
                        prefs!.setBool("useSystem", value);
                        setState(() {});
                      },
                      icon: const Icon(Icons.info_rounded,
                          color: Colors.grey),
                      iconAfterwards: true,
                      onLongTap: () {
                        selectionHaptic();
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(AppLocalizations.of(context)!
                                .settingsUseSystemDescription),
                            showCloseIcon: true));
                      }),
                    toggle(
                      context,
                      AppLocalizations.of(context)!.settingsDisableMarkdown,
                      (prefs!.getBool("noMarkdown") ?? false), (value) {
                        selectionHaptic();
                        prefs!.setBool("noMarkdown", value);
                        setState(() {});
                      })
                  ]),
                ),
                const SizedBox(height: 24),
                    // Заголовок секции параметров
                    Row(
                      children: [
                        Icon(Icons.tune_rounded, 
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.settingsGenerationParams,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.settingsGenerationParamsDescription,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface.withAlpha(180),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Тумблер включения пользовательских параметров
                    SwitchListTile(
                      title: Text(l10n.settingsUseCustomParams),
                      subtitle: Text(
                        l10n.settingsUseCustomParamsDescription,
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: _useCustomParams,
                      onChanged: (value) {
                        selectionHaptic();
                        setState(() => _useCustomParams = value);
                        prefs?.setBool("useCustomParams", value);
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 8),
                    // Кнопка сброса
                    if (_useCustomParams)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _resetToRecommended,
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: Text(l10n.settingsParamsReset),
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Слайдеры параметров
                    if (_useCustomParams) ...[
                      _paramSlider(
                        label: l10n.settingsTemperature,
                        description: l10n.settingsTemperatureDescription,
                        value: _temperature,
                        min: 0.0,
                        max: 2.0,
                        divisions: 40,
                        displayValue: (v) => v.toStringAsFixed(2),
                        onChanged: (v) {
                          setState(() => _temperature = v);
                          _saveDouble("temperature", v);
                        },
                      ),
                      _paramSlider(
                        label: l10n.settingsTopP,
                        description: l10n.settingsTopPDescription,
                        value: _topP,
                        min: 0.0,
                        max: 1.0,
                        divisions: 100,
                        displayValue: (v) => v.toStringAsFixed(2),
                        onChanged: (v) {
                          setState(() => _topP = v);
                          _saveDouble("topP", v);
                        },
                      ),
                      _paramSlider(
                        label: l10n.settingsTopK,
                        description: l10n.settingsTopKDescription,
                        value: _topK.toDouble(),
                        min: 1,
                        max: 100,
                        divisions: 99,
                        displayValue: (v) => v.round().toString(),
                        onChanged: (v) {
                          setState(() => _topK = v.round());
                          _saveInt("topK", v.round());
                        },
                      ),
                      _paramSlider(
                        label: l10n.settingsMinP,
                        description: l10n.settingsMinPDescription,
                        value: _minP,
                        min: 0.0,
                        max: 0.5,
                        divisions: 50,
                        displayValue: (v) => v.toStringAsFixed(2),
                        onChanged: (v) {
                          setState(() => _minP = v);
                          _saveDouble("minP", v);
                        },
                      ),
                      _paramSlider(
                        label: l10n.settingsRepeatPenalty,
                        description: l10n.settingsRepeatPenaltyDescription,
                        value: _repeatPenalty,
                        min: 1.0,
                        max: 2.0,
                        divisions: 100,
                        displayValue: (v) => v.toStringAsFixed(2),
                        onChanged: (v) {
                          setState(() => _repeatPenalty = v);
                          _saveDouble("repeatPenalty", v);
                        },
                      ),
                      // num_ctx — отдельное поле, т.к. диапазон большой
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.settingsNumCtx,
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ),
                              Text(
                                _numCtx.toString(),
                                style: TextStyle(
                                  fontFamily: "monospace",
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _numCtx.toDouble(),
                            min: 2048,
                            max: 131072,
                            divisions: 63,
                            label: _numCtx.toString(),
                            onChanged: _useCustomParams
                                ? (v) {
                                    setState(() => _numCtx = v.round());
                                    _saveInt("numCtx", v.round());
                                  }
                                : null,
                            onChangeEnd: (v) => selectionHaptic(),
                          ),
                          InkWell(
                            onLongPress: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.settingsNumCtxDescription),
                                  showCloseIcon: true,
                                  duration: const Duration(seconds: 6),
                                ),
                              );
                            },
                            child: Text(
                              l10n.settingsNumCtxDescription.length > 80
                                  ? "${l10n.settingsNumCtxDescription.substring(0, 77)}..."
                                  : l10n.settingsNumCtxDescription,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.onSurface.withAlpha(150),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 8),
                button(
                    AppLocalizations.of(context)!
                        .settingsBehaviorNotUpdatedForOlderChats,
                    Icons.info_rounded,
                    null,
                    color: Colors.grey
                        .harmonizeWith(Theme.of(context).colorScheme.primary))
              ]),
            ),
          ),
        ),
      ),
    );
  }
}