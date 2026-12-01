// Copyright (c) 2021 - 2026 Buijs Software
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with
// the License. You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
// an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';

/// A [DecimalNumber]: the integer it equals, the nearest double, and equality by its text.
void main() {
  group('given a decimal number that equals a whole number', () {
    test('when it is turned into an int, then it gives that int, however the fraction or exponent is written', () {
      // Given
      const integers = {
        '1.0': 1,
        '-0.0': 0,
        '0.000e5': 0,
        '00012.000': 12,
        '1.5e1': 15,
        '1200e-2': 12,
        '0.0012e4': 12,
        '+.5e1': 5,
        '10e-1': 1,
        '0.1e1': 1,
        '1e0': 1,
        '1E-0': 1,
        '-5e-0': -5,
        '1e+18': 1000000000000000000,
        '-1e18': -1000000000000000000,
        '50.0': 50,
        '5e1': 50,
        '+0.5E2': 50,
        '-120e-1': -12,
        '5.': 5,
        '0.0': 0,
      };

      for (final MapEntry(key: text, value: integer) in integers.entries) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, integer, reason: text);
      }
    });

    test('when it is the largest or the smallest int, then it gives that int', () {
      // Given
      const integers = {
        '9.223372036854775807e18': 9223372036854775807,
        '9223372036854775807.000': 9223372036854775807,
        '-9223372036854775808.0': -9223372036854775808,
        '-9.223372036854775808e18': -9223372036854775808,
      };

      for (final MapEntry(key: text, value: integer) in integers.entries) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, integer, reason: text);
      }
    });
  });

  group('given a decimal number that is no int', () {
    test('when it has a fraction, then it gives null', () {
      // Given
      const texts = [
        '0.5',
        '12.50',
        '5e-1',
        '1.25e1',
        '125e-1',
        '1e-1',
        '1e-0000000000000000000000001',
        '50.00000000000000000001',
      ];

      for (final text in texts) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, isNull, reason: text);
      }
    });

    test('when it is one beyond the range of an int, then it gives null rather than a wrapped value', () {
      // Given
      const texts = [
        '9223372036854775808.0',
        '9.223372036854775808e18',
        '-9223372036854775809.0',
        '1e19',
        '-1e19',
        '1e400',
      ];

      for (final text in texts) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, isNull, reason: text);
      }
    });

    test('when its exponent is beyond an int itself, then it gives null without overflowing', () {
      // Given
      const texts = ['1e9223372036854775807', '1e-9223372036854775808', '1e99999999999999999999', '0.5e-99999999999'];

      for (final text in texts) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, isNull, reason: text);
      }
    });

    test('when its text is no number, then it gives null', () {
      // Given
      const texts = ['', '-', '.', 'e5', '1e', '1.2.3', ' 1.0', '1.0 ', '1_000.0', '0x1F', 'x'];

      for (final text in texts) {
        // When
        final result = DecimalNumber(text).toInt();

        // Then
        expect(result, isNull, reason: text);
      }
    });

    test('when it is zero with an exponent beyond an int, then it is still zero', () {
      // When
      final result = const DecimalNumber('0e99999999999999999999').toInt();

      // Then
      expect(result, 0);
    });
  });

  group('given a decimal number turned into a double', () {
    test('when it is within the range of a double, then it gives the nearest double', () {
      // Given
      const doubles = {'12.50': 12.5, '0.1': 0.1, '-2.5e3': -2500.0, '.5': 0.5, '5.': 5.0};

      for (final MapEntry(key: text, value: nearest) in doubles.entries) {
        // When
        final result = DecimalNumber(text).toDouble();

        // Then
        expect(result, nearest, reason: text);
      }
    });

    test('when it is beyond the range of a double, then it gives infinity or zero, while its text stays exact', () {
      // Given
      const large = DecimalNumber('1e400');
      const small = DecimalNumber('-1e400');
      const tiny = DecimalNumber('1e-400');

      // When
      final doubles = (large.toDouble(), small.toDouble(), tiny.toDouble());

      // Then
      expect(doubles, (double.infinity, double.negativeInfinity, 0.0));
      expect((large.text, small.text, tiny.text), ('1e400', '-1e400', '1e-400'));
    });

    test('when it is negative zero, then it gives a negative zero', () {
      // When
      final result = const DecimalNumber('-0.0').toDouble();

      // Then
      expect(result, 0.0);
      expect(result.isNegative, isTrue);
    });

    test('when its text is no number, then it gives not-a-number', () {
      // When
      final result = const DecimalNumber('1_000.0').toDouble();

      // Then
      expect(result, isNaN);
    });
  });

  group('given two decimal numbers', () {
    test('when they are written the same, then they are equal, with the same hash code', () {
      // Given
      final number = DecimalNumber('12.50'.toString());
      final same = DecimalNumber('12.5${'0'}');

      // When
      final equal = number == same;

      // Then
      expect(identical(number, same), isFalse);
      expect(equal, isTrue);
      expect(number.hashCode, same.hashCode);
    });

    test('when they are equal in value but written otherwise, then they are not equal, as their text is kept', () {
      // Given
      const number = DecimalNumber('1000.0');

      for (final other in ['1e3', '1000', '1000.00', '+1000.0', '1.0e3']) {
        // When
        final equal = number == DecimalNumber(other);

        // Then
        expect(equal, isFalse, reason: other);
      }
    });

    test('when one is compared with a double, an int or its text, then it is not equal', () {
      // Given
      const number = DecimalNumber('12.0');

      for (final Object other in [12.0, 12, '12.0']) {
        // When
        final equal = number == other;

        // Then
        expect(equal, isFalse, reason: '$other');
      }
    });
  });

  test('given a decimal number, when it is printed, then it prints its text as written', () {
    // Given
    const number = DecimalNumber('-0.10e+03');

    // When
    final printed = '$number';

    // Then
    expect(printed, '-0.10e+03');
  });
}
