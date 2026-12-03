import 'package:flutter/services.dart';

String? validateEmail(String? v) {
  final t = (v ?? '').trim();
  final ok = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(t);
  return ok ? null : 'Enter a valid email address';
}

/// Kam az kam 8 harf, aur harf aur hindsay dono.
String? validatePassword(String? v) {
  final p = v ?? '';
  if (p.length < 8) return 'Use at least 8 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p)) {
    return 'Use both letters and numbers';
  }
  return null;
}

/// Sirf hindsay.
String normalizeCnic(String input) => input.replaceAll(RegExp(r'\D'), '');

/// 12345-1234567-1 (zyada se zyada 13 hindsay).
String formatCnic(String input) {
  final digits = normalizeCnic(input);
  final capped = digits.length > 13 ? digits.substring(0, 13) : digits;
  final formatted = StringBuffer();
  for (var i = 0; i < capped.length; i++) {
    if (i == 5 || i == 12) formatted.write('-');
    formatted.write(capped[i]);
  }
  return formatted.toString();
}

/// CNIC ka format theek ho to null (asli hone ki jaanch nahi ho sakti).
String? validateCnic(String? value) {
  final digits = normalizeCnic(value ?? '');
  if (digits.length != 13) return 'Enter 13 digits, e.g. 12345-1234567-1';
  if (RegExp(r'^(\d)\1{12}$').hasMatch(digits)) return 'This CNIC is not valid';
  return null;
}

String? validateCity(String? value) {
  final city = (value ?? '').trim();
  if (city.length < 2) return 'Enter your city';
  if (city.length > 40) return 'Keep it under 40 letters';
  return null;
}

int ageOn(DateTime dob, DateTime now) {
  var age = now.year - dob.year;
  if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
    age--;
  }
  return age;
}

bool isAdult(DateTime dob, DateTime now, {int minAge = 18}) =>
    ageOn(dob, now) >= minAge;

/// Likhte hue CNIC mein khud dash lagata hai.
class CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = formatCnic(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Keeps only the final digit visible in a 13-digit CNIC.
String maskCnic(String cnic) {
  final digits = normalizeCnic(cnic);
  if (digits.length != 13) return '-';
  return '*****-*******-${digits[12]}';
}
