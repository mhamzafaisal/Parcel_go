import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/core/utils/validators.dart';

void main() {
  test('CNIC is formatted with dashes and capped at 13 digits', () {
    expect(formatCnic('1234512345671'), '12345-1234567-1');
    expect(formatCnic('12345'), '12345');
    expect(formatCnic('123456'), '12345-6');
    expect(formatCnic('abc12345-1234567-1999'), '12345-1234567-1');
    expect(normalizeCnic('12345-1234567-1'), '1234512345671');
  });

  test('CNIC input formatter adds dashes while typing', () {
    final formatter = CnicInputFormatter();
    final result = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '1234512'),
    );
    expect(result.text, '12345-12');
    expect(result.selection.baseOffset, 8);
  });

  test('CNIC validation checks the format only', () {
    expect(validateCnic('12345-1234567-1'), isNull);
    expect(validateCnic('1234512345671'), isNull);
    expect(validateCnic('12345-123456'), isNotNull);
    expect(validateCnic(''), isNotNull);
    expect(validateCnic(null), isNotNull);
    expect(validateCnic('1111111111111'), isNotNull);
  });

  test('age is counted from the date of birth', () {
    final dob = DateTime(2008, 11, 29);
    expect(ageOn(dob, DateTime(2026, 11, 29)), 18);
    expect(ageOn(dob, DateTime(2026, 11, 28)), 17);
    expect(ageOn(DateTime(2000, 2, 29), DateTime(2026, 2, 28)), 25);
  });

  test('only adults pass the age check', () {
    expect(isAdult(DateTime(2008, 11, 29), DateTime(2026, 11, 29)), isTrue);
    expect(isAdult(DateTime(2008, 11, 30), DateTime(2026, 11, 29)), isFalse);
    expect(
      isAdult(DateTime(2000, 1, 1), DateTime(2026, 11, 29), minAge: 21),
      isTrue,
    );
  });

  test('city validation', () {
    expect(validateCity('Faisalabad'), isNull);
    expect(validateCity(' A '), isNotNull);
    expect(validateCity(null), isNotNull);
    expect(validateCity('x' * 41), isNotNull);
  });

  test('email validation', () {
    expect(validateEmail('hamza@example.com'), isNull);
    expect(validateEmail('  hamza+rider@gmail.com '), isNull);
    expect(validateEmail('hamza@example'), isNotNull);
    expect(validateEmail('hamza example.com'), isNotNull);
    expect(validateEmail(''), isNotNull);
    expect(validateEmail(null), isNotNull);
  });

  test('password validation', () {
    expect(validatePassword('abc12345'), isNull);
    expect(validatePassword('short1'), isNotNull);
    expect(validatePassword('onlyletters'), isNotNull);
    expect(validatePassword('12345678'), isNotNull);
    expect(validatePassword(null), isNotNull);
  });
}
