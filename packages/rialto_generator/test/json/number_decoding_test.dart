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

import '../documents.dart';

/// How a document decodes a number: an `int`, a `BigInt` beyond an `int`, a [DecimalNumber] with a fraction or an
/// exponent, a `double` only for `.inf` and `.nan`, and a string for anything YAML does not read as a number (K2.1).
void main() {
  /// The value [written] decodes to, as the value of the key `n`.
  Object? decode(String written) => readText('n: $written\n', 'doc.yaml').at('/n');

  /// Each of [cases], written as the key, decodes to the matcher it maps to.
  void expectDecoded(Map<String, Object?> cases) {
    for (final MapEntry(key: written, value: matcher) in cases.entries) {
      // When
      final value = decode(written);

      // Then
      expect(value, matcher, reason: written);
    }
  }

  group('given an integer written in decimal digits', () {
    test('when it fits an int, then it decodes to that int, whatever its sign or leading zeros', () {
      // Given
      final cases = {
        '0': allOf(isA<int>(), 0),
        '-0': allOf(isA<int>(), 0),
        '+5': allOf(isA<int>(), 5),
        '007': allOf(isA<int>(), 7),
        '42': allOf(isA<int>(), 42),
        '-42': allOf(isA<int>(), -42),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is the largest or the smallest int, then it decodes to that int', () {
      // Given
      final cases = {
        '9223372036854775807': allOf(isA<int>(), 9223372036854775807),
        '-9223372036854775808': allOf(isA<int>(), -9223372036854775808),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is one beyond the range of an int, then it decodes to the exact BigInt', () {
      // Given
      final cases = {
        '9223372036854775808': BigInt.parse('9223372036854775808'),
        '-9223372036854775809': BigInt.parse('-9223372036854775809'),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it has hundreds of digits, then it decodes to the exact BigInt', () {
      // Given
      final digits = '1${'0' * 300}';

      // When
      final value = decode('-$digits');

      // Then
      expect(value, BigInt.parse('-$digits'));
    });
  });

  group('given an integer written in hexadecimal or octal', () {
    test('when it fits an int, then it decodes to that int', () {
      // Given
      final cases = {
        '0x0': allOf(isA<int>(), 0),
        '0o0': allOf(isA<int>(), 0),
        '0xff': allOf(isA<int>(), 255),
        '0xFf': allOf(isA<int>(), 255),
        '0o777': allOf(isA<int>(), 511),
        '0x7FFFFFFFFFFFFFFF': allOf(isA<int>(), 9223372036854775807),
        '0o777777777777777777777': allOf(isA<int>(), 9223372036854775807),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is beyond an int, then it decodes to the exact BigInt, never wrapped round to a negative', () {
      // Given
      final cases = {
        '0x8000000000000000': BigInt.parse('9223372036854775808'),
        '0xFFFFFFFFFFFFFFFF': BigInt.parse('18446744073709551615'),
        '0o1777777777777777777777': BigInt.parse('18446744073709551615'),
        '0x${'F' * 40}': BigInt.parse('F' * 40, radix: 16),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is not in the form YAML gives one, then it decodes to the text as written', () {
      // Given: an upper case prefix, a sign, a binary prefix, or digits outside the radix.
      final cases = {
        for (final written in ['0XFF', '-0x1F', '+0x1F', '0b101', '0o8', '0xG', '0x']) written: written,
      };

      // When, then
      expectDecoded(cases);
    });
  });

  group('given a number with a fraction or an exponent', () {
    test('when it is read, then it decodes to a DecimalNumber that keeps the text exactly as written', () {
      // Given
      final written = [
        '12.50',
        '-0.0',
        '0.',
        '5.',
        '.5',
        '-.5',
        '+1.5',
        '00.5',
        '1.0',
        '0.1',
        '1e3',
        '1E3',
        '1e+3',
        '1e-7',
        '-2.5e3',
        '0.1234567890123456789',
      ];

      // When, then
      expectDecoded({
        for (final text in written) text: const TypeMatcher<DecimalNumber>().having((it) => it.text, 'text', text),
      });
    });

    test('when it is beyond the range or the precision of a double, then it keeps its exact text', () {
      // Given
      final written = ['1e400', '-1e400', '1e-400', '4.9e-324', '99999999999999999999.5', '1.00000000000000000001'];
      final cases = {for (final text in written) text: DecimalNumber(text)};

      // When, then
      expectDecoded(cases);
    });

    test('when it is followed by a comment, then the comment is not part of its text', () {
      // When
      final value = decode('12.50 # a price');

      // Then
      expect(value, const DecimalNumber('12.50'));
    });

    test('when it is not in the form of a YAML number, then it decodes to the text as written', () {
      // Given: an underscore as a separator, a second dot, or an exponent without digits.
      final cases = {
        for (final written in ['1_000', '1_000.5', '1e3.5', '1.5e', '1.2.3', '1,5']) written: written,
      };

      // When, then
      expectDecoded(cases);
    });
  });

  group('given infinity or not-a-number, which are no JSON', () {
    test('when it is written in any case YAML allows, then it decodes to a double', () {
      // Given
      final cases = {
        '.inf': double.infinity,
        '+.inf': double.infinity,
        '.Inf': double.infinity,
        '.INF': double.infinity,
        '-.inf': double.negativeInfinity,
        '-.Inf': double.negativeInfinity,
        '!!float .inf': double.infinity,
        '.nan': isNaN,
        '.NaN': isNaN,
        '.NAN': isNaN,
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is written in another form, then it decodes to the text as written', () {
      // Given
      final cases = {
        for (final written in ['inf', 'Infinity', 'NaN', 'nan']) written: written,
      };

      // When, then
      expectDecoded(cases);
    });
  });

  group('given a number with a tag', () {
    test('when it is tagged !!float but written as an integer, then it decodes to that integer', () {
      // Given
      final cases = {
        '!!float 12': allOf(isA<int>(), 12),
        '!!float +12': allOf(isA<int>(), 12),
        '!!float -0': allOf(isA<int>(), 0),
        '!!float 123456789012345678901234567890': BigInt.parse('123456789012345678901234567890'),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is tagged !!float and has a fraction or an exponent, then it keeps its exact text', () {
      // Given
      final cases = {
        '!!float 1e3': const DecimalNumber('1e3'),
        '!!float 99999999999999999999.5': const DecimalNumber('99999999999999999999.5'),
        '!!float "0.10"': const DecimalNumber('0.10'),
      };

      // When, then
      expectDecoded(cases);
    });

    test('when it is tagged !!int, then it decodes to that int, also quoted or in hexadecimal', () {
      // Given
      final cases = {'!!int "12"': allOf(isA<int>(), 12), '!!int 0x1F': allOf(isA<int>(), 31)};

      // When, then
      expectDecoded(cases);
    });

    test('when it is tagged !!str, then it decodes to the text as written', () {
      // Given
      final cases = {
        for (final written in ['12', '1.5', '1e3', '0x1F', '.inf']) '!!str $written': written,
      };

      // When, then
      expectDecoded(cases);
    });

    test('when its tag does not fit its text, then the document is unreadable with where and why', () {
      for (final written in ['!!float 0x1F', '!!float -.nan', '!!int 1.5']) {
        // When
        final result = readDocument('doc.yaml', text: 'n: $written\n');

        // Then
        expect(
          result,
          isA<DocumentResultUnreadable>().having((it) => (it.location.line, it.location.column), 'position', (1, 4)),
          reason: written,
        );
      }
    });
  });

  group('given a number that is quoted, or written as a block scalar', () {
    test('when it has no tag, then it decodes to a string', () {
      // Given
      final cases = {'"12"': '12', "'1.5'": '1.5', '"0x1F"': '0x1F', '"1e400"': '1e400', '|\n  12.50': '12.50\n'};

      // When, then
      expectDecoded(cases);
    });
  });

  group('given a number shared by an anchor and an alias', () {
    test('when both are read, then both keep the exact value, each at the position of its own key', () {
      // Given
      const text = 'price: &p 12.50\nlimit: &l 0xFFFFFFFFFFFFFFFF\nsame: *p\nwide: *l\n';

      // When
      final document = readText(text, 'doc.yaml');

      // Then
      expect(document.at('/price'), const DecimalNumber('12.50'));
      expect(document.at('/same'), const DecimalNumber('12.50'));
      expect(document.at('/limit'), BigInt.parse('18446744073709551615'));
      expect(document.at('/wide'), BigInt.parse('18446744073709551615'));
      expect(document.locate('/same').line, 3);
      expect(document.locate('/wide').line, 4);
    });
  });

  group('given numbers inside collections', () {
    test('when they are in a flow list or a flow map, then each decodes as it would on its own', () {
      // When
      final document = readText('list: [1.10, 0x10, 1e2, 7]\nmap: {a: 1.0, b: -0.0, c: .inf}\n', 'doc.yaml');

      // Then
      expect(document.at('/list'), [const DecimalNumber('1.10'), 16, const DecimalNumber('1e2'), 7]);
      expect(document.at('/map'), {
        'a': const DecimalNumber('1.0'),
        'b': const DecimalNumber('-0.0'),
        'c': double.infinity,
      });
      expect(document.locate('/list/2').column, 20);
    });

    test('when they are in a block list, then each element keeps its own position', () {
      // When
      final document = readText('list:\n  - 1.5\n  - 2\n  - 0x1F\n', 'doc.yaml');

      // Then
      expect(document.at('/list'), [const DecimalNumber('1.5'), 2, 31]);
      expect(
        [
          for (final i in [0, 1, 2]) document.locate('/list/$i').line,
        ],
        [2, 3, 4],
      );
    });
  });

  group('given a JSON document', () {
    test('when it holds numbers, then each decodes exactly as in YAML, with its position', () {
      // Given
      const text = '{"a": 1.0E+2, "b": -0, "c": 1e-7, "d": 12345678901234567890, "e": [0.5]}';

      // When
      final document = readText(text, 'doc.json');

      // Then
      expect(document.at('/a'), const DecimalNumber('1.0E+2'));
      expect(document.at('/b'), allOf(isA<int>(), 0));
      expect(document.at('/c'), const DecimalNumber('1e-7'));
      expect(document.at('/d'), BigInt.parse('12345678901234567890'));
      expect(document.at('/e/0'), const DecimalNumber('0.5'));
      expect((document.locate('/c').line, document.locate('/c').column), (1, 24));
    });
  });

  group('given values next to numbers that are no numbers', () {
    test('when a boolean or a null is read, then it decodes to a bool or null, and yes or no stays text', () {
      // Given
      final cases = {
        'true': true,
        'True': true,
        'TRUE': true,
        'false': false,
        'yes': 'yes',
        'no': 'no',
        'on': 'on',
        '~': isNull,
        'null': isNull,
        'Null': isNull,
        '': isNull,
      };

      // When, then
      expectDecoded(cases);
    });
  });
}
