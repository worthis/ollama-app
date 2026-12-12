import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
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
  // Параметры генерации. Значения из prefs приводятся к диапазонам
  // слайдеров: значение из старой версии или после ручной правки prefs
  // не должно ронять экран (Slider требует min <= value <= max).
  bool _useCustomParams = prefs?.getBool("useCustomParams") ?? false;
  double _temperature =
      (prefs?.getDouble("temperature") ?? 1.0).clamp(0.0, 2.0).toDouble();
  double _topP = (prefs?.getDouble("topP") ?? 0.95).clamp(0.0, 1.0).toDouble();
  int _topK = (prefs?.getInt("topK") ?? 40).clamp(1, 100).toInt();
  double _minP = (prefs?.getDouble("minP") ?? 0.05).clamp(0.0, 0.5).toDouble();
  double _repeatPenalty =
      (prefs?.getDouble("repeatPenalty") ?? 1.05).clamp(1.0, 2.0).toDouble();
  // слайдер numCtx идёт шагом 2048 (63 деления от 2048 до 131072)
  int _numCtx =
      (((prefs?.getInt("numCtx") ?? 32768) / 2048).round() * 2048)
          .clamp(2048, 131072)
          .toInt();

  void _saveDouble(String key, double value) => prefs?.setDouble(key, value);

  void _saveInt(String key, int value) => prefs?.setInt(key, value);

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

  /// Карточка-превью вместо большого TextField внутри списка:
  /// многострочное поле внутри скролла и ломало курсор.
  Widget _promptCard({
    required String title,
    required String? value,
    required String hint,
    required ValueChanged<String> onSave,
  }) {
    final empty = value == null || value.trim().isEmpty;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap:
          () => _openPromptEditor(
            title: title,
            initial: value ?? "",
            hint: hint,
            onSave: onSave,
          ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withAlpha(80),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(
                  Icons.edit_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurface.withAlpha(120),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              empty ? hint : value!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color:
                    empty
                        ? Theme.of(context).colorScheme.onSurface.withAlpha(110)
                        : Theme.of(
                          context,
                        ).colorScheme.onSurface.withAlpha(200),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Редактор в шторке: TextField здесь — единственный скролл,
  /// поэтому курсор и выделение работают без конфликтов.
  Future<void> _openPromptEditor({
    required String title,
    required String initial,
    required String hint,
    required ValueChanged<String> onSave,
  }) async {
    final controller = TextEditingController(text: initial);
    final l10n = AppLocalizations.of(context)!;
    final result = await showModalBottomSheet<String>(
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
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.6,
                ),
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  minLines: 6,
                  decoration: InputDecoration(
                    labelText: title,
                    hintText: hint,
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
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          () => Navigator.of(sheetContext).pop(controller.text),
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
    controller.dispose();
    if (result != null) {
      selectionHaptic();
      onSave(result);
      if (mounted) setState(() {});
    }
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
          onChanged: onChanged,
          onChangeEnd: (v) => selectionHaptic(),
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
            description.length > 80
                ? "${description.substring(0, 77)}..."
                : description,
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
    final l10n = AppLocalizations.of(context)!;
    return WindowBorder(
      color: Theme.of(context).colorScheme.surface,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Text(l10n.settingsTitleBehavior),
              Expanded(child: SizedBox(height: 200, child: MoveWindow())),
            ],
          ),
          actions: desktopControlsActions(context),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 1000),
              padding: const EdgeInsets.only(left: 16, right: 16),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      dragStartBehavior: DragStartBehavior.down,
                      children: [
                        const SizedBox(height: 8),
                        _promptCard(
                          title: l10n.settingsSystemMessage,
                          value: prefs?.getString("system"),
                          hint: "You are a helpful assistant",
                          onSave:
                              (v) => prefs?.setString(
                                "system",
                                v.trim().isNotEmpty
                                    ? v
                                    : "You are a helpful assistant",
                              ),
                        ),
                        const SizedBox(height: 12),
                        _promptCard(
                          title: l10n.settingsGlobalCard,
                          value: prefs?.getString("globalCharacterCard"),
                          hint: l10n.settingsGlobalCardHint,
                          onSave:
                              (v) => prefs?.setString("globalCharacterCard", v),
                        ),
                        const SizedBox(height: 12),
                        // TODO(l10n): вынести подписи в app_en.arb /
                        // app_ru.arb и перегенерировать локализацию.
                        toggle(
                          context,
                          l10n.rpStateToggle,
                          prefs?.getBool("rpStateEnabled") ?? true,
                          (value) {
                            selectionHaptic();
                            prefs?.setBool("rpStateEnabled", value);
                            setState(() {});
                          },
                          icon: const Icon(
                            Icons.theater_comedy_rounded,
                            color: Colors.grey,
                          ),
                          iconAfterwards: true,
                          onLongTap: () {
                            selectionHaptic();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(l10n.rpStateToggleDescription),
                                showCloseIcon: true,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        toggle(
                          context,
                          l10n.settingsUseSystem,
                          (prefs!.getBool("useSystem") ?? true),
                          (value) {
                            selectionHaptic();
                            prefs!.setBool("useSystem", value);
                            setState(() {});
                          },
                          icon: const Icon(
                            Icons.info_rounded,
                            color: Colors.grey,
                          ),
                          iconAfterwards: true,
                          onLongTap: () {
                            selectionHaptic();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.settingsUseSystemDescription,
                                ),
                                showCloseIcon: true,
                              ),
                            );
                          },
                        ),
                        toggle(
                          context,
                          l10n.settingsDisableMarkdown,
                          (prefs!.getBool("noMarkdown") ?? false),
                          (value) {
                            selectionHaptic();
                            prefs!.setBool("noMarkdown", value);
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            ),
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
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withAlpha(180),
                          ),
                        ),
                        const SizedBox(height: 12),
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
                        if (_useCustomParams)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _resetToRecommended,
                              icon: const Icon(
                                Icons.restart_alt_rounded,
                                size: 18,
                              ),
                              label: Text(l10n.settingsParamsReset),
                            ),
                          ),
                        const SizedBox(height: 8),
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
                          _paramSlider(
                            label: l10n.settingsNumCtx,
                            description: l10n.settingsNumCtxDescription,
                            value: _numCtx.toDouble(),
                            min: 2048,
                            max: 131072,
                            divisions: 63,
                            displayValue: (v) => v.round().toString(),
                            onChanged: (v) {
                              setState(() => _numCtx = v.round());
                              _saveInt("numCtx", v.round());
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  button(
                    l10n.settingsBehaviorNotUpdatedForOlderChats,
                    Icons.info_rounded,
                    null,
                    color: Colors.grey.harmonizeWith(
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
