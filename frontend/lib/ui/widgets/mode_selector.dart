import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../models/generator_mode.dart';

/// Segmented control allowing the user to switch between Password and Passphrase modes.
class ModeSelector extends StatelessWidget {
  const ModeSelector({
    required this.selectedMode,
    required this.onModeChanged,
    super.key,
  });

  final GeneratorMode selectedMode;
  final ValueChanged<GeneratorMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<GeneratorMode>(
      segments: const [
        ButtonSegment<GeneratorMode>(
          value: GeneratorMode.password,
          label: Text(AppStrings.modePassword),
          icon: Icon(Icons.password_rounded),
        ),
        ButtonSegment<GeneratorMode>(
          value: GeneratorMode.passphrase,
          label: Text(AppStrings.modePassphrase),
          icon: Icon(Icons.short_text_rounded),
        ),
      ],
      selected: {selectedMode},
      onSelectionChanged: (selection) => onModeChanged(selection.first),
    );
  }
}
