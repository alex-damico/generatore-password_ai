import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import 'option_checkbox_group.dart';

/// Configuration controls for standard password generation mode.
class PasswordOptionsForm extends StatelessWidget {
  const PasswordOptionsForm({
    required this.lengthController,
    required this.includeNumbers,
    required this.includeSymbols,
    required this.onLengthChanged,
    required this.onIncludeNumbersChanged,
    required this.onIncludeSymbolsChanged,
    required this.onSubmit,
    super.key,
  });

  final TextEditingController lengthController;
  final bool includeNumbers;
  final bool includeSymbols;
  final ValueChanged<String> onLengthChanged;
  final ValueChanged<bool> onIncludeNumbersChanged;
  final ValueChanged<bool> onIncludeSymbolsChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: lengthController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onLengthChanged,
          onSubmitted: (_) => onSubmit(),
          decoration: const InputDecoration(
            labelText: AppStrings.lengthLabel,
            hintText: AppStrings.lengthHint,
            prefixIcon: Icon(Icons.straighten_rounded),
          ),
        ),
        const SizedBox(height: 12),
        OptionCheckboxGroup(
          items: [
            OptionCheckboxItem(
              label: AppStrings.includeNumbersLabel,
              value: includeNumbers,
              onChanged: onIncludeNumbersChanged,
            ),
            OptionCheckboxItem(
              label: AppStrings.includeSymbolsLabel,
              value: includeSymbols,
              onChanged: onIncludeSymbolsChanged,
            ),
          ],
        ),
      ],
    );
  }
}
