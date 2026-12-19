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

import 'dart:io';

import 'package:rialto_generator/rialto_generator.dart';
import 'package:rialto_generator/src/json/json_pointer.dart';
import 'package:rialto_generator/src/json/json_values.dart';
import 'package:test/test.dart';

import '../documents.dart';

/// Reading a located document: its values, numbers and keys, the position of each element, and how a location prints.
void main() {
  /// Writes [text] to the file [name] in a directory of its own, removed after the test.
  String write(String name, String text) {
    final work = Directory.systemTemp.createTempSync('rialto-document');
    addTearDown(() => work.deleteSync(recursive: true));
    return (File('${work.path}/$name')..writeAsStringSync(text)).path;
  }

  /// The value of [document] at each of [pointers], by its pointer.
  Map<String, Object?> valuesAt(LocatedDocument document, List<String> pointers) => {
    for (final pointer in pointers) pointer: document.at(pointer),
  };

  (String, int?, int?) position(LocatedDocument document, String pointer) {
    final location = document.locate(pointer);
    return (location.file, location.line, location.column);
  }

  group('given a YAML document', () {
    test('when it is read, then it keeps the line and column of every key and list element', () {
      // When
      final document = readText('a:\n  b: [x, y]\n  "c/d~e": 1\n', 'doc.yaml');

      // Then
      expect(document.root, {
        'a': {
          'b': ['x', 'y'],
          'c/d~e': 1,
        },
      });
      expect(
        {
          for (final pointer in ['', '/a', '/a/b', '/a/b/1', '/a/c~1d~0e']) pointer: position(document, pointer),
        },
        {
          '': ('doc.yaml', 1, 1),
          '/a': ('doc.yaml', 1, 1),
          '/a/b': ('doc.yaml', 2, 3),
          '/a/b/1': ('doc.yaml', 2, 10),
          '/a/c~1d~0e': ('doc.yaml', 3, 3),
        },
      );
    });

    test('when a pointer has no position, then it is located at its nearest ancestor', () {
      // Given
      final document = readText('a:\n  b: 1\n', 'doc.yaml');

      // When
      final location = document.locate('/a/b/missing/deeper');

      // Then
      expect((location.line, location.column, location.pointer), (2, 3, '/a/b/missing/deeper'));
    });

    test('when its values are changed, then that is not supported', () {
      // Given
      final document = readText('a: {b: [1]}\n', 'doc.yaml');

      // When
      void changeTheRoot() => document.root['x'] = 1;

      // Then
      expect(changeTheRoot, throwsUnsupportedError);

      // When
      void addToAList() => (document.at('/a/b') as List).add(2);

      // Then
      expect(addToAList, throwsUnsupportedError);
    });

    test('when its text is empty or only a comment, then it is an empty mapping', () {
      for (final text in ['', '# only a comment\n']) {
        // When
        final document = readText(text, 'empty.yaml');

        // Then
        expect(document.root, isEmpty, reason: text);
        expect(position(document, ''), ('empty.yaml', null, null), reason: text);
      }
    });
  });

  test('given a JSON file, when it is read, then it is read as YAML, with positions', () {
    // Given
    final file = write('doc.json', '{\n  "types": {\n    "A": {"kind": "enum", "members": ["a"]}\n  }\n}\n');

    // When
    final document = readable(readDocument(file));

    // Then
    expect(document.at('/types/A/members/0'), 'a');
    expect(document.locate('/types/A').line, 3);
    expect(document.locate('/types/A').column, 5);
  });

  group('given a number in a document', () {
    test('when it is beyond an int or has a fraction, then it keeps its exact value (K2.1)', () {
      // When
      final document = readText(
        'int: 42\nhuge: 123456789012345678901234567890\nprice: 12.50\nexp: -2.5e3\njson: {"m": 0.1234567890123456789}\n'
            'quoted: "1.5"\nendless: .inf\n',
        'doc.yaml',
      );

      // Then
      expect(valuesAt(document, ['/int', '/huge', '/price', '/exp', '/json/m', '/quoted', '/endless']), {
        '/int': 42,
        '/huge': BigInt.parse('123456789012345678901234567890'),
        '/price': const DecimalNumber('12.50'),
        '/exp': const DecimalNumber('-2.5e3'),
        '/json/m': const DecimalNumber('0.1234567890123456789'),
        '/quoted': '1.5',
        '/endless': double.infinity,
      });
    });

    test('when it is beyond a double, then it keeps its exact value (K2.1)', () {
      // Given
      final digits = '9' * 400;

      // When
      final document = readText('large: 1e400\nsmall: -1e400\nint: $digits\nnan: .nan\n', 'doc.yaml');

      // Then
      expect(valuesAt(document, ['/large', '/small', '/int', '/nan']), {
        '/large': const DecimalNumber('1e400'),
        '/small': const DecimalNumber('-1e400'),
        '/int': BigInt.parse(digits),
        '/nan': isNaN,
      });
    });

    test('when it has a tag, an anchor, quotes or escapes, then it is read without them (K1.11)', () {
      for (final written in [
        '!!float 12.50',
        '!!float "12.50"',
        "!!float '12.50'",
        r'!!float "1\x32.50"',
        '&a 12.50',
        '&a !!float 12.50',
      ]) {
        // When
        final value = readText('n: $written\n', 'doc.yaml').at('/n');

        // Then
        expect(value, const DecimalNumber('12.50'), reason: written);
      }
    });

    test('when it is tagged as a float but infinite or whole, then it is a double or an int (K1.11)', () {
      // When
      final infinite = readText('n: !!float .inf\n', 'doc.yaml').at('/n');
      final whole = readText('n: !!float 12\n', 'doc.yaml').at('/n');

      // Then
      expect(infinite, double.infinity);
      expect(whole, allOf(isA<int>(), 12));
    });

    test('when it is a hexadecimal or octal integer, then it keeps its exact value, also beyond an int', () {
      // When
      final document = readText(
        'small: 0x1F\noctal: 0o17\nfull: 0xFFFFFFFFFFFFFFFF\nwide: 0x1FFFFFFFFFFFFFFFF\ntext: !!str 0x1F\n',
        'doc.yaml',
      );

      // Then
      expect(valuesAt(document, ['/small', '/octal', '/full', '/wide', '/text']), {
        '/small': 31,
        '/octal': 15,
        '/full': BigInt.parse('FFFFFFFFFFFFFFFF', radix: 16),
        '/wide': BigInt.parse('1FFFFFFFFFFFFFFFF', radix: 16),
        '/text': '0x1F',
      });
    });

    test('when it is a hexadecimal integer tagged and quoted, or anchored, then it keeps its exact value', () {
      // When
      final document = readText('quoted: !!int "0xFFFFFFFFFFFFFFFF"\nanchored: &a 0x10000000000000000\n', 'doc.yaml');

      // Then
      expect(document.at('/quoted'), BigInt.parse('FFFFFFFFFFFFFFFF', radix: 16));
      expect(document.at('/anchored'), BigInt.parse('10000000000000000', radix: 16));
    });

    test(
      'when a comment after its anchor ends in \\r alone, then the number on the next line keeps its exact value',
      () {
        for (final (text, value) in [
          ('n: &a # comment\r  0xFFFFFFFFFFFFFFFF\r', BigInt.parse('FFFFFFFFFFFFFFFF', radix: 16)),
          ('n: &a # comment\r  9007199254740993.5\r', const DecimalNumber('9007199254740993.5')),
        ]) {
          // When
          final document = readText(text, 'doc.yaml');

          // Then
          expect(document.at('/n'), value, reason: text);
        }
      },
    );

    test('when it is tagged as a string, then it stays a string, also after an anchor with # in its name', () {
      // When
      final value = readText('n: &a#b !!str 0x10000000000000000\n', 'doc.yaml').at('/n');

      // Then
      expect(value, '0x10000000000000000');
    });
  });

  group('given the keys of a mapping', () {
    test('when two keys are read by package:yaml as the same number, then they are a key used twice', () {
      // A limit of package:yaml, documented at readDocument.

      // When
      final result = readDocument('doc.yaml', text: '0xFFFFFFFFFFFFFFFF: a\n-1: b\n');

      // Then
      expect(result, isA<DocumentResultUnreadable>().having((it) => it.location.line, 'line', 2));
    });

    test('when a key is empty, also with a tag or an anchor, then it is read as empty', () {
      for (final text in [': 1\n', '!!null : 1\n', '&a : 1\n']) {
        // When
        final document = readText(text, 'doc.yaml');

        // Then
        expect(document.root.keys, [''], reason: text);
      }
    });

    test('when a key is tagged and quoted, then it is read as written', () {
      // When
      final document = readText('!!float "12.50": a\n', 'doc.yaml');

      // Then
      expect(document.root.keys, ['12.50']);
    });

    test('when a key is used twice by its text, then the document is unreadable at the second', () {
      // When
      final result = readDocument('api.yaml', text: 'responses:\n  200: a\n  "200": b\n');

      // Then
      expect(
        result,
        isA<DocumentResultUnreadable>()
            .having((it) => (it.location.line, it.location.column), 'position', (3, 3))
            .having((it) => it.message, 'message', 'The key 200 is used twice'),
      );
    });

    test('when a key is a status code under responses of OpenAPI, then it is read as its text', () {
      // When
      final document = readText('responses:\n  200: ok\n', 'api.yaml');

      // Then
      expect(document.at('/responses/200'), 'ok');
    });

    test('when a key is not a string, then it is read as its text, at its position', () {
      // When
      final document = readText('1e3: a\n0x1F: b\n1.10: c\n!!int 7: d\n~: e\n"q": f\n', 'doc.yaml');

      // Then
      expect(document.root, {'1e3': 'a', '0x1F': 'b', '1.10': 'c', '7': 'd', '~': 'e', 'q': 'f'});
      expect(position(document, '/1.10'), ('doc.yaml', 3, 1));
    });
  });

  group('given a text that is not one mapping', () {
    test('when it is a list, a null or a single value, then it is unreadable and says what it found', () {
      for (final (text, found) in [('- a\n', 'a list'), ('null\n', 'null'), ('just text\n', 'a single value')]) {
        // When
        final result = readDocument('doc.yaml', text: text);

        // Then
        expect(
          result,
          isA<DocumentResultUnreadable>().having((it) => it.message, 'message', contains(found)),
          reason: text,
        );
      }
    });

    test('when it holds more than one document, then it is unreadable', () {
      // When
      final result = readDocument('doc.yaml', text: 'a: 1\n---\nb: 2\n');

      // Then
      expect(result, isA<DocumentResultUnreadable>());
    });

    test('when it uses a key twice, then it is unreadable', () {
      // When
      final result = readDocument('doc.yaml', text: 'a: 1\na: 2\n');

      // Then
      expect(result, isA<DocumentResultUnreadable>());
    });
  });

  group('given a bundled document', () {
    test('when an element is located, then it is in the file it was read from', () {
      // Given
      final document = LocatedDocument.bundled(
        file: 'root.yaml',
        root: const JsonObject({
          'types': {
            'A': {'kind': 'value'},
          },
        }),
        positions: const {'': ('root.yaml', 1, 1), '/types': ('types.yaml', 1, 1), '/types/A': ('types.yaml', 2, 3)},
      );

      // When
      final exact = document.locate('/types/A');
      final below = document.locate('/types/A/kind');
      final elsewhere = document.locate('/shapes');

      // Then
      expect((exact.file, exact.line, exact.column), ('types.yaml', 2, 3));
      expect((below.file, below.line, below.pointer), ('types.yaml', 2, '/types/A/kind'));
      expect((elsewhere.file, elsewhere.line), ('root.yaml', 1));
    });

    test('when it has no positions, then a pointer is located in its file without a line', () {
      // Given
      final document = LocatedDocument.bundled(file: 'root.yaml', root: const JsonObject({}), positions: const {});

      // When
      final empty = document.locate('/x');

      // Then
      expect((empty.file, empty.line, empty.pointer), ('root.yaml', null, '/x'));
    });
  });

  group('given a JSON pointer into maps and lists', () {
    final root = {
      'a': [
        {'b': 1},
        'c',
      ],
      'x/y': {'~': true},
    };

    test('when elementAt follows it to an element that exists, then it gives that element', () {
      for (final (pointer, expected) in <(String, Object)>[
        ('', root),
        ('/a/0/b', 1),
        ('/a/1', 'c'),
        ('/x~1y/~0', true),
      ]) {
        // When
        final element = elementAt(root, pointer);

        // Then
        expect(element, expected, reason: pointer);
      }
    });

    test('when elementAt follows it to anything that does not exist, then it gives null', () {
      // An array index is 0 or digits without a leading zero (RFC 6901).
      for (final pointer in [
        'a',
        '/missing',
        '/a/2',
        '/a/-1',
        '/a/first',
        '/a/1/deeper',
        '/a/01',
        '/a/+1',
        '/a/0x1',
        '/a/ 1',
        '/a/99999999999999999999',
        '/x~1y/~',
        '/x~2y',
      ]) {
        // When
        final element = elementAt(root, pointer);

        // Then
        expect(element, isNull, reason: pointer);
      }
    });
  });

  group('given the JSON value helpers', () {
    test('when a value is of another type, then they give an empty value', () {
      // When
      final map = asMap([1]);

      // Then
      expect(map, isEmpty);

      // When
      final list = asList({'a': 1});

      // Then
      expect(list, isEmpty);

      // When
      final string = asString(1);

      // Then
      expect(string, isNull);
    });

    test('when a value is of their type, then they give that value', () {
      // When
      final map = asMap({'a': 1});

      // Then
      expect(map, {'a': 1});

      // When
      final list = asList([1]);

      // Then
      expect(list, [1]);

      // When
      final string = asString('a');

      // Then
      expect(string, 'a');
    });
  });

  group('given a location', () {
    test('when it is printed, then it prints the file name, the position when known, and the pointer', () {
      // When
      final full = const Location(file: '/a/b/contract.yaml', line: 3, column: 7, pointer: '/types/A').toString();
      final line = const Location(file: 'c.yaml', line: 2).toString();
      final file = const Location(file: 'c.yaml').toString();

      // Then
      expect(full, 'contract.yaml:3:7 #/types/A');
      expect(line, 'c.yaml:2');
      expect(file, 'c.yaml');
    });

    test('when it is compared with one of the same file, position and pointer, then it is equal', () {
      // Given
      const location = Location(file: 'c.yaml', line: 2, column: 3, pointer: '/a');

      // When
      final same = Location(file: 'c.yaml', line: 2, column: 3, pointer: '/a'.toString());

      // Then
      expect(location, same);
      expect(location.hashCode, Location(file: 'c.yaml', line: 2, column: 3, pointer: '/a'.toString()).hashCode);
    });

    test('when it is compared with one of another file, position or pointer, then it is not equal', () {
      // Given
      const location = Location(file: 'c.yaml', line: 2, column: 3, pointer: '/a');

      for (final other in [
        const Location(file: 'd.yaml', line: 2, column: 3, pointer: '/a'),
        const Location(file: 'c.yaml', line: 9, column: 3, pointer: '/a'),
        const Location(file: 'c.yaml', line: 2, column: 9, pointer: '/a'),
        const Location(file: 'c.yaml', line: 2, column: 3, pointer: '/b'),
      ]) {
        // When, then
        expect(location, isNot(other));
      }
    });

    test('when its file is a Windows path, then it prints the file name', () {
      // When
      final printed = const Location(file: r'C:\contracts\shipment.rialto.yaml', line: 1).toString();

      // Then
      expect(printed, 'shipment.rialto.yaml:1');
    }, testOn: 'windows');
  });
}
