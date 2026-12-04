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

import 'dart:collection';

import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';

import 'documents.dart';

/// The typed access to a contract that a generator reads: type expressions, the contract, operations and types.
void main() {
  group('given a type expression', () {
    test(
      'when it is parsed, then it gives its form, with nullable elements and one space after the comma of a map',
      () {
        // Given
        const forms = <String, TypeExpression>{
          'int64': ScalarType(name: 'int64'),
          'Thing': NamedType('Thing'),
          'set<Thing?>': SetType(NamedType('Thing'), true),
          'list<decimal(8,3)>': ListType(ScalarType(name: 'decimal', precision: 8, scale: 3), false),
          'map<string,int32?>': MapType(
            key: ScalarType(name: 'string'),
            value: ScalarType(name: 'int32'),
            nullableValues: true,
          ),
          'map<uuid, Thing?>': MapType(
            key: ScalarType(name: 'uuid'),
            value: NamedType('Thing'),
            nullableValues: true,
          ),
          'decimal(10,2)': ScalarType(name: 'decimal', precision: 10, scale: 2),
          'list<string?>': ListType(ScalarType(name: 'string'), true),
        };

        for (final MapEntry(key: text, value: form) in forms.entries) {
          // When
          final parsed = TypeExpression.parse(text);

          // Then
          expect(parsed, form, reason: text);
        }
      },
    );

    test('when its names are asked, then it gives the named types it holds', () {
      // Given
      final names = <String, Object>{
        'map<Size, Thing>': ['Size', 'Thing'],
        'list<Thing>': ['Thing'],
        'set<Thing>': ['Thing'],
        'uuid': isEmpty,
      };

      for (final MapEntry(key: text, value: expected) in names.entries) {
        // When
        final named = TypeExpression.parse(text)!.names();

        // Then
        expect(named, expected, reason: text);
      }
    });

    test('when it is not in a form the format allows, then it is not parsed', () {
      for (final text in [
        'map<string>',
        'map<json, string>',
        'map<boolean, string>',
        'map<string, nope>',
        'set<nope>',
        'list<Thing??>',
        'list<>',
        'decimal(2,3)',
        'set<decimal(2,3)>',
        // More digits than K2.12 allows, or than an int holds.
        'decimal(99999999999,2)',
        'decimal(5,99999999999)',
        'decimal(99999999999999999999,2)',
        'string?',
        'shipment',
        'list<nope?>',
        // Collections do not nest (K2.1).
        'list<list<int32>>',
        'map<string, list<int32>>',
        // Written as is: no space around a type or inside it, except one after the comma of a map.
        ' string',
        'string ',
        'list< string>',
        'map<string ,string>',
        'map<string,  string>',
        '',
      ]) {
        // When
        final parsed = TypeExpression.parse(text);

        // Then
        expect(parsed, isNull, reason: text);
      }
    });

    test('when two are compared, then they equal by value', () {
      // Given
      // Built at run time, so that two equal expressions are two instances.
      List<TypeExpression> build(String name) => [
        ScalarType(name: 'decimal', precision: 8, scale: 3),
        NamedType(name),
        ListType(NamedType(name), false),
        SetType(NamedType(name), false),
        MapType(
          key: ScalarType(name: 'string'),
          value: NamedType(name),
          nullableValues: false,
        ),
      ];
      final expressions = build('Thing');
      final same = build('Thing');

      for (var i = 0; i < expressions.length; i++) {
        final expression = expressions[i];
        final counterpart = same[i];

        // When
        final sameInstance = identical(expression, counterpart);

        // Then
        expect(sameInstance, isFalse, reason: '$expression');

        // When, then
        expect(counterpart, expression, reason: '$expression');

        // When
        final hashCode = expression.hashCode;

        // Then
        expect(hashCode, counterpart.hashCode, reason: '$expression');

        // When
        final equals = same.where((it) => it == expression);

        // Then
        // Equal to its counterpart only: not to another form of the same name.
        expect(equals, [counterpart], reason: '$expression');
      }

      // When
      final others = build('Other').skip(1);

      // Then
      expect(others, everyElement(isNot(anyOf(expressions))));

      // Given
      const different = <(TypeExpression, TypeExpression)>[
        (ScalarType(name: 'decimal', precision: 8, scale: 2), ScalarType(name: 'decimal', precision: 8, scale: 3)),
        (ListType(NamedType('Thing'), true), ListType(NamedType('Thing'), false)),
        (SetType(NamedType('Thing'), true), ListType(NamedType('Thing'), true)),
      ];

      for (final (expression, other) in different) {
        // When, then
        expect(other, isNot(expression), reason: '$expression and $other');
      }
    });

    test('when it is printed, then it reads as written in a contract', () {
      for (final text in [
        'int64',
        'decimal(8,3)',
        'Thing',
        'list<string?>',
        'set<Thing>',
        'map<string, Thing?>',
        'map<Size, decimal(10,2)>',
      ]) {
        // When
        final printed = TypeExpression.parse(text).toString();

        // Then
        expect(printed, text);
      }
    });
  });

  group('given a contract', () {
    final contract = Contract(
      JsonObject({
        'rialto': '1.0.0',
        'info': {'name': 'shipment', 'version': '2.1.0'},
        'sources': {
          'api': {'kind': 'openapi'},
        },
        'types': {
          'Thing': {'kind': 'value'},
        },
        'mappings': [
          {'source': 'Thing', 'target': 'api#/x', 'direction': 'toTarget'},
        ],
      }),
    );

    test('when it is read, then it gives its format version, its info and its own version', () {
      // When
      final rialto = contract.rialto;

      // Then
      expect(rialto, '1.0.0');

      // When
      final name = contract.info['name'];

      // Then
      expect(name, 'shipment');

      // When
      final version = contract.version;

      // Then
      expect(version, '2.1.0');
    });

    test('when a section is asked by name, then it gives that section', () {
      // When
      final sources = contract.sources;

      // Then
      expect(sources.keys, ['api']);

      // When
      final types = contract.types;

      // Then
      expect(types.keys, ['Thing']);

      // When
      final mappings = contract.mappings;

      // Then
      expect((mappings.single as Mapping).target, 'api#/x');
    });

    test('when a section it does not have is asked, then it gives an empty one', () {
      // Given
      final sections = <String, Object Function()>{
        'shapes': () => contract.shapes,
        'operations': () => contract.operations,
        'events': () => contract.events,
        'streams': () => contract.streams,
        'subscriptions': () => contract.subscriptions,
        'storage': () => contract.storage,
        'views': () => contract.views,
        'navigation': () => contract.navigation,
        'errors': () => contract.errors,
        'auth': () => contract.auth,
      };

      for (final MapEntry(key: name, value: read) in sections.entries) {
        // When
        final section = read();

        // Then
        expect(section, isEmpty, reason: name);
      }
    });

    test('when a contract has no mappings at all, then it gives an empty list', () {
      // When, then
      expect(Contract(JsonObject({})).mappings, isEmpty);
    });

    test('when a section and a declaration hold a key twice by its text, then each reports it once, alike', () {
      // Given
      final contract = Contract(
        JsonObject({
          'shapes': <Object?, Object?>{
            1: {'source': 'T', 'properties': <String, Object?>{}},
            '1': {
              'source': 'T',
              'properties': <Object?, Object?>{
                2: {'role': 'caller'},
                '2': {'role': 'caller'},
              },
            },
          },
          'mappings': [
            {
              'source': 'A',
              'target': 'B',
              'direction': 'both',
              'variants': <Object?, Object?>{3: 'x', '3': 'y'},
            },
          ],
        }),
      );

      // When
      final faults = contract.faults;

      // Then
      expect(faults, [
        const ContractFault('/shapes', 'has a key twice by its text'),
        const ContractFault('/shapes/1/properties', 'has a key twice by its text'),
        // Each entry is read, also the one the other hides: its name is no member name either.
        const ContractFault('/shapes/1/properties/2', 'is no member name: 2'),
        const ContractFault('/shapes/1/properties/2', 'is no member name: 2'),
        const ContractFault('/mappings/0/variants', 'has a key twice by its text'),
      ]);
    });
  });

  group('given an operation', () {
    /// The operation [json] holds, read as the operation `op` of a contract.
    OperationDeclaration read(Map<String, Object?> json) => OperationDeclaration.read('op', json);

    test('when it has every core key, then each is read typed', () {
      // When
      final operation =
          read({
                'rest': {'api': 'api#/paths/~1things/get', 'internal': 'internal#/paths/~1things/get'},
                'input': 'ThingQuery',
                'output': 'list<Thing>',
                'maxItems': 50,
                'parameters': {'id': 'id'},
                'subject': {'type': 'User', 'by': 'actor'},
                'transition': 'Thing.close',
                'errors': ['notFound'],
                'emits': ['ThingClosed'],
                'handler': 'authored',
                'lifecycle': 'update',
              })
              as Operation;

      // Then
      expect(operation.rest, {'api': 'api#/paths/~1things/get', 'internal': 'internal#/paths/~1things/get'});
      expect(operation.input, 'ThingQuery');
      expect(operation.output, const ListOutput('Thing', maxItems: 50));
      expect(operation.parameters, {'id': 'id'});
      expect(operation.subject, const Subject('User', byActor: true));
      expect(operation.transition, const RuleTransition('Thing', 'close'));
      expect(operation.errors, ['notFound']);
      expect(operation.emits, ['ThingClosed']);
      expect(operation.authoredHandler, isTrue);
      // A key of a profile is not read yet, and is in json.
      expect(operation.json['lifecycle'], 'update');
    });

    test('when it leaves out the keys it may leave out, then they are absent or empty', () {
      // When
      final operation = read({}) as Operation;

      // Then
      expect((operation.input, operation.output, operation.subject, operation.transition), (null, null, null, null));
      expect([operation.rest, operation.parameters, operation.errors, operation.emits], everyElement(isEmpty));
      expect(operation.authoredHandler, isFalse);
    });

    test('when rest, output, subject and transition are in their other forms, then each is read typed', () {
      // When
      final operation =
          read({
                'rest': 'api#/paths/~1things~1{id}/get',
                'output': 'Thing',
                'subject': 'Thing',
                'transition': {
                  'select': '/outcome',
                  'rules': {'won': 'Thing.win', 'lost': 'Thing.lose'},
                },
              })
              as Operation;

      // Then
      expect(operation.rest, {'api': 'api#/paths/~1things~1{id}/get'});
      expect(operation.output, const TypeOutput('Thing'));
      expect(operation.subject, const Subject('Thing'));
      final select = operation.transition as SelectTransition;
      expect(select.select, '/outcome');
      expect(select.rules, {
        'won': const RuleTransition('Thing', 'win'),
        'lost': const RuleTransition('Thing', 'lose'),
      });
    });

    test('when the output is a list without maxItems, then it is a list output without maxItems', () {
      // When
      final operation = read({'output': 'list<Thing>'}) as Operation;

      // Then
      expect(operation.output, const ListOutput('Thing'));
    });

    test('when maxItems is a BigInt that fits an int, from a map made in Dart, then it is read', () {
      // When
      final operation = OperationDeclaration.read('op', {'output': 'list<Thing>', 'maxItems': BigInt.from(50)});

      // Then
      expect(((operation as Operation).output as ListOutput).maxItems, 50);
    });

    test('when maxItems is a BigInt beyond an int, then the operation is malformed', () {
      // When
      final beyond = OperationDeclaration.read('op', {'output': 'list<Thing>', 'maxItems': BigInt.two.pow(64)});

      // Then
      expect((beyond as MalformedOperation).faults, [
        const ContractFault('/operations/op/maxItems', 'is no whole number from 1 to 2147483647'),
      ]);
    });

    test('when maxItems is an integer written with a fraction or an exponent, then it is read', () {
      for (final written in ['50', '50.0', '5e1']) {
        // Given
        final document = readText('operation: {output: list<Thing>, maxItems: $written}\n', 'doc.yaml');

        // When
        final operation = OperationDeclaration.read('op', document.at('/operation')) as Operation;

        // Then
        expect((operation.output as ListOutput).maxItems, 50, reason: written);
      }
    });

    test('when the output is not in its form, then maxItems is checked too', () {
      // When
      final operation = OperationDeclaration.read('op', {'output': 'bad', 'maxItems': 'bad'}) as MalformedOperation;

      // Then
      expect(operation.faults, [
        const ContractFault('/operations/op/output', 'is no type, shape or list<T>: bad'),
        const ContractFault('/operations/op/maxItems', 'is no whole number from 1 to 2147483647'),
        const ContractFault('/operations/op/maxItems', 'is only for an output list<T>'),
      ]);
    });

    test('when the output is a scalar, then maxItems does not belong to it, as it is no list either', () {
      // When
      final scalar = OperationDeclaration.read('op', {'output': 'string', 'maxItems': 5}) as MalformedOperation;

      // Then
      expect(scalar.faults.last, const ContractFault('/operations/op/maxItems', 'is only for an output list<T>'));
    });

    test('when two select transitions are compared, then they equal by value', () {
      // Given
      SelectTransition read() =>
          (OperationDeclaration.read('op', {
                        'transition': {
                          'select': '/state',
                          'rules': {'open': 'Thing.open', 'close': 'Thing.close'},
                        },
                      })
                      as Operation)
                  .transition!
              as SelectTransition;

      // When, then
      expect(read(), read());

      // When
      final hashCode = read().hashCode;

      // Then
      expect(hashCode, read().hashCode);

      // When, then
      expect(const SelectTransition('/state', {}), isNot(read()));

      // When
      final printed = '${read()}';

      // Then
      expect(printed, '/state: {open: Thing.open, close: Thing.close}');
    });

    test('when it is not in its form, then it is malformed, with where and why', () {
      // Given
      // Per operation: the key of the fault under /operations/op, and why.
      final faults = <(Object?, String, String)>[
        ('list<Thing>', '', 'is no object'),
        ({'output': 'list<Thing?>'}, '/output', 'is no type, shape or list<T>: list<Thing?>'),
        ({'output': 'list<string>'}, '/output', 'is no type, shape or list<T>: list<string>'),
        ({'output': 'Thing', 'maxItems': 50}, '/maxItems', 'is only for an output list<T>'),
        ({'maxItems': 50}, '/maxItems', 'is only for an output list<T>'),
        ({'output': 'list<Thing>', 'maxItems': 50.5}, '/maxItems', 'is no whole number from 1 to 2147483647'),
        ({'rest': '/paths'}, '/rest', 'is no reference <source>#<location>: /paths'),
        ({'rest': 1}, '/rest', 'is no reference, nor one per source'),
        (
          {
            'rest': {'api': 1},
          },
          '/rest/api',
          'is no string',
        ),
        (
          {
            'rest': {'api': '/paths'},
          },
          '/rest/api',
          'is no reference <source>#<location>: /paths',
        ),
        ({'subject': 1}, '/subject', 'is no type, nor {type, by}'),
        (
          {
            'subject': {'type': 'User', 'by': 'caller'},
          },
          '/subject/by',
          'is not actor: caller',
        ),
        ({'transition': 'close'}, '/transition', 'is no <Type>.<rule>: close'),
        (
          {
            'transition': {
              'select': '/outcome',
              'rules': {'won': 'Thing.win.now'},
            },
          },
          '/transition/rules/won',
          'is no <Type>.<rule>: Thing.win.now',
        ),
        (
          {
            'transition': {
              'rules': {'won': 'Thing.win'},
            },
          },
          '/transition',
          'has no select',
        ),
        (
          {
            'errors': [1],
          },
          '/errors/0',
          'is no string',
        ),
        ({'handler': 'generated'}, '/handler', 'is not authored: generated'),
      ];

      for (final (json, where, why) in faults) {
        // When
        final operation = OperationDeclaration.read('op', json) as MalformedOperation;

        // Then
        expect(operation.faults, [ContractFault('/operations/op$where', why)], reason: '$json');
      }
    });

    test('when it has several faults, then it gives every fault, not only the first', () {
      // When
      final operation =
          OperationDeclaration.read('op', {
                'rest': 1,
                'output': 'Thing',
                'maxItems': 50,
                'subject': {'type': 'User', 'by': 'caller'},
                'errors': ['notFound', 1],
              })
              as MalformedOperation;

      // Then
      expect(operation.faults, [
        const ContractFault('/operations/op/rest', 'is no reference, nor one per source'),
        const ContractFault('/operations/op/maxItems', 'is only for an output list<T>'),
        const ContractFault('/operations/op/subject/by', 'is not actor: caller'),
        const ContractFault('/operations/op/errors/1', 'is no string'),
      ]);
    });
  });

  group('given the tiebreaker of a list operation', () {
    const pointer = '/operations/op/list/tiebreaker';

    test('Q1.3: a tiebreaker written as its field alone is ascending; as an object, it declares its direction', () {
      // Given
      const tiebreakers = <(Object?, Tiebreaker)>[
        ('id', Tiebreaker(field: 'id')),
        ({'field': 'id', 'direction': 'asc'}, Tiebreaker(field: 'id')),
        ({'field': 'id', 'direction': 'desc'}, Tiebreaker(field: 'id', direction: SortDirection.desc)),
      ];

      for (final (value, tiebreaker) in tiebreakers) {
        // When
        final read = TiebreakerDeclaration.read(pointer, value);

        // Then
        expect(read, tiebreaker, reason: '$value');
      }
    });

    test('when it is in neither form, then it is malformed, with every fault', () {
      // Given
      MalformedTiebreaker malformed(Object? value) => TiebreakerDeclaration.read(pointer, value) as MalformedTiebreaker;

      // When
      final number = malformed(1);

      // Then
      expect(number.faults, [const ContractFault(pointer, 'is no field, nor {field, direction}')]);

      // When
      final sideways = malformed({'direction': 'sideways'});

      // Then
      expect(sideways.faults, [
        const ContractFault(pointer, 'has no field'),
        const ContractFault('$pointer/direction', 'is none of asc, desc: sideways'),
      ]);
    });
  });

  group('given the type and shape declarations of a contract', () {
    test('when a type is read, then it is in the form of its kind', () {
      // Given
      final contract = Contract(
        JsonObject({
          'types': {
            'Thing': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid', 'nullable': false},
                'parts': {'type': 'list<Part>'},
              },
              'description': 'A thing.',
            },
            'Code': {'kind': 'value', 'wraps': 'decimal(8,2)'},
            'Point': {
              'kind': 'value',
              'properties': {
                'x': {'type': 'int32'},
              },
            },
            'Size': {
              'kind': 'enum',
              'members': ['small', 'large'],
            },
            'Listed': {
              'kind': 'projection',
              'source': 'Thing',
              'properties': ['id'],
            },
            'Mapped': {
              'kind': 'projection',
              'source': 'Thing',
              'properties': {'part': 'parts.id'},
            },
            'Any': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'a': 'Thing', 'b': 'Point'},
            },
          },
        }),
      );

      // When
      final types = contract.types;

      // Then
      final thing = types['Thing'] as EntityType;
      expect(thing.identity, ['id']);
      expect(thing.properties['parts']!.type, const ListType(NamedType('Part'), false));
      expect(thing.properties['id']!.json['nullable'], false);
      expect(thing.json['description'], 'A thing.');
      expect((types['Code'] as ValueType).wraps, const ScalarType(name: 'decimal', precision: 8, scale: 2));
      expect((types['Code'] as ValueType).properties, isEmpty);
      expect((types['Point'] as ValueType).properties['x']!.type, const ScalarType(name: 'int32'));
      expect((types['Size'] as EnumType).members, ['small', 'large']);
      expect((types['Listed'] as ProjectionType).paths, {'id': 'id'});
      expect((types['Mapped'] as ProjectionType).paths, {'part': 'parts.id'});
      final any = types['Any'] as UnionType;
      expect(any.discriminator, 'kind');
      expect(any.variants, {'a': 'Thing', 'b': 'Point'});
    });

    test('when a shape is read, then it has the role of each property it selects', () {
      // When
      final shapes = Contract(
        JsonObject({
          'shapes': {
            'ThingInput': {
              'source': 'Thing',
              'partial': true,
              'properties': {
                'id': {'role': 'caller'},
                'createdAt': {'role': 'storage'},
              },
            },
          },
        }),
      ).shapes;

      // Then
      final shape = shapes['ThingInput'] as Shape;
      expect((shape.source, shape.partial), ('Thing', true));
      expect(shape.properties.map((name, property) => MapEntry(name, property.role)), {
        'id': ShapeRole.caller,
        'createdAt': ShapeRole.storage,
      });
    });

    test('when a type or a shape is not in its form, then it is malformed, with where and why', () {
      // When
      final contract = Contract(
        JsonObject({
          'types': {
            'NoObject': 'entity',
            'NoKind': <String, Object?>{},
            'OtherKind': {'kind': 'record'},
            'NoIdentity': {'kind': 'entity', 'properties': <String, Object?>{}},
            'BadIdentity': {
              'kind': 'entity',
              'identity': ['id', 1],
              'properties': <String, Object?>{},
            },
            'BadType': {
              'kind': 'value',
              'properties': {
                'x': {'type': 'list<'},
              },
            },
            'Both': {'kind': 'value', 'wraps': 'string', 'properties': <String, Object?>{}},
            'WrapsName': {'kind': 'value', 'wraps': 'Thing'},
            'BadPath': {
              'kind': 'projection',
              'source': 'Thing',
              'properties': {'x': 1},
            },
            'A/b': {'kind': 'union', 'discriminator': 'kind'},
          },
          'shapes': {
            'NoSource': {'properties': <String, Object?>{}},
            'BadRole': {
              'source': 'Thing',
              'properties': {
                'id': {'role': 'owner'},
              },
            },
            'BadPartial': {'source': 'Thing', 'properties': <String, Object?>{}, 'partial': 'yes'},
          },
        }),
      );

      // Then
      expect(
        {for (final MapEntry(:key, :value) in contract.types.entries) key: '$value'},
        {
          'NoObject': '/types/NoObject: is no object',
          'NoKind': '/types/NoKind: has no kind',
          'OtherKind': '/types/OtherKind/kind: is no kind of type: record',
          'NoIdentity': '/types/NoIdentity: has no identity',
          'BadIdentity': '/types/BadIdentity/identity/1: is no string',
          'BadType': '/types/BadType/properties/x/type: is no type expression: list<',
          'Both': '/types/Both/properties: is not with wraps',
          'WrapsName': '/types/WrapsName/wraps: is no scalar a value can wrap: Thing',
          'BadPath': '/types/BadPath/properties/x: is no string',
          'A/b': '/types/A~1b: has no variants',
        },
      );
      expect(contract.types.values, everyElement(isA<MalformedType>()));
      expect(
        {for (final MapEntry(:key, :value) in contract.shapes.entries) key: '$value'},
        {
          'NoSource': '/shapes/NoSource: has no source',
          'BadRole':
              '/shapes/BadRole/properties/id/role: is none of caller, application, storage, derived, actor: owner',
          'BadPartial': '/shapes/BadPartial/partial: is no boolean',
        },
      );
      expect(contract.shapes.values, everyElement(isA<MalformedShape>()));
    });

    test('when a type or a shape has several faults, then it gives every fault, not only the first', () {
      // When
      final contract = Contract(
        JsonObject({
          'types': {
            'Thing': {
              'kind': 'entity',
              'identity': ['id', 2],
              'properties': {
                'id': {'type': 'list<'},
                'size': {'type': 3},
                'name': 'string',
              },
            },
          },
          'shapes': {
            'ThingInput': {
              'properties': {
                'id': {'role': 'owner'},
                'size': <String, Object?>{},
              },
            },
          },
        }),
      );

      // Then
      expect((contract.types['Thing'] as MalformedType).faults, [
        const ContractFault('/types/Thing/identity/1', 'is no string'),
        const ContractFault('/types/Thing/properties/id/type', 'is no type expression: list<'),
        const ContractFault('/types/Thing/properties/size/type', 'is no string'),
        const ContractFault('/types/Thing/properties/name', 'is no object'),
      ]);
      expect((contract.shapes['ThingInput'] as MalformedShape).faults, [
        const ContractFault('/shapes/ThingInput', 'has no source'),
        const ContractFault(
          '/shapes/ThingInput/properties/id/role',
          'is none of caller, application, storage, derived, actor: owner',
        ),
        const ContractFault('/shapes/ThingInput/properties/size', 'has no role'),
      ]);
      expect('${contract.shapes['ThingInput']}'.split('\n'), hasLength(3));
    });

    test('when two names have the same text, in a section or in a declaration, then it is a fault', () {
      // Given
      final contract = Contract(
        JsonObject({
          'types': <Object?, Object?>{
            1: {
              'kind': 'enum',
              'members': ['a'],
            },
            '1': {
              'kind': 'value',
              'properties': <Object?, Object?>{
                2: {'type': 123},
                '2': {'type': 'string'},
              },
            },
          },
        }),
      );

      // When
      final faults = contract.faults;

      // Then
      expect(faults, [
        const ContractFault('/types', 'has a key twice by its text'),
        const ContractFault('/types/1/properties', 'has a key twice by its text'),
        // The entry that the other hides is read too.
        const ContractFault('/types/1/properties/2/type', 'is no string'),
        const ContractFault('/types/1/properties/2', 'is no member name: 2'),
        const ContractFault('/types/1/properties/2', 'is no member name: 2'),
      ]);
    });

    test('when the map made in Dart changes after the types are read, then the faults still agree with them', () {
      // Given
      final members = <String, Object?>{'kind': 'enum', 'members': 123};
      final contract = Contract(
        JsonObject({
          'types': {'Size': members},
        }),
      );

      // When
      final size = contract.types['Size'];
      members['members'] = <Object?>[];

      // Then
      expect(size, isA<MalformedType>());
      // Changing the map made in Dart afterwards does not make the faults disagree with the types.
      expect(contract.faults, [const ContractFault('/types/Size/members', 'is no list')]);
      expect(identical(contract.faults, contract.faults), isTrue);
      expect(() => contract.faults.clear(), throwsUnsupportedError);
    });

    test('when a typed section is there but is no object, then it is a fault', () {
      // When
      final noObject = Contract(JsonObject({'types': 123})).faults;

      // Then
      expect(noObject, [const ContractFault('/types', 'is no object')]);

      // When
      final absent = Contract(JsonObject({})).faults;

      // Then
      expect(absent, isEmpty);
    });

    test('when declarations are malformed, then the contract gives every fault of them', () {
      // Given
      final contract = Contract(
        JsonObject({
          'types': {
            'Good': {
              'kind': 'enum',
              'members': ['a'],
            },
            'Bad': {'kind': 'sideways'},
          },
          'shapes': {'S': 1},
          'events': {
            'E': {'mode': 'binary'},
          },
        }),
      );

      // When
      final faults = contract.faults;

      // Then
      expect(faults, [
        const ContractFault('/types/Bad/kind', 'is no kind of type: sideways'),
        const ContractFault('/shapes/S', 'is no object'),
        for (final key in ['type', 'source', 'subject', 'data', 'channel']) ContractFault('/events/E', 'has no $key'),
      ]);
      expect(
        contract.types.values.whereType<Malformed>().single.toString(),
        '/types/Bad/kind: is no kind of type: sideways',
      );
    });

    test('when the properties of a projection are neither names nor paths, then it is malformed', () {
      // When
      final type = TypeDeclaration.read('P', {'kind': 'projection', 'source': 'T', 'properties': 42}) as MalformedType;

      // Then
      expect(type.faults, [const ContractFault('/types/P/properties', 'is no list of names, nor a map of paths')]);
    });

    test('when the types are read, then they are read once and cannot be changed', () {
      // Given
      final contract = Contract(
        JsonObject({
          'types': {
            'Size': {
              'kind': 'enum',
              'members': ['small'],
            },
          },
        }),
      );

      // When
      final types = contract.types;

      // Then
      expect(identical(types, contract.types), isTrue);

      // When
      final size = contract.types['Size'];

      // Then
      expect(identical(size, contract.types['Size']), isTrue);

      // When
      void clear() => contract.types.clear();

      // Then
      expect(clear, throwsUnsupportedError);

      // When
      void addMember() => (contract.types['Size'] as EnumType).members.add('large');

      // Then
      expect(addMember, throwsUnsupportedError);
    });
  });

  group('given an event', () {
    test('when it is in its form, then it is read typed', () {
      // When
      final event =
          EventDeclaration.read('ThingClosed', {
                'type': 'dev.buijs.thing.closed',
                'source': '/things',
                'subject': 'id',
                'data': 'Thing',
                'channel': 'events#/channels/things',
                'mode': 'binary',
                'description': 'A thing closed.',
              })
              as Event;

      // Then
      expect(
        (event.type, event.source, event.subject, event.data, event.channel, event.mode),
        ('dev.buijs.thing.closed', '/things', 'id', 'Thing', 'events#/channels/things', EventMode.binary),
      );
      expect(event.json['description'], 'A thing closed.');
    });

    test('when its channel is no reference <source>#<location>, then it is malformed', () {
      // When
      final event = EventDeclaration.read('E', {
        'type': 'dev.buijs.thing.closed',
        'source': 's',
        'subject': 'id',
        'data': 'Thing',
        'channel': '/channels/things',
        'mode': 'binary',
      });

      // Then
      expect((event as MalformedEvent).faults, [
        const ContractFault('/events/E/channel', 'is no reference <source>#<location>: /channels/things'),
      ]);
    });

    test('when it is not in its form, then it is malformed, with where and why', () {
      // Given
      const complete = {
        'type': 'dev.buijs.thing.closed',
        'source': '/things',
        'subject': 'id',
        'data': 'Thing',
        'channel': 'events#/channels/things',
        'mode': 'structured',
      };

      // When
      final events = Contract(
        JsonObject({
          'events': {
            'NoMode': {...complete}..remove('mode'),
            'OtherMode': {...complete, 'mode': 'batch'},
            'NumberData': {...complete, 'data': 1},
            'NoObject': 'Thing',
          },
        }),
      ).events;

      // Then
      expect(
        {for (final MapEntry(:key, :value) in events.entries) key: '$value'},
        {
          'NoMode': '/events/NoMode: has no mode',
          'OtherMode': '/events/OtherMode/mode: is none of structured, binary: batch',
          'NumberData': '/events/NumberData/data: is no string',
          'NoObject': '/events/NoObject: is no object',
        },
      );
    });

    test('when the operations and the events are read, then they are read once and cannot be changed', () {
      // Given
      final contract = Contract(
        JsonObject({
          'operations': {'op': <String, Object?>{}},
        }),
      );

      // When
      final operations = contract.operations;

      // Then
      expect(identical(operations, contract.operations), isTrue);

      // When
      final events = contract.events;

      // Then
      expect(identical(events, contract.events), isTrue);

      // When
      void clear() => contract.operations.clear();

      // Then
      expect(clear, throwsUnsupportedError);

      // When
      void addError() => (contract.operations['op'] as Operation).errors.add('x');

      // Then
      expect(addError, throwsUnsupportedError);
    });
  });

  group('given the contract types of a contract with entities, values, unions, projections and shapes', () {
    final types = ContractTypes(
      Contract(
        JsonObject({
          'types': {
            'Size': {
              'kind': 'enum',
              'members': ['small'],
            },
            'Code': {
              'kind': 'value',
              'properties': {
                'value': {'type': 'string'},
              },
            },
            'Point': {
              'kind': 'value',
              'properties': {
                'x': {'type': 'int32'},
              },
            },
            'Part': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
                'size': {'type': 'Size'},
              },
            },
            'Other': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
                'size': {'type': 'Size'},
              },
            },
            'Thing': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
                'code': {'type': 'Code'},
                'parts': {'type': 'list<Part>'},
                'point': {'type': 'Point'},
                'tags': {'type': 'set<string>'},
              },
            },
            'AnyPart': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'a': 'Part', 'b': 'Other'},
            },
            'Values': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'a': 'Point', 'b': 'Code'},
            },
            'Mixed': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'a': 'Part', 'b': 'Point'},
            },
            'Summary': {
              'kind': 'projection',
              'source': 'Thing',
              'properties': {
                'id': 'id',
                'partSizes': 'parts.size',
                'x': 'point.x',
                'tag': 'tags',
                'nope': 'missing',
                'deeper': 'id.deeper',
                'belowTag': 'tags.x',
              },
            },
            'Listed': {
              'kind': 'projection',
              'source': 'Thing',
              'properties': ['id', 'code'],
            },
            'Broken': {
              'kind': 'projection',
              'source': 'Ghost',
              'properties': ['id'],
            },
          },
          'shapes': {
            'ThingInput': {
              'source': 'Thing',
              'properties': {
                'id': {'role': 'caller'},
                'missing': {'role': 'caller'},
              },
            },
          },
        }),
      ),
    );

    /// The type of each property, as written.
    Map<String, String>? typesOf(Map<String, PropertyDeclaration>? properties) =>
        properties?.map((name, property) => MapEntry(name, '${property.type}'));

    test('when the properties of an entity, a value or a union of entities are asked, then it gives them', () {
      // Given
      const properties = {
        'Part': ['id', 'size'],
        'Point': ['x'],
        'AnyPart': ['id'],
      };

      for (final MapEntry(key: name, value: names) in properties.entries) {
        // When
        final keys = types.propertiesOf(name)!.keys;

        // Then
        expect(keys, names, reason: name);
      }
    });

    test('when the properties of a union with a variant without an identity are asked, then there are none', () {
      // Given
      // A variant without an identity shares none, so neither does a union of entities and values.
      const unions = ['Values', 'Mixed'];

      for (final union in unions) {
        // When
        final properties = types.propertiesOf(union);

        // Then
        expect(properties, isNull, reason: union);
      }
    });

    test('when the properties of a projection are asked, then each is the one its path ends in', () {
      // When
      final summary = typesOf(types.propertiesOf('Summary'));

      // Then
      // Each property of a projection is the one its path ends in, also through a list; a path that does not
      // resolve gives none.
      expect(summary, {
        'id': 'uuid',
        'partSizes': 'Size',
        'x': 'int32',
        'tag': 'set<string>',
      });

      // When
      final listed = types.propertiesOf('Listed');

      // Then
      expect(listed!.keys, ['id', 'code']);

      // When
      final broken = types.propertiesOf('Broken');

      // Then
      expect(broken, isNull);
    });

    test('when the properties of a shape, an enum or an unknown name are asked, then only the shape has them', () {
      // When
      final shape = typesOf(types.propertiesOf('ThingInput'));

      // Then
      // A shape has the declaration in its source of each property it selects, and none it does not select.
      expect(shape, {'id': 'uuid'});

      // When
      final enumeration = types.propertiesOf('Size');

      // Then
      expect(enumeration, isNull);

      // When
      final unknown = types.propertiesOf('Ghost');

      // Then
      expect(unknown, isNull);
    });

    test('when a path goes through a shape to a property it does not select, then it does not resolve', () {
      // When
      final selected = types.resolvePath('ThingInput', 'id');
      final notSelected = types.resolvePath('ThingInput', 'parts');

      // Then
      expect(selected?.property.toString(), 'uuid');
      expect(notSelected, isNull);
      expect(types.resolvePath('Thing', 'parts'), isNotNull);
    });

    test('when a path is resolved through named types and collections, then it says whether it crossed one', () {
      // Given
      List<Object?> resolve(String root, String path) {
        final resolved = types.resolvePath(root, path);
        return [resolved?.property.toString(), resolved?.crossesCollection];
      }

      const paths = <(String, String, List<Object?>)>[
        ('Thing', 'id', ['uuid', false]),
        ('Thing', 'point.x', ['int32', false]),
        ('Thing', 'parts.size', ['Size', true]),
        ('Thing', 'tags', ['set<string>', true]),
        ('Summary', 'x', ['int32', false]),
        // A projection property whose path crosses a collection crosses one too.
        ('Summary', 'partSizes', ['Size', true]),
      ];

      for (final (root, path, resolution) in paths) {
        // When
        final resolved = resolve(root, path);

        // Then
        expect(resolved, resolution, reason: '$root $path');
      }
    });

    test('when a path does not resolve, then there is none', () {
      for (final path in ['missing', 'id.deeper', 'tags.x', 'point.missing']) {
        // When
        final resolved = types.resolvePath('Thing', path);

        // Then
        expect(resolved, isNull, reason: path);
      }
    });

    test('when the root of a path is unknown, then there is none', () {
      // When, then
      expect(types.resolvePath('Ghost', 'id'), isNull);
    });

    test('when a path through a shape passes that shape again for another property, then it resolves', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Node': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                  'parent': {'type': 'NodeShape'},
                },
              },
              'NodeView': {
                'kind': 'projection',
                'source': 'Node',
                'properties': {'id': 'id', 'parentId': 'parent.id'},
              },
            },
            'shapes': {
              'NodeShape': {
                'source': 'NodeView',
                'properties': {
                  'id': {'role': 'caller'},
                  'parentId': {'role': 'caller'},
                },
              },
            },
          }),
        ),
      );

      // When
      final resolved = types.resolvePath('NodeShape', 'parentId');

      // Then
      expect(resolved?.property.toString(), 'uuid');

      // When
      final properties = types.propertiesOf('NodeShape');

      // Then
      expect(properties?.keys, ['id', 'parentId']);
    });

    test('when a path goes through types only, then the shapes are not read', () {
      // Given
      final json = _ReadKeys({
        'types': {
          'Thing': {
            'kind': 'entity',
            'identity': ['id'],
            'properties': {
              'id': {'type': 'uuid'},
            },
          },
        },
        'shapes': <String, Object?>{},
      });
      final types = ContractTypes(Contract(JsonObject(json)));

      // When
      final resolved = types.resolvePath('Thing', 'id');

      // Then
      expect(resolved?.property.toString(), 'uuid');

      // When
      final properties = types.propertiesOf('Thing');

      // Then
      expect(properties?.keys, ['id']);

      // Then
      expect(json.read, isNot(contains('shapes')));
    });

    test('when a name is both a type and a shape, then it is read as the type', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Thing': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                  'name': {'type': 'string'},
                },
              },
            },
            'shapes': {
              'Thing': {
                'source': 'Thing',
                'properties': {
                  'id': {'role': 'caller'},
                },
              },
            },
          }),
        ),
      );

      // When
      final properties = types.propertiesOf('Thing');

      // Then
      expect(properties?.keys, ['id', 'name']);
    });

    test('when a path goes through a shape, then it crosses a collection as its source does', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Item': {
                'kind': 'value',
                'properties': {
                  'name': {'type': 'string'},
                },
              },
              'Order': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                  'items': {'type': 'list<Item>'},
                },
              },
              'Names': {
                'kind': 'projection',
                'source': 'Order',
                'properties': {'name': 'items.name'},
              },
            },
            'shapes': {
              'NamesInput': {
                'source': 'Names',
                'properties': {
                  'name': {'role': 'caller'},
                },
              },
            },
          }),
        ),
      );

      for (final root in ['Names', 'NamesInput']) {
        // When
        final resolved = types.resolvePath(root, 'name');

        // Then
        expect(resolved?.crossesCollection, isTrue, reason: root);
      }
    });

    test('when the carried properties of a shape are asked, then they cannot be changed', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Item': {
                'kind': 'value',
                'properties': {
                  'name': {'type': 'string'},
                },
              },
              'Order': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                  'items': {'type': 'list<Item>'},
                },
              },
              'Names': {
                'kind': 'projection',
                'source': 'Order',
                'properties': {'name': 'items.name'},
              },
            },
            'shapes': {
              'NamesInput': {
                'source': 'Names',
                'properties': {
                  'name': {'role': 'caller'},
                },
              },
            },
          }),
        ),
      );

      // When
      final properties = types.propertiesOf('NamesInput');

      // Then
      expect(properties?.keys, ['name']);
      expect(properties!.clear, throwsUnsupportedError);
    });

    test('when the properties of a value that wraps a scalar are asked, then there are none', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Wrapper': {'kind': 'value', 'wraps': 'string'},
            },
          }),
        ),
      );

      // When
      final properties = types.propertiesOf('Wrapper');

      // Then
      expect(properties, isNull);
    });

    test('when a projection takes its properties from another projection, then it has those of its source', () {
      // Given
      final chain = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Thing': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                },
              },
              'Inner': {
                'kind': 'projection',
                'source': 'Thing',
                'properties': ['id'],
              },
              'Outer': {
                'kind': 'projection',
                'source': 'Inner',
                'properties': ['id'],
              },
            },
          }),
        ),
      );

      // When
      final properties = chain.propertiesOf('Outer');

      // Then
      expect(properties!['id']!.type, const ScalarType(name: 'uuid'));
    });

    test('when a projection or a shape is its own source, then it has no properties', () {
      // Given
      final loop = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Loop': {'kind': 'projection', 'source': 'Loop', 'properties': <Object?>[]},
            },
            'shapes': {
              'Self': {'source': 'Self', 'properties': <String, Object?>{}},
            },
          }),
        ),
      );

      for (final name in ['Loop', 'Self']) {
        // When
        final properties = loop.propertiesOf(name);

        // Then
        expect(properties, isNull, reason: name);
      }
    });

    group('given a projection of a type that refers back to it', () {
      ContractTypes types(Map<String, String> paths) => ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Node': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'uuid'},
                  'parent': {'type': 'NodeView'},
                },
              },
              'NodeView': {'kind': 'projection', 'source': 'Node', 'properties': paths},
            },
          }),
        ),
      );

      test('when a path goes through itself to another of its properties, then it resolves', () {
        // When
        final properties = types({'id': 'id', 'parentId': 'parent.id'}).propertiesOf('NodeView');

        // Then
        // parent is a NodeView, so parent.id is the id of a NodeView, which is Node.id.
        expect(typesOf(properties), {
          'id': 'uuid',
          'parentId': 'uuid',
        });
      });

      test('when a path leads back to its own property, or to one it does not have, then it is left out', () {
        // Given
        final view = types({'id': 'id', 'again': 'parent.again', 'nope': 'parent.missing'});

        // When
        final properties = view.propertiesOf('NodeView');

        // Then
        expect(typesOf(properties), {'id': 'uuid'});
      });
    });

    test('when a type or a shape is malformed, then it has no properties', () {
      // Given
      final malformed = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'Thing': {
                'kind': 'entity',
                'identity': ['id'],
                'properties': {
                  'id': {'type': 'not a type'},
                },
              },
            },
            'shapes': {
              'ThingInput': {'source': 'Thing'},
            },
          }),
        ),
      );

      for (final name in ['Thing', 'ThingInput']) {
        // When
        final properties = malformed.propertiesOf(name);

        // Then
        expect(properties, isNull, reason: name);
      }
    });
  });

  group('given a projection whose path may meet null', () {
    final types = ContractTypes(
      Contract(
        JsonObject({
          'types': {
            'Shipment': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
                'note': {'type': 'string', 'nullable': true},
                'destination': {'type': 'Address', 'nullable': true},
                'origin': {'type': 'Address'},
                'stops': {'type': 'list<Address?>'},
                'legs': {'type': 'list<Address>'},
              },
            },
            'Address': {
              'kind': 'value',
              'properties': {
                'city': {'type': 'string', 'maxLength': 80, 'description': 'The city.'},
              },
            },
            'ShipmentCity': {
              'kind': 'projection',
              'source': 'Shipment',
              'properties': {
                'id': 'id',
                'note': 'note',
                'city': 'destination.city',
                'originCity': 'origin.city',
                'stopCity': 'stops.city',
                'legCity': 'legs.city',
                'stops': 'stops',
              },
            },
            'CityOnly': {
              'kind': 'projection',
              'source': 'ShipmentCity',
              'properties': ['city', 'originCity'],
            },
          },
        }),
      ),
    );

    test('when the properties are asked, then each is nullable when any property on its path is', () {
      // When
      final properties = types.propertiesOf('ShipmentCity')!;

      // Then
      expect(
        {for (final MapEntry(:key, :value) in properties.entries) key: value.nullable},
        {
          'id': false,
          'note': true,
          'city': true,
          'originCity': false,
          'stopCity': true,
          'legCity': false,
          // A path that ends in the list holds its nullable elements in its type, not as a null list.
          'stops': false,
        },
      );
      final city = properties['city']!;
      expect(
        [city.type, city.constraints.maxLength, city.description],
        [
          const ScalarType(name: 'string'),
          80,
          'The city.',
        ],
      );
    });

    test('when a projection takes its properties from another projection, then it keeps their nullability', () {
      // When
      final properties = types.propertiesOf('CityOnly')!;

      // Then
      expect([properties['city']!.nullable, properties['originCity']!.nullable], [true, false]);
    });

    test('when a path is resolved, then it says whether its value may be null', () {
      for (final (path, nullable) in [
        ('destination.city', true),
        ('origin.city', false),
        ('stops.city', true),
        ('legs.city', false),
        ('note', true),
      ]) {
        // When
        final resolved = types.resolvePath('Shipment', path);

        // Then
        expect(resolved!.nullable, nullable, reason: path);
      }
    });
  });
}

/// A JSON object that remembers which of its keys were read.
final class _ReadKeys extends MapBase<String, Object?> {
  final Map<String, Object?> _json;
  final read = <Object?>{};

  _ReadKeys(this._json);

  @override
  Object? operator [](Object? key) {
    read.add(key);
    return _json[key];
  }

  @override
  void operator []=(String key, Object? value) => _json[key] = value;

  @override
  void clear() => _json.clear();

  @override
  Iterable<String> get keys => _json.keys;

  @override
  Object? remove(Object? key) => _json.remove(key);
}
