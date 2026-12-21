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

/// The edges of reading a document: keys that are no plain strings, line endings, empty keys and values, pointers to
/// unusual elements, the typed reads of a JSON object, and type expressions at the bounds of their format.
void main() {
  group('given a mapping whose keys are no plain strings', () {
    test('when a key is a boolean, a null or a number, then it is read as its text', () {
      // Given
      const text = 'true: a\nFalse: b\nnull: c\n-1: d\n0o17: e\n.inf: f\n';

      // When
      final document = readText(text, 'doc.yaml');

      // Then
      expect(document.root.keys, ['true', 'False', 'null', '-1', '0o17', '.inf']);
    });

    test('when a key is a list or a map, then it is read as its text, at the position of the key', () {
      // When
      final document = readText('? [a, b]\n: x\n? {c: 1}\n: y\n', 'doc.yaml');

      // Then
      expect(document.root, {'[a, b]': 'x', '{c: 1}': 'y'});
      expect((document.locate('/[a, b]').line, document.locate('/[a, b]').column), (1, 3));
    });

    test('when a key is empty, then it is read, and the pointer / reaches it', () {
      // When
      final document = readText('"": empty\n', 'doc.yaml');

      // Then
      expect(document.at('/'), 'empty');
      expect(document.locate('/').line, 1);
    });

    test('when a key holds a / or a ~, then the pointer reaches it escaped and not unescaped', () {
      // When
      final document = readText('"a/b": 1\n"~": 2\n"~1": 3\n', 'doc.yaml');

      // Then
      expect((document.at('/a~1b'), document.at('/~0'), document.at('/~01')), (1, 2, 3));
      expect(document.at('/a/b'), isNull);
      expect((document.locate('/~0').line, document.locate('/~01').line), (2, 3));
    });
  });

  group('given the text of a document', () {
    test('when its lines end in CRLF, then the values and the lines are those of LF', () {
      // When
      final document = readText('a: 1\r\nb:\r\n  c: 2.5\r\n', 'doc.yaml');

      // Then
      expect(document.root, {
        'a': 1,
        'b': {'c': const DecimalNumber('2.5')},
      });
      expect((document.locate('/b/c').line, document.locate('/b/c').column), (3, 3));
    });

    test('when a key has no value, then it holds null, and a pointer below it gives null', () {
      // When
      final document = readText('a:\nb: ~\n', 'doc.yaml');

      // Then
      expect(document.root, {'a': null, 'b': null});
      expect(document.root.containsKey('a'), isTrue);
      expect(document.at('/a/x'), isNull);
    });

    test('when it holds only whitespace, comments or a document end, then it is an empty mapping', () {
      for (final text in ['\n', '   \n\n', '# only a comment\n\n', '...\n']) {
        // When
        final result = readDocument('doc.yaml', text: text);

        // Then
        expect(result, isA<DocumentResultRead>().having((it) => it.document.root, 'root', isEmpty), reason: text);
      }
    });

    test('when it is a JSON array or a JSON string, then it is no mapping and unreadable', () {
      for (final (text, found) in [('[1, 2]', 'a list'), ('"x"', 'a single value'), ('12.5', 'a single value')]) {
        // When
        final result = readDocument('doc.json', text: text);

        // Then
        expect(
          result,
          isA<DocumentResultUnreadable>().having(
            (it) => it.message,
            'message',
            'The document is not a mapping but $found',
          ),
          reason: text,
        );
      }
    });

    test('when a key is used twice by its text deep inside, then the document is unreadable at the second', () {
      // When
      final result = readDocument('doc.yaml', text: 'a:\n  b:\n    200: x\n    "200": y\n');

      // Then
      expect(
        result,
        isA<DocumentResultUnreadable>()
            .having((it) => (it.location.line, it.location.column), 'position', (4, 5))
            .having((it) => it.message, 'message', 'The key 200 is used twice'),
      );
    });
  });

  group('given a pointer into a list of a document', () {
    final document = readText('a: [x, [y, z]]\n', 'doc.yaml');

    test('when it names a nested index, then it gives that element', () {
      // When
      final element = document.at('/a/1/0');

      // Then
      expect(element, 'y');
    });

    test('when it names the index after the last, or the - of RFC 6901, then it gives null', () {
      for (final pointer in ['/a/2', '/a/-', '/a/1/2']) {
        // When
        final element = document.at(pointer);

        // Then
        expect(element, isNull, reason: pointer);
      }
    });

    test('when it is located beyond the last index, then it is at the position of the list', () {
      // When
      final location = document.locate('/a/9');

      // Then
      expect((location.line, location.column, location.pointer), (1, 1, '/a/9'));
    });
  });

  group('given a JSON object', () {
    const json = JsonObject({
      'text': 'a',
      'number': 1,
      'object': {'b': 2},
      'list': [3],
      'keys': {1: 'one'},
      'none': null,
    });

    test('when a key holds the form asked for, then it gives that value', () {
      // When
      final string = json.string('text');

      // Then
      expect(string, 'a');

      // When
      final object = json.object('object');

      // Then
      expect(object, {'b': 2});

      // When
      final list = json.list('list');

      // Then
      expect(list, [3]);
    });

    test('when a key holds another form, null or nothing, then it gives null or empty and does not throw', () {
      for (final key in ['number', 'object', 'list', 'none', 'missing']) {
        // When
        final string = json.string(key);

        // Then
        expect(string, isNull, reason: key);

        // When
        final list = json.list(key);

        // Then
        expect(list, key == 'list' ? [3] : isEmpty, reason: key);

        // When
        final object = json.object(key);

        // Then
        expect(object, key == 'object' ? isNotEmpty : isEmpty, reason: key);
      }
    });

    test('when an object has keys that are no strings, then they are read as their text', () {
      // When
      final object = json.object('keys');

      // Then
      expect(object, {'1': 'one'});
      expect(object.string('1'), 'one');
    });
  });

  group('given a location', () {
    test('when it has a line without a column, then it prints only the line', () {
      // When
      final printed = const Location(file: 'dir/c.yaml', line: 4, pointer: '/a').toString();

      // Then
      expect(printed, 'c.yaml:4 #/a');
    });

    test('when it has a pointer but no position, then it prints the file and the pointer', () {
      // When
      final printed = const Location(file: 'c.yaml', pointer: '/a').toString();

      // Then
      expect(printed, 'c.yaml #/a');
    });

    test('when it is compared with something that is no location, then it is not equal', () {
      // When, then
      expect(const Location(file: 'c.yaml'), isNot('c.yaml'));
    });
  });

  group('given a date or time type expression', () {
    test('K2.12: a local time of day is a localTime, named like localDateTime, and time is no type', () {
      for (final (text, expected) in [
        ('localTime', const TypeExpressionScalar(name: 'localTime')),
        ('localDateTime', const TypeExpressionScalar(name: 'localDateTime')),
        ('time', null),
      ]) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, expected, reason: text);
      }
    });
  });

  group('given a decimal type expression', () {
    test('K2.12: a decimal precision is 1 to 38, and its scale 0 to its precision', () {
      for (final (text, expected) in [
        ('decimal(1,0)', const TypeExpressionScalar(name: 'decimal', precision: 1, scale: 0)),
        ('decimal(10,0)', const TypeExpressionScalar(name: 'decimal', precision: 10, scale: 0)),
        ('decimal(38,38)', const TypeExpressionScalar(name: 'decimal', precision: 38, scale: 38)),
        ('decimal', const TypeExpressionScalar(name: 'decimal')),
        ('decimal(0,0)', null),
        ('decimal(39,2)', null),
        ('decimal(2147483647,0)', null),
      ]) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, expected, reason: text);
      }
    });

    test('K2.12: a decimal precision or scale has no leading zero, and there is no decimal(p)', () {
      for (final text in ['decimal(010,2)', 'decimal(10,02)', 'decimal(00,0)', 'decimal(10)']) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, isNull, reason: text);
      }
    });

    test('when its scale equals its precision or is zero, then it parses', () {
      for (final (text, precision, scale) in [('decimal(1,1)', 1, 1), ('decimal(5,5)', 5, 5), ('decimal(5,0)', 5, 0)]) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(
          type,
          TypeExpressionScalar(name: 'decimal', precision: precision, scale: scale),
          reason: text,
        );
        expect('$type', text, reason: text);
      }
    });

    test('when it has a sign, a space, a fraction or no arguments, then it does not parse', () {
      for (final text in [
        'decimal(-1,0)',
        'decimal(+1,0)',
        'decimal(8, 2)',
        'decimal(8.5,2)',
        'decimal()',
        'decimal(8)',
      ]) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, isNull, reason: text);
      }
    });

    test('when it is the value of a map or a nullable element, then its comma does not split the map', () {
      // When
      final map = TypeExpression.parse('map<string, decimal(8,2)?>');
      final list = TypeExpression.parse('list<decimal(8,2)?>');

      // Then
      expect(
        map,
        const TypeExpressionMap(
          key: TypeExpressionScalar(name: 'string'),
          value: TypeExpressionScalar(name: 'decimal', precision: 8, scale: 2),
          nullableValues: true,
        ),
      );
      expect(list, const TypeExpressionList(TypeExpressionScalar(name: 'decimal', precision: 8, scale: 2), true));
      expect(('$map', '$list'), ('map<string, decimal(8,2)?>', 'list<decimal(8,2)?>'));
    });

    test('when it is the key of a map, then it does not parse, as a decimal is no key', () {
      // When
      final type = TypeExpression.parse('map<decimal(8,2), string>');

      // Then
      expect(type, isNull);
    });
  });

  group('given the key of a map type', () {
    test('when it is a scalar a key can be, or a named type, then it parses', () {
      for (final key in ['string', 'uuid', 'int32', 'int64', 'date', 'Size']) {
        // When
        final type = TypeExpression.parse('map<$key, Thing>');

        // Then
        expect(type, isA<TypeExpressionMap>(), reason: key);
      }
    });

    test('when it is another scalar or is nullable, then it does not parse', () {
      for (final key in ['float64', 'decimal', 'instant', 'bytes', 'binary', 'string?', 'Size?']) {
        // When
        final type = TypeExpression.parse('map<$key, Thing>');

        // Then
        expect(type, isNull, reason: key);
      }
    });
  });

  group('given a type expression in a form close to a valid one', () {
    test('when a collection is nullable, in another case or not closed, then it does not parse', () {
      for (final text in ['list<Thing>?', 'List<Thing>', 'LIST<Thing>', 'list<Thing', 'list<Thing>>', 'list(Thing)']) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, isNull, reason: text);
      }
    });

    test('when a named type is one letter, or has digits, then it parses; with another sign, then it does not', () {
      for (final text in ['T', 'Thing2']) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, TypeExpressionNamed(text), reason: text);
      }

      for (final text in ['Thing_2', 'Thing-2', '2Thing', 'Ünit', 'thing']) {
        // When
        final type = TypeExpression.parse(text);

        // Then
        expect(type, isNull, reason: text);
      }
    });

    test('when a map refers to named types, then names gives both, the key first', () {
      // When
      final names = TypeExpression.parse('map<Size, Thing?>')!.names();

      // Then
      expect(names, ['Size', 'Thing']);
    });
  });
}
