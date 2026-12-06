import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import 'option_checkbox_group.dart';

/// Configuration controls for Italian passphrase generation mode.
class PassphraseOptionsForm extends StatelessWidget {
  const PassphraseOptionsForm({
    required this.wordCountController,
    required this.separatorController,
    required this.capitalizeWords,
    required this.includeNumbers,
    required this.onWordCountChanged,
    required this.onSeparatorChanged,
    required this.onCapitalizeChanged,
    required this.onIncludeNumbersChanged,
    required this.onSubmit,
    super.key,
  });

  final TextEditingController wordCountController;
  final TextEditingController separatorController;
  final bool capitalizeWords;
  final bool includeNumbers;
  final ValueChanged<String> onWordCountChanged;
  final ValueChanged<String> onSeparatorChanged;
  final ValueChanged<bool> onCapitalizeChanged;
  final ValueChanged<bool> onIncludeNumbersChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: wordCountController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: onWordCountChanged,
                onSubmitted: (_) => onSubmit(),
                decoration: const InputDecoration(
                  labelText: AppStrings.wordCountLabel,
                  hintText: AppStrings.wordCountHint,
                  prefixIcon: Icon(Icons.format_list_numbered_rounded),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: separatorController,
                textInputAction: TextInputAction.done,
                onChanged: onSeparatorChanged,
                onSubmitted: (_) => onSubmit(),
                decoration: const InputDecoration(
                  labelText: AppStrings.separatorLabel,
                  hintText: AppStrings.separatorHint,
                  prefixIcon: Icon(Icons.space_bar_rounded),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OptionCheckboxGroup(
          items: [
            OptionCheckboxItem(
              label: AppStrings.capitalizeLabel,
              value: capitalizeWords,
              onChanged: onCapitalizeChanged,
            ),
            OptionCheckboxItem(
              label: AppStrings.includeNumbersLabel,
              value: includeNumbers,
              onChanged: onIncludeNumbersChanged,
            ),
          ],
        ),
      ],
    );
  }
}
