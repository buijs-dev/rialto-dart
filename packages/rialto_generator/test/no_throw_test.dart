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

import 'dart:convert';
import 'dart:io';

import 'package:rialto_generator/rialto_generator.dart';
import 'package:rialto_generator/src/json/json_values.dart';
import 'package:test/test.dart';

import 'documents.dart';

/// Values of every JSON type and of none, for a key that expects another: a generator reads them without an error.
final hostile = <Object?>[
  null,
  1,
  -1,
  BigInt.parse('123456789012345678901234567890'),
  1.5,
  1e300,
  double.infinity,
  double.nan,
  const DecimalNumber('12.50'),
  '',
  'x',
  'list<Thing>',
  true,
  const <Object?>[],
  const [1, 'x'],
  const <String, Object?>{},
  const {1: 'x'},
  const {'type': 1, 'by': 2, 'field': 3, 'direction': 4},
];

/// Reads [value] through, so that a lazy view fails here and not later in a generator.
void touch(Object? value) {
  if (value is Map) {
    value.forEach((key, value) => touch(value));
  } else if (value is Iterable) {
    value.forEach(touch);
  }
}

/// Reading a contract and its documents without throwing, whatever a key holds, and maxItems however it is written.
void main() {
  group('given values of every JSON type, and of none, where a contract expects another', () {
    test('when the sections of a contract are read, then none throws', () {
      for (final value in hostile) {
        for (final json in [
          {for (final key in _sections) key: value},
          {'info': value},
          {
            'info': {'version': value},
          },
        ]) {
          // Given
          final contract = Contract(JsonObject(json));

          for (final read in <Object? Function()>[
            () => contract.rialto,
            () => contract.version,
            () => contract.info,
            () => contract.sources,
            () => contract.types,
            () => contract.shapes,
            () => contract.operations,
            () => contract.events,
            () => contract.streams,
            () => contract.subscriptions,
            () => contract.storage,
            () => contract.views,
            () => contract.navigation,
            () => contract.errors,
            () => contract.auth,
            () => contract.mappings,
          ]) {
            // When
            void reading() => touch(read());

            // Then
            expect(reading, returnsNormally, reason: '$json');
          }
        }
      }
    });

    test('when an operation, an event or a tiebreaker is read, then it reads as one or as malformed', () {
      // Given
      final values = [
        ...hostile,
        for (final value in hostile) ...[_operation(value), _event(value), _tiebreaker(value)],
      ];

      for (final value in values) {
        // When
        final operation = OperationDeclaration.read('op', value);
        final event = EventDeclaration.read('Event', value);
        final tiebreaker = TiebreakerDeclaration.read('/tiebreaker', value);

        // Then
        expect(operation, isA<OperationDeclaration>(), reason: '$value');
        expect(event, isA<EventDeclaration>(), reason: '$value');
        expect(tiebreaker, isA<TiebreakerDeclaration>(), reason: '$value');
      }
    });

    test('when the properties of types and shapes, and property paths, are read, then none throws', () {
      // Given
      final cases = hostile.expand((value) => _typeSections(value).expand((types) => _namesIn(types, value)));

      for (final (:types, :contractTypes, :name) in cases) {
        // When
        void readingProperties() => touch(contractTypes.propertiesOf(name));

        // Then
        expect(readingProperties, returnsNormally, reason: '$types');

        for (final path in ['a', 'a.b', 'b.c', '', '.', 'a..b']) {
          // When
          void resolving() => contractTypes.resolvePath(name, path);

          // Then
          expect(resolving, returnsNormally, reason: '$types $path');
        }
      }
    });

    test('when a type, a property, a shape or a mapping holds it under each key it may have, then none throws', () {
      for (final value in hostile) {
        // Given
        final contract = Contract(
          JsonObject({
            'types': {
              'E': {..._keys(_typeKeys, value), 'kind': 'entity'},
              'V': {..._keys(_typeKeys, value), 'kind': 'value'},
              'N': {..._keys(_typeKeys, value), 'kind': 'enum'},
              'P': {
                'kind': 'value',
                'properties': {'p': _keys(_propertyKeys, value), 'q': _keys(_propertyKeys, value)..['type'] = 'string'},
              },
            },
            'shapes': {
              'S': {
                ..._keys(_shapeKeys, value),
                'properties': {'p': _keys(_shapePropertyKeys, value)},
              },
            },
            'mappings': [
              value,
              _keys(_mappingKeys, value),
              {
                ..._keys(_mappingKeys, value),
                'properties': {'p': _keys(_propertyMappingKeys, value)},
              },
              {
                'properties': {
                  'p': {
                    'source': _keys(['identity', 'command'], value),
                    'converter': _keys(['toTarget', 'toSource', 'nulls', 'scope'], value),
                  },
                },
              },
            ],
          }),
        );

        // When
        void reading() => touch([contract.types, contract.shapes, contract.mappings, contract.faults]);

        // Then
        expect(reading, returnsNormally, reason: '$value');
      }
    });

    test('when a malformed type expression is parsed, then it does not throw', () {
      for (final text in ['', '?', '<>', 'list<', 'map<,>', 'map<string,>', 'decimal(,)', 'decimal(99999999999,1)']) {
        // When
        void parsing() => TypeExpression.parse(text);

        // Then
        expect(parsing, returnsNormally, reason: text);
      }
    });

    test('when an element of the sources is looked up by a malformed or missing reference, then it does not throw', () {
      // Given
      final document = readText('a: [1]\n', 'api.yaml');
      final sources = Sources({'api': LoadedSourceDocument(name: 'api', document: document)});

      for (final reference in ['', '#', 'api', 'api#', 'api#a', 'api#/a/9', 'missing#/a', '#/a']) {
        // When
        void lookingUp() => sources.element(reference);

        // Then
        expect(lookingUp, returnsNormally, reason: reference);
      }
    });
  });

  group('given maxItems on an operation with an output list<Thing>', () {
    /// The operation with an output `list<Thing>` and [maxItems].
    OperationDeclaration read(Object? maxItems) =>
        OperationDeclaration.read('op', {'output': 'list<Thing>', 'maxItems': maxItems});

    test('when it is a whole number that fits an int, however it is written, then it is read as that int', () {
      for (final value in [50, 50.0, const DecimalNumber('50.0'), const DecimalNumber('5e1')]) {
        // When
        final operation = read(value);

        // Then
        expect(((operation as Operation).output as OperationOutputList).maxItems, 50, reason: '$value');
      }
    });

    test('when it is decoded from JSON as 50.0, then it is read as the int 50', () {
      // Given
      final json = jsonDecode('{"output": "list<Thing>", "maxItems": 50.0}');

      // When
      final operation = OperationDeclaration.read('op', json);

      // Then
      expect(((operation as Operation).output as OperationOutputList).maxItems, 50);
    });

    test('when it is a fraction, beyond an int or no number at all, then the operation is malformed', () {
      // Given
      final values = [
        const DecimalNumber('1e9223372036854775807'),
        const DecimalNumber('1.5e-9223372036854775808'),
        const DecimalNumber('1e99999999999999999999'),
        50.7,
        const DecimalNumber('50.7'),
        1e300,
        -1e300,
        9223372036854775808.0,
        double.infinity,
        double.nan,
        BigInt.parse('123456789012345678901234567890'),
        '50',
        true,
      ];

      for (final value in values) {
        // When
        final operation = read(value);

        // Then
        expect(operation, isA<OperationDeclarationMalformed>(), reason: '$value');
      }
    });
  });

  group('given the rialto and version of a contract', () {
    test('when the contract does not have them, then they are null', () {
      // Given
      final contract = Contract(JsonObject({}));

      // When
      final read = (contract.rialto, contract.version);

      // Then
      expect(read, (null, null));
    });

    test('when they are no strings, then they are null', () {
      // Given
      final wrong = Contract(
        JsonObject({
          'rialto': 1,
          'info': {'version': true},
        }),
      );

      // When
      final read = (wrong.rialto, wrong.version);

      // Then
      expect(read, (null, null));
    });
  });

  group('given a map read as a JSON object', () {
    test('when its keys are not strings, then it is read with its keys as text', () {
      // When
      final map = asMap({1: 'a', null: 'b'});

      // Then
      expect(map, {'1': 'a', 'null': 'b'});
    });

    test('when its keys are strings, then it is the same map', () {
      // Given
      final map = <String, Object?>{'a': 1};

      // When
      final read = asMap(map);

      // Then
      expect(identical(read, map), isTrue);
    });
  });

  test('given a number tagged or anchored in YAML, when it is a block scalar or quoted, then it is exact', () {
    // Given
    const texts = [
      'a: !!float |\n  12.50\n',
      'a: !!float >-\n  12.50\n',
      'a: !!float "12.50"\n',
      'a: !!float # a comment\n  12.50\n',
      'a: &anchor # a comment\n  12.50\n',
      'a: &anchor !!float # one\n  # two\n  "12.50"\n',
    ];

    for (final text in texts) {
      // When
      final number = readText(text, 'doc.yaml').at('/a');

      // Then
      expect(number, const DecimalNumber('12.50'), reason: text);
    }
  });

  group('given a document read without throwing', () {
    late Directory work;

    setUp(() => work = Directory.systemTemp.createTempSync('rialto-read'));
    tearDown(() => work.deleteSync(recursive: true));

    test('when its file can be read, then it gives the document', () {
      // Given
      final path = (File('${work.path}/doc.yaml')..writeAsStringSync('a: 1\n')).path;

      // When
      final read = readDocument(path);

      // Then
      expect(read, isA<DocumentResultRead>().having((it) => it.document.at('/a'), 'a', 1));
    });

    test('when its text is empty, then it gives a document', () {
      // When
      final read = readDocument('empty.yaml', text: '');

      // Then
      expect(read, isA<DocumentResultRead>());
    });

    test('when its file is missing, then it gives where and why', () {
      // When
      final missing = readDocument('${work.path}/missing.yaml') as DocumentResultUnreadable;

      // Then
      expect((missing.location.file, missing.location.line), ('${work.path}/missing.yaml', null));
      expect(missing.message, isNotEmpty);
    });

    test('when its file is not UTF-8, then it is unreadable', () {
      // Given
      final binary = (File('${work.path}/binary.yaml')..writeAsBytesSync([0xff, 0xfe, 0x00])).path;

      // When
      final read = readDocument(binary);

      // Then
      expect(read, isA<DocumentResultUnreadable>());
    });

    test('when its text is no YAML or no mapping, then it gives where and why', () {
      // Given
      final cases = [
        ('a: 1\nb: [\n', 3),
        ('a: 1\na: 2\n', 2),
        ('a: 1\n---\nb: 2\n', 2),
        ('a: !!float 1_000.5\n', 1),
        ('- a\n', 1),
        ('\n\n- a\n', 3),
        ('just text\n', 1),
        // package:yaml fails on these with an error of its own.
        ('a: !!float 1\n', null),
        ('a: !!int ""\n', null),
      ];

      for (final (text, line) in cases) {
        // When
        final read = readDocument('doc.yaml', text: text);

        // Then
        expect(read, isA<DocumentResultUnreadable>(), reason: text);
        final unreadable = read as DocumentResultUnreadable;
        expect((unreadable.location.file, unreadable.location.line), ('doc.yaml', line), reason: text);
        expect(unreadable.toString(), startsWith(line == null ? 'doc.yaml: ' : 'doc.yaml:$line:'), reason: text);
      }
    });
  });
}

