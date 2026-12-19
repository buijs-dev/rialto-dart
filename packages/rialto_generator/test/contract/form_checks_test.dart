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

/// The form the JSON Schema of the contract format gives each key the model reads: every fault is given, also when
/// another key is not in its form either.
void main() {
  /// The faults of the type `T` that [json] holds.
  List<ContractFault> typeFaults(Map<String, Object?> json) =>
      (TypeDeclaration.read('T', json) as TypeDeclarationMalformed).faults;

  /// The faults of the shape `S` of `Thing` whose property `p` [property] holds.
  List<ContractFault> shapePropertyFaults(Map<String, Object?> property) =>
      (ShapeDeclaration.read('S', {
                'source': 'Thing',
                'properties': {'p': property},
              })
              as ShapeDeclarationMalformed)
          .faults;

  /// The faults of the first mapping, from `A` to `B`, whose properties [properties] holds.
  List<ContractFault> mappingFaults(Map<String, Object?> properties) =>
      (MappingDeclaration.read(0, {
                'source': 'A',
                'target': 'B',
                'direction': 'toTarget',
                'properties': properties,
              })
              as MappingDeclarationMalformed)
          .faults;

  /// The faults of the operation `op` that [json] holds.
  List<ContractFault> operationFaults(Map<String, Object?> json) =>
      (OperationDeclaration.read('op', json) as OperationDeclarationMalformed).faults;

  group('given a declaration with more than one fault', () {
    test('when its kind is unknown and its description no string, then both are faults', () {
      // When
      final faults = typeFaults({'kind': 'bogus', 'description': 42});

      // Then
      expect(faults, [
        const ContractFault('/types/T/description', 'is no string'),
        const ContractFault('/types/T/kind', 'is no kind of type: bogus'),
      ]);
    });

    test('when a list of forms holds a number and an unknown form, then both are faults', () {
      // When
      final faults = shapePropertyFaults({
        'role': 'caller',
        'as': [42, 'bogus'],
      });

      // Then
      expect(faults, [
        const ContractFault('/shapes/S/properties/p/as/0', 'is no string'),
        const ContractFault('/shapes/S/properties/p/as/1', 'is none of identity, command: bogus'),
      ]);
    });

    test('when a rule names two properties, one of which holds no list, then both are faults', () {
      // When
      final faults = typeFaults({
        'kind': 'value',
        'properties': {
          'p': {
            'type': 'string',
            'requiredWhen': {
              'a': 42,
              'b': ['x'],
            },
          },
        },
      });

      // Then
      expect(faults, [
        const ContractFault('/types/T/properties/p/requiredWhen', 'is no single property with its members'),
        const ContractFault('/types/T/properties/p/requiredWhen/a', 'is no list'),
      ]);
    });
  });

  group('given the default of a property', () {
    test('when its value holds what is no JSON value, then each such place is a fault', () {
      // When
      final faults = typeFaults({
        'kind': 'value',
        'properties': {
          'p': {
            'type': 'json',
            'default': {
              'value': [
                1,
                double.nan,
                {'k': double.infinity},
              ],
              'phase': 'decode',
            },
          },
        },
      });

      // Then
      expect(faults, [
        const ContractFault('/types/T/properties/p/default/value/1', 'is no JSON value: NaN'),
        const ContractFault('/types/T/properties/p/default/value/2/k', 'is no JSON value: Infinity'),
      ]);
    });

    test('when its value holds an object made in Dart with a key twice by its text, then that is a fault', () {
      // When
      final faults = typeFaults({
        'kind': 'value',
        'properties': {
          'p': {
            'type': 'json',
            'default': {
              'value': <Object?, Object?>{1: 'a', '1': 'b'},
              'phase': 'decode',
            },
          },
        },
      });

      // Then
      expect(faults, [const ContractFault('/types/T/properties/p/default/value', 'has a key twice by its text')]);
    });

    test('when its value is read, then it gives the value in the form it has, and null in any other', () {
      // Given
      final type = TypeDeclaration.read('T', {
        'kind': 'value',
        'properties': {
          'p': {
            'type': 'json',
            'default': {
              'value': {
                'a': [1, 'x', true, null],
              },
              'phase': 'decode',
            },
          },
        },
      });

      // When
      final value = (type as TypeDeclarationValue).properties['p']!.defaultValue!.value;
      final items = JsonValue(value.object!['a']).list!;

      // Then
      expect(value.object, {
        'a': [1, 'x', true, null],
      });
      expect((value.list, value.string, value.number, value.boolean, value.isNull), (null, null, null, null, false));
      expect(items[0].number, const DecimalNumber('1'));
      expect(items[1].string, 'x');
      expect(items[2].boolean, isTrue);
      expect(items[3].isNull, isTrue);
      expect(() => items.clear(), throwsUnsupportedError);
      expect((items[1].object, items[1].list, items[1].boolean), (null, null, null));
    });
  });

  group('given a value with neither wraps nor properties', () {
    test('when it is the variant of a union without data, as in the domain example of the specification, then it '
        'is a value without properties', () {
      // Given: rialto-spec, examples/contracts/valid/domain.yaml.
      final contract = Contract(
        JsonObject({
          'types': {
            'FreeOfCharge': {'kind': 'value', 'description': 'Nothing to pay.'},
            'Payment': {
              'kind': 'union',
              'discriminator': 'method',
              'variants': {'card': 'Card', 'invoice': 'Invoice', 'free': 'FreeOfCharge'},
            },
          },
        }),
      );

      // When
      final free = contract.types['FreeOfCharge'];

      // Then
      expect(contract.faults, isEmpty);
      expect((free as TypeDeclarationValue).wraps, isNull);
      expect(free.properties, isEmpty);
    });
  });

  group('given projections that are each other\'s source', () {
    test('when their properties are asked, then there are none, instead of going round', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'types': {
              'A': {
                'kind': 'projection',
                'source': 'B',
                'properties': ['id'],
              },
              'B': {
                'kind': 'projection',
                'source': 'A',
                'properties': ['id'],
              },
            },
          }),
        ),
      );

      // When
      final properties = types.propertiesOf('A');

      // Then
      expect(properties, isNull);
    });
  });

  group('given a name, a path or a reference', () {
    test('when a member of a type is not in its form, then it is a fault at it', () {
      // Given
      final cases = <(List<ContractFault>, ContractFault)>[
        (
          typeFaults({
            'kind': 'entity',
            'identity': ['Id'],
            'properties': <String, Object?>{},
          }),
          const ContractFault('/types/T/identity/0', 'is no member name: Id'),
        ),
        (
          typeFaults({
            'kind': 'value',
            'properties': {
              'Bad': {'type': 'string'},
            },
          }),
          const ContractFault('/types/T/properties/Bad', 'is no member name: Bad'),
        ),
        (
          typeFaults({
            'kind': 'projection',
            'source': 'Thing',
            'properties': {'city': 'Destination.city'},
          }),
          const ContractFault('/types/T/properties/city', 'is no property path: Destination.city'),
        ),
        (
          typeFaults({
            'kind': 'value',
            'properties': {
              'p': {
                'type': 'binary',
                'mediaTypes': ['PDF'],
              },
            },
          }),
          const ContractFault('/types/T/properties/p/mediaTypes/0', 'is no media type: PDF'),
        ),
      ];

      for (final (faults, fault) in cases) {
        // Then
        expect(faults, [fault]);
      }
    });

    test('when one outside a type is not in its form, then it is a fault at it', () {
      // Given
      final cases = <(List<ContractFault>, ContractFault)>[
        (
          (ShapeDeclaration.read('S', {'source': 'thing', 'properties': <String, Object?>{}})
                  as ShapeDeclarationMalformed)
              .faults,
          const ContractFault('/shapes/S/source', 'is no type name: thing'),
        ),
        (
          (MappingDeclaration.read(0, {'source': 'a', 'target': 'B', 'direction': 'both'})
                  as MappingDeclarationMalformed)
              .faults,
          const ContractFault('/mappings/0/source', 'is no type name, nor a reference: a'),
        ),
        (
          operationFaults({'transition': 'thing.close'}),
          const ContractFault('/operations/op/transition', 'is no <Type>.<rule>: thing.close'),
        ),
        (
          operationFaults({
            'transition': {
              'select': 'state',
              'rules': {'won': 'Thing.win'},
            },
          }),
          const ContractFault('/operations/op/transition/select', 'is no JSON Pointer: state'),
        ),
        (
          operationFaults({
            'errors': ['Not-found'],
          }),
          const ContractFault('/operations/op/errors/0', 'is no error code: Not-found'),
        ),
        (
          operationFaults({
            'rest': {'Api': 'api#/paths'},
          }),
          const ContractFault('/operations/op/rest/Api', 'is no source name: Api'),
        ),
        (
          (EventDeclaration.read('E', {
                    'type': 'Created',
                    'source': '/things',
                    'subject': 'id',
                    'data': 'Thing',
                    'channel': 'events#/channels/things',
                    'mode': 'binary',
                  })
                  as EventDeclarationMalformed)
              .faults,
          const ContractFault('/events/E/type', 'is no event type: Created'),
        ),
      ];

      for (final (faults, fault) in cases) {
        // Then
        expect(faults, [fault]);
      }
    });
  });

  group('given a list or an object with a number of elements', () {
    test('when a list holds an element twice, then the second is a fault', () {
      // When
      final faults = typeFaults({
        'kind': 'entity',
        'identity': ['id', 'id'],
        'properties': <String, Object?>{},
      });

      // Then
      expect(faults, [const ContractFault('/types/T/identity/1', 'is in the list twice: id')]);
    });

    test('when it holds fewer than it needs, then it is a fault at it', () {
      // Given
      final cases = <(List<ContractFault>, ContractFault)>[
        (
          typeFaults({'kind': 'entity', 'identity': <Object?>[], 'properties': <String, Object?>{}}),
          const ContractFault('/types/T/identity', 'has fewer than 1'),
        ),
        (
          typeFaults({
            'kind': 'union',
            'discriminator': 'kind',
            'variants': {'a': 'A'},
          }),
          const ContractFault('/types/T/variants', 'has fewer than 2'),
        ),
        (
          shapePropertyFaults({
            'role': 'caller',
            'as': ['identity'],
          }),
          const ContractFault('/shapes/S/properties/p/as', 'has fewer than 2'),
        ),
        (
          operationFaults({'emits': <Object?>[]}),
          const ContractFault('/operations/op/emits', 'has fewer than 1'),
        ),
      ];

      for (final (faults, fault) in cases) {
        // Then
        expect(faults, [fault]);
      }
    });
  });

  group('given a number with a range', () {
    test('when it is out of its range, then it is a fault at it', () {
      // Given
      final cases = <(Map<String, Object?>, String, String)>[
        ({'minLength': -1}, 'minLength', 'is no whole number from 0 to 2147483647'),
        ({'maxItems': 2147483648}, 'maxItems', 'is no whole number from 0 to 2147483647'),
        ({'maxSize': 0}, 'maxSize', 'is no whole number from 1 to 2147483647'),
        ({'multipleOf': 0}, 'multipleOf', 'is not above zero: 0'),
        ({'multipleOf': -2.5}, 'multipleOf', 'is not above zero: -2.5'),
      ];

      for (final (keys, key, why) in cases) {
        // When
        final faults = typeFaults({
          'kind': 'value',
          'properties': {
            'p': {'type': 'string', ...keys},
          },
        });

        // Then
        expect(faults, [ContractFault('/types/T/properties/p/$key', why)], reason: '$keys');
      }
    });

    test('when multipleOf is above zero, however small, then it is read', () {
      // When
      final type = TypeDeclaration.read('T', {
        'kind': 'value',
        'properties': {
          'p': {'type': 'decimal', 'multipleOf': const DecimalNumber('1e-400')},
        },
      });

      // Then
      expect((type as TypeDeclarationValue).properties['p']!.constraints.multipleOf, const DecimalNumber('1e-400'));
    });
  });

  group('given the keys of a shape and of its properties', () {
    test('when a key is there without the key or role it goes with, then it is a fault', () {
      // Given
      final cases = <(Map<String, Object?>, ContractFault)>[
        (
          {'role': 'caller', 'provider': 'ids'},
          const ContractFault('/shapes/S/properties/p/provider', 'is only for role: application'),
        ),
        (
          {'role': 'application'},
          const ContractFault('/shapes/S/properties/p', 'has no provider, which role: application needs'),
        ),
        (
          {'role': 'caller', 'via': 'principal'},
          const ContractFault('/shapes/S/properties/p/via', 'is only for role: actor'),
        ),
        (
          {'role': 'storage', 'as': 'value'},
          const ContractFault('/shapes/S/properties/p/as', 'is only for role: caller'),
        ),
        (
          {'role': 'caller', 'as': 'command'},
          const ContractFault('/shapes/S/properties/p', 'has no shape, which as: command needs'),
        ),
        (
          {'role': 'caller', 'shape': 'Child'},
          const ContractFault('/shapes/S/properties/p/shape', 'is only for as: command'),
        ),
      ];

      for (final (property, fault) in cases) {
        // When
        final faults = shapePropertyFaults(property);

        // Then
        expect(faults, [fault], reason: '$property');
      }
    });

    test('when a list of forms holds one, then the list is the only fault, whatever the shape', () {
      // Given
      final cases = <Map<String, Object?>>[
        {
          'role': 'caller',
          'as': ['command'],
        },
        {
          'role': 'caller',
          'as': ['identity'],
          'shape': 'Child',
        },
      ];

      for (final property in cases) {
        // When
        final faults = shapePropertyFaults(property);

        // Then
        expect(faults, [const ContractFault('/shapes/S/properties/p/as', 'has fewer than 2')], reason: '$property');
      }
    });

    test('when both forms are sent, with or without a shape, then the property is read', () {
      for (final property in [
        {
          'role': 'caller',
          'as': ['identity', 'command'],
        },
        {
          'role': 'caller',
          'as': ['command', 'identity'],
          'shape': 'Child',
        },
      ]) {
        // When
        final shape = ShapeDeclaration.read('S', {
          'source': 'Thing',
          'properties': {'p': property},
        });

        // Then
        expect(shape, isA<Shape>(), reason: '$property');
      }
    });

    test('when a strategy is declared without command: update, then it is a fault', () {
      for (final command in [
        <String, Object?>{},
        {'command': 'create'},
      ]) {
        // When
        final shape = ShapeDeclaration.read('S', {
          'source': 'Thing',
          'properties': <String, Object?>{},
          'strategy': 'replace',
          ...command,
        });

        // Then
        expect((shape as ShapeDeclarationMalformed).faults, [
          const ContractFault('/shapes/S/strategy', 'is only for command: update'),
        ], reason: '$command');
      }
    });

    test('when command: update declares no strategy, then it is a fault', () {
      // When
      final shape = ShapeDeclaration.read('S', {
        'source': 'Thing',
        'properties': <String, Object?>{},
        'command': 'update',
      });

      // Then
      expect((shape as ShapeDeclarationMalformed).faults, [
        const ContractFault('/shapes/S', 'has no strategy, which command: update needs'),
      ]);
    });
  });

  group('given the keys of a property mapping', () {
    test('when a key does not go with the others, or a path key is not in its form, then it is a fault', () {
      // Given
      final cases = <(Map<String, Object?>, ContractFault)>[
        (
          {
            'a.b': {'custom': true},
          },
          const ContractFault('/mappings/0/properties/a.b', 'has no source, which a path needs'),
        ),
        (
          {
            'a.b.c': {'source': 'x'},
          },
          const ContractFault('/mappings/0/properties/a.b.c', 'is no property, nor a path of two properties: a.b.c'),
        ),
        (
          {
            'p': {'custom': true, 'source': 'x'},
          },
          const ContractFault('/mappings/0/properties/p/source', 'is not with custom'),
        ),
        (
          {
            'p': {
              'version': 'stored',
              'converter': {'toTarget': 'f'},
            },
          },
          const ContractFault('/mappings/0/properties/p/converter', 'is not with version'),
        ),
        (
          {
            'p': {
              'presence': 'score',
              'members': {'a': 'b'},
            },
          },
          const ContractFault('/mappings/0/properties/p/members', 'is not with presence'),
        ),
      ];

      for (final (properties, fault) in cases) {
        // When
        final faults = mappingFaults(properties);

        // Then
        expect(faults, [fault], reason: '$properties');
      }
    });

    test('when a path key of two declares its source, then it is read', () {
      // When
      final mapping = MappingDeclaration.read(0, {
        'source': 'A',
        'target': 'B',
        'direction': 'toTarget',
        'properties': {
          'loadout.attributes': {'source': 'attributes'},
        },
      });

      // Then
      expect((mapping as Mapping).properties['loadout.attributes']?.source, const MappingSourcePath('attributes'));
    });
  });
}
