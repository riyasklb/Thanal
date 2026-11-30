import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/form_fields.dart';
import '../../data/dob.dart';

/// "Date of birth" for admission and Edit details: the full date when it is
/// known (then birthdays show), otherwise only the year or a guessed age.
class DobInput extends StatefulWidget {
  const DobInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.error,
  });

  final DobValue value;
  final ValueChanged<DobValue> onChanged;

  /// Shown under the field (e.g. after Next was tapped with it empty).
  final String? error;

  @override
  State<DobInput> createState() => _DobInputState();
}

class _DobInputState extends State<DobInput> {
  late final _year = TextEditingController(text: widget.value.year);
  late final _age = TextEditingController(text: widget.value.age);

  @override
  void dispose() {
    _year.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: widget.value.date ?? DateTime(now.year - 60, 1, 1),
      firstDate: DateTime(now.year - 120),
      lastDate: now,
      helpText: 'Date of birth',
      // Typing 14/08/1952 off a card beats scrolling back 70 years.
      initialEntryMode: DatePickerEntryMode.input,
      fieldHintText: 'dd/mm/yyyy',
    );
    if (d != null) widget.onChanged(widget.value.copyWith(date: d));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = widget.value;
    final age = v.ageYears;

    final Widget field = switch (v.known) {
      DobKnown.date => Material(
          key: const ValueKey('dob-date'),
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
                color: widget.error != null
                    ? AppColors.attention
                    : AppColors.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _pickDate,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              child: Row(
                children: [
                  const Icon(Icons.cake_outlined,
                      size: 20, color: AppColors.forest),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      v.date == null
                          ? 'Choose the date — from Aadhaar, a school record or the family'
                          : '${Formatters.fullDate(v.date!)} · $age years',
                      style: text.bodyLarge?.copyWith(
                          color: v.date == null
                              ? AppColors.textSecondary
                              : AppColors.charcoal),
                    ),
                  ),
                  const Icon(Icons.edit_calendar_outlined,
                      size: 18, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      DobKnown.year => _NumberRow(
          key: const ValueKey('dob-year'),
          label: 'Year of birth',
          hint: 'e.g. ${DateTime.now().year - 70}',
          controller: _year,
          maxLength: 4,
          width: 170,
          note: age == null ? null : 'About $age years old',
          onChanged: (s) => widget.onChanged(v.copyWith(year: s)),
        ),
      DobKnown.age => _NumberRow(
          key: const ValueKey('dob-age'),
          label: 'Age',
          hint: 'Years',
          controller: _age,
          maxLength: 3,
          width: 130,
          note: 'A guess is fine',
          onChanged: (s) => widget.onChanged(v.copyWith(age: s)),
        ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceWrap<DobKnown>(
          options: const [
            ChoiceOption(DobKnown.date, 'Full date known',
                icon: Icons.event_available_outlined),
            ChoiceOption(DobKnown.year, 'Only the year',
                icon: Icons.calendar_today_outlined),
            ChoiceOption(DobKnown.age, 'Only an age (a guess)',
                icon: Icons.help_outline_rounded),
          ],
          selected: {v.known},
          onChanged: (s) => widget.onChanged(v.copyWith(known: s.first)),
        ),
        const SizedBox(height: 10),
        field,
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              widget.error != null
                  ? Icons.error_outline_rounded
                  : v.approximate
                      ? Icons.info_outline_rounded
                      : Icons.cake_outlined,
              size: 16,
              color: widget.error != null
                  ? AppColors.attention
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                widget.error ??
                    (v.approximate
                        ? 'No birthday will be shown — the exact day isn’t known. Add it later in Edit details.'
                        : 'Their birthday will show on the profile, with a reminder the day before.'),
                style: text.bodySmall?.copyWith(
                    fontSize: 13,
                    color: widget.error != null
                        ? AppColors.attention
                        : AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.maxLength,
    required this.width,
    required this.onChanged,
    this.note,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final int maxLength;
  final double width;
  final ValueChanged<String> onChanged;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: width,
          child: AppTextField(
            label: label,
            hint: hint,
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(maxLength),
            ],
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 14),
        if (note != null)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(note!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.charcoal)),
            ),
          ),
      ],
    );
  }
}
