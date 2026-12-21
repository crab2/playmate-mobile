import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../features/orders/order_requirements.dart';
import 'twitch_discovery_ui.dart';

class ServiceRequirementInput extends StatefulWidget {
  const ServiceRequirementInput({
    super.key,
    required this.field,
    required this.controller,
  });
  final ServiceRequirementField field;
  final TextEditingController controller;
  @override
  State<ServiceRequirementInput> createState() =>
      _ServiceRequirementInputState();
}

class _ServiceRequirementInputState extends State<ServiceRequirementInput> {
  InputDecoration _fieldDecoration({
    required String label,
    String? hintText,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      filled: true,
      fillColor: TwitchDiscoveryColors.pillBg,
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, size: 19, color: OriginColors.secondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: TwitchDiscoveryColors.pillBorder),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final controller = widget.controller;
    final type = field.type.toUpperCase();
    if (type == 'SELECT') {
      final current = controller.text;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          key: Key('order-field-${field.key}'),
          initialValue:
              List.generate(
                field.options.length,
                field.valueAt,
              ).contains(current)
              ? current
              : null,
          isExpanded: true,
          dropdownColor: TwitchDiscoveryColors.cardBg,
          decoration: _fieldDecoration(label: field.label),
          hint: Text('请选择${field.label}'),
          items: List.generate(
            field.options.length,
            (index) => DropdownMenuItem(
              value: field.valueAt(index),
              child: Text(field.options[index]),
            ),
          ),
          onChanged: (value) => setState(() => controller.text = value ?? ''),
          validator: (value) => validateRequirement(field, value ?? ''),
        ),
      );
    }
    if (type == 'MULTI_SELECT') {
      final selected = parseRequirementSelections(controller.text).toSet();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: FormField<Set<String>>(
          initialValue: selected,
          validator: (value) =>
              validateRequirement(field, jsonEncode((value ?? {}).toList())),
          builder: (state) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                field.label,
                style: const TextStyle(
                  color: OriginColors.secondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(field.options.length, (index) {
                  final option = field.options[index];
                  final optionValue = field.valueAt(index);
                  final isSelected = selected.contains(optionValue);
                  return TwitchCategoryPill(
                    key: Key('order-field-${field.key}-$option'),
                    label: option,
                    selected: isSelected,
                    selectedColor: OriginColors.accent,
                    selectedTextColor: OriginColors.accentDeep,
                    outlinedSelected: true,
                    onTap: () {
                      final next = {...selected};
                      if (!isSelected) {
                        next.add(optionValue);
                      } else {
                        next.remove(optionValue);
                      }
                      setState(
                        () => controller.text = jsonEncode(next.toList()),
                      );
                      state.didChange(next);
                    },
                  );
                }),
              ),
              if (state.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    state.errorText!,
                    style: const TextStyle(
                      color: OriginColors.danger,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (type == 'BOOLEAN') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          key: Key('order-field-${field.key}'),
          initialValue: controller.text.isEmpty ? null : controller.text,
          dropdownColor: TwitchDiscoveryColors.cardBg,
          decoration: _fieldDecoration(label: field.label),
          items: const [
            DropdownMenuItem(value: 'true', child: Text('是')),
            DropdownMenuItem(value: 'false', child: Text('否')),
          ],
          onChanged: (value) => setState(() => controller.text = value ?? ''),
          validator: (value) => validateRequirement(field, value ?? ''),
        ),
      );
    }
    final multiline =
        type == 'TEXTAREA' || type == 'TEXT' && (field.maxLength ?? 0) > 40;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        key: Key('order-field-${field.key}'),
        controller: controller,
        minLines: multiline ? 3 : 1,
        maxLines: multiline ? null : 1,
        maxLength: field.maxLength,
        keyboardType: type == 'NUMBER'
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : type == 'DATETIME'
            ? TextInputType.datetime
            : null,
        readOnly: type == 'DATETIME',
        onTap: type == 'DATETIME' ? () => _pickRequirementDate(field) : null,
        decoration: _fieldDecoration(
          label: '${field.label}${field.required ? '（必填）' : '（选填）'}',
          hintText: field.placeholder,
          prefixIcon: type == 'DATETIME' ? Icons.event_rounded : null,
        ),
        validator: (value) => validateRequirement(field, value ?? ''),
      ),
    );
  }

  Future<void> _pickRequirementDate(ServiceRequirementField field) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (!mounted || time == null) return;
    setState(
      () => widget.controller.text = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ).toIso8601String().substring(0, 16),
    );
  }
}
