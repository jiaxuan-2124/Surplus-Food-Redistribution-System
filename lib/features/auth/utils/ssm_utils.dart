import 'package:flutter/services.dart';

final List<TextInputFormatter> ssmInputFormatters = [
  FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z-]')),
  LengthLimitingTextInputFormatter(12),
];

String normalizeSsm(String input) {
  final value = input.trim().toUpperCase();
  final oldStyle = RegExp(r'^(\d{6,9})([A-Z])$').firstMatch(value);
  if (oldStyle != null) {
    return '${oldStyle.group(1)}-${oldStyle.group(2)}';
  }
  return value;
}

String? validateSsm(String? value) {
  final v = normalizeSsm(value ?? '');
  if (v.isEmpty) return 'Enter SSM no';
  final oldStyle = RegExp(r'^\d{6,9}-[A-Z]$').hasMatch(v);
  final newStyle = RegExp(r'^\d{12}$').hasMatch(v);
  if (!oldStyle && !newStyle) {
    return 'Use 002984120-T or 12 digits';
  }
  return null;
}