const _sections = [
  'rialto',
  'sources',
  'types',
  'shapes',
  'operations',
  'events',
  'streams',
  'subscriptions',
  'storage',
  'views',
  'navigation',
  'errors',
  'auth',
  'mappings',
];

/// An operation with [value] under each key the model reads.
Map<String, Object?> _operation(Object? value) => {
  for (final key in [
    'rest',
    'input',
    'output',
    'maxItems',
    'parameters',
    'subject',
    'transition',
    'errors',
    'emits',
    'handler',
  ])
    key: value,
};

/// An event with [value] under each key the model reads.
Map<String, Object?> _event(Object? value) => {
  for (final key in ['type', 'source', 'subject', 'data', 'channel', 'mode']) key: value,
};

/// A tiebreaker with [value] under each key the model reads.
Map<String, Object?> _tiebreaker(Object? value) => {'field': value, 'direction': value};

/// The types sections to read the properties of, each with [value] where a type, a property, a source or a list is
/// expected.
List<Map<String, Object?>> _typeSections(Object? value) => [
  {'A': value},
  for (final kind in ['entity', 'value', 'union', 'projection', 'enum', value])
    {
      'A': {'kind': kind, 'properties': value, 'identity': value, 'variants': value, 'source': value},
      'B': {
        'kind': kind,
        'properties': {
          'a': {'type': value},
          'b': value,
        },
        'identity': ['a'],
        'variants': {'x': 'A', 'y': 'B'},
        'source': 'A',
      },
    },
];

