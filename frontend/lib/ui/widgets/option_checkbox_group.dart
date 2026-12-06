import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Descriptor for a single checkbox option inside [OptionCheckboxGroup].
final class OptionCheckboxItem {
  const OptionCheckboxItem({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
}

/// Reusable bordered card grouping multiple checkbox options with dividers.
class OptionCheckboxGroup extends StatelessWidget {
  const OptionCheckboxGroup({required this.items, super.key});

  final List<OptionCheckboxItem> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            CheckboxListTile(
              title: Text(
                items[i].label,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: colors.textLabel,
                ),
              ),
              value: items[i].value,
              onChanged: (checked) => items[i].onChanged(checked ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              shape: _tileShape(i, items.length),
            ),
          ],
        ],
      ),
    );
  }

  ShapeBorder _tileShape(int index, int count) {
    if (count == 1) {
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    }
    if (index == 0) {
      return const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      );
    }
    if (index == count - 1) {
      return const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
      );
    }
    return const RoundedRectangleBorder();
  }
}
