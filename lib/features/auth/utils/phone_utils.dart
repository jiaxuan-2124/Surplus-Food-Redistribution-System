import 'package:flutter/services.dart';

final List<TextInputFormatter> myPhoneInputFormatters = [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(12),
];

String normalizeMyPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('60') && digits.length >= 11) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return '+60$digits';
}

String? validateMyPhone(String? v) {
  if (v == null || v.trim().isEmpty) return 'Enter phone';
  if (!RegExp(r'^\+60\d{9,10}$').hasMatch(normalizeMyPhone(v))) {
    return 'Enter 9-10 digits after +60';
  }
  return null;
}

String phoneWithoutCode(String saved) {
  var digits = saved.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('60') && digits.length >= 11) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}