/// Each name to read in the contract types of [types], with shapes whose source and properties are [value].
List<({Map<String, Object?> types, ContractTypes contractTypes, String name})> _namesIn(
  Map<String, Object?> types,
  Object? value,
) {
  final contractTypes = ContractTypes(
    Contract(
      JsonObject({
        'types': types,
        'shapes': {
          'S': {'source': value, 'properties': value},
          'T': {'source': 'B', 'properties': value},
        },
      }),
    ),
  );

  return [
    for (final name in ['A', 'B', 'S', 'T', 'missing']) (types: types, contractTypes: contractTypes, name: name),
  ];
}

/// [value] under each of [keys].
Map<String, Object?> _keys(List<String> keys, Object? value) => {for (final key in keys) key: value};

const _constraintKeys = [
  'minLength',
  'maxLength',
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
  'minItems',
  'maxItems',
  'uniqueItems',
  'pattern',
  'format',
];

const _typeKeys = [
  'identity',
  'properties',
  'aggregateRoot',
  'invariant',
  'wraps',
  'members',
  'extensible',
  'description',
];

const _propertyKeys = [
  'type',
  'nullable',
  'relation',
  'default',
  'immutable',
  'requiredWhen',
  'absentWhen',
  'minimumOf',
  'maximumOf',
  ..._constraintKeys,
  'maxSize',
  'mediaTypes',
  'description',
];

const _shapeKeys = ['source', 'partial', 'command', 'strategy', 'description'];

const _shapePropertyKeys = ['role', 'provider', 'via', 'as', 'shape', ..._constraintKeys];

const _mappingKeys = ['source', 'target', 'direction', 'properties', 'ignore', 'variants'];

const _propertyMappingKeys = [
  'source',
  'converter',
  'custom',
  'version',
  'presence',
  'members',
  'fallback',
  'unknown',
  'onDuplicate',
];
