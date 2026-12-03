import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel_go/core/utils/chunks.dart';
import 'package:parcel_go/core/utils/errors.dart';
import 'package:parcel_go/core/utils/format.dart';
import 'package:parcel_go/core/utils/validators.dart';
import 'package:parcel_go/data/models/saved_address.dart';

void main() {
  test('initials from a name', () {
    expect(initialsOf('Ali Khan'), 'AK');
    expect(initialsOf('  hamza  '), 'H');
    expect(initialsOf('Muhammad Ali Khan'), 'MK');
    expect(initialsOf(''), '?');
  });

  test('address label validation', () {
    expect(validateAddressLabel('Home'), isNull);
    expect(validateAddressLabel('   '), isNotNull);
    expect(validateAddressLabel(null), isNotNull);
    expect(
      validateAddressLabel('A very long label that is too long'),
      isNotNull,
    );
  });

  test('person name validation', () {
    expect(validatePersonName('Al'), isNull);
    expect(validatePersonName(' A '), isNotNull);
    expect(validatePersonName('x' * 41), isNotNull);
  });

  test('cnic is masked except the last digit', () {
    expect(maskCnic('12345-1234567-1'), '*****-*******-1');
    expect(maskCnic('1234512345678'), '*****-*******-8');
    expect(maskCnic('123'), '-');
  });

  test('lists are split into chunks', () {
    expect(chunked([1, 2, 3, 4, 5], 2), [
      [1, 2],
      [3, 4],
      [5],
    ]);
    expect(chunked(<int>[], 8), isEmpty);
    expect(chunked([1, 2], 8), [
      [1, 2],
    ]);
    expect(() => chunked([1], 0), throwsRangeError);
  });

  test('a wrong password gets its own message', () {
    expect(
      passwordError(FirebaseAuthException(code: 'wrong-password')),
      'The password is wrong.',
    );
    expect(
      passwordError(FirebaseAuthException(code: 'invalid-credential')),
      'The password is wrong.',
    );
    expect(
      passwordError(FirebaseAuthException(code: 'too-many-requests')),
      contains('Too many requests'),
    );
  });
}
