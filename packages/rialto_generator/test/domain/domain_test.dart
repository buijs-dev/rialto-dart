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

/// What the domain profile adds to types, properties and shapes: the keys of each, read typed.
void main() {
  group('given the types of the domain profile', () {
    test('when each declares what its kind may, then it is read typed', () {
      // Given
      final contract = Contract(
        JsonObject({
          'types': {
            'Shipment': {
              'kind': 'entity',
              'aggregateRoot': true,
              'invariant': 'ShipmentRules',
              'description': 'A shipment.',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
              },
            },
            'Money': {'kind': 'value', 'wraps': 'decimal(10,2)', 'invariant': 'MoneyRules', 'description': 'Money.'},
            'Priority': {
              'kind': 'enum',
              'members': ['standard', 'express'],
              'extensible': true,
              'description': 'How fast.',
            },
            'ShipmentCity': {
              'kind': 'projection',
              'source': 'Shipment',
              'properties': ['id'],
              'description': 'A city.',
            },
            'Recipient': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'person': 'Person', 'company': 'Company'},
              'description': 'Who receives.',
            },
          },
        }),
      );

      // When
      final types = contract.types;

      // Then
      final shipment = types['Shipment'] as TypeDeclarationEntity;
      expect(
        (shipment.aggregateRoot, shipment.invariant, shipment.description),
        (true, 'ShipmentRules', 'A shipment.'),
      );
      final money = types['Money'] as TypeDeclarationValue;
      expect((money.invariant, money.description), ('MoneyRules', 'Money.'));
      final priority = types['Priority'] as TypeDeclarationEnum;
      expect((priority.extensible, priority.description), (true, 'How fast.'));
      expect(types['ShipmentCity']!.description, 'A city.');
      expect(types['Recipient']!.description, 'Who receives.');
      expect(contract.faults, isEmpty);
    });

    test('when they leave out what they may, then each is false or null', () {
      // When
      final types = Contract(
        JsonObject({
          'types': {
            'Thing': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
              },
            },
            'Point': {
              'kind': 'value',
              'properties': {
                'x': {'type': 'int32'},
              },
            },
            'Size': {
              'kind': 'enum',
              'members': ['small'],
            },
          },
        }),
      ).types;

      // Then
      final thing = types['Thing'] as TypeDeclarationEntity;
      expect((thing.aggregateRoot, thing.invariant, thing.description), (false, null, null));
      expect((types['Point'] as TypeDeclarationValue).invariant, isNull);
      expect((types['Size'] as TypeDeclarationEnum).extensible, isFalse);
    });

    test('when a key of the domain profile is not in its form, then the type is malformed, with where and why', () {
      // When
      final types = Contract(
        JsonObject({
          'types': {
            'Root': {
              'kind': 'entity',
              'aggregateRoot': 'yes',
              'invariant': 1,
              'identity': ['id'],
              'properties': <String, Object?>{},
            },
            'Wrapper': {'kind': 'value', 'wraps': 'string', 'invariant': true},
            'Open': {
              'kind': 'enum',
              'members': ['a'],
              'extensible': 'no',
            },
            'Described': {
              'kind': 'union',
              'discriminator': 'kind',
              'variants': {'a': 'A', 'b': 'B'},
              'description': 42,
            },
            'NoMembers': {'kind': 'enum', 'description': 42},
          },
        }),
      ).types;

      // Then
      expect(
        {for (final MapEntry(:key, :value) in types.entries) key: '$value'.split('\n')},
        {
          'Root': ['/types/Root/aggregateRoot: is no boolean', '/types/Root/invariant: is no string'],
          'Wrapper': ['/types/Wrapper/invariant: is no string'],
          'Open': ['/types/Open/extensible: is no boolean'],
          'Described': ['/types/Described/description: is no string'],
          'NoMembers': ['/types/NoMembers/description: is no string', '/types/NoMembers: has no members'],
        },
      );
      expect(types.values.map((type) => type.description), everyElement(isNull));
    });
  });

  group('given a property', () {
    PropertyDeclaration read(Map<String, Object?> property) =>
        ((TypeDeclaration.read('Thing', {
                  'kind': 'value',
                  'properties': {'p': property},
                })
                as TypeDeclarationValue)
            .properties)['p']!;

    List<ContractFault> faults(Map<String, Object?> property) =>
        (TypeDeclaration.read('Thing', {
                  'kind': 'value',
                  'properties': {'p': property},
                })
                as TypeDeclarationMalformed)
            .faults;

    test('when it declares every key, then each is read typed', () {
      // When
      final property = read({
        'type': 'string',
        'nullable': true,
        'relation': 'reference',
        'default': {'value': 'none', 'phase': 'business'},
        'immutable': true,
        'requiredWhen': {
          'winCondition': ['score'],
        },
        'absentWhen': {
          'winCondition': ['time', 'rounds'],
        },
        'minimumOf': 'minPlayers',
        'maximumOf': 'maxPlayers',
        'minLength': 1,
        'maxLength': 280,
        'minimum': 0,
        'maximum': BigInt.parse('123456789012345678901234567890'),
        'exclusiveMinimum': const DecimalNumber('0.5'),
        'exclusiveMaximum': 1.5,
        'multipleOf': const DecimalNumber('1e-2'),
        'minItems': 1,
        'maxItems': 10,
        'uniqueItems': true,
        'pattern': '^[a-z]+\$',
        'format': 'email',
        'maxSize': 1048576,
        'mediaTypes': ['application/pdf', 'image/*'],
        'description': 'A note.',
        'x-note': 'kept',
      });

      // Then
      expect(property.type, const TypeExpressionScalar(name: 'string'));
      expect((property.nullable, property.relation, property.immutable), (true, PropertyRelation.reference, true));
      expect((property.defaultValue!.value, property.defaultValue!.phase), ('none', PropertyDefaultPhase.business));
      expect(
        [property.requiredWhen!.property, property.requiredWhen!.members],
        [
          'winCondition',
          ['score'],
        ],
      );
      expect(
        [property.absentWhen!.property, property.absentWhen!.members],
        [
          'winCondition',
          ['time', 'rounds'],
        ],
      );
      expect((property.minimumOf, property.maximumOf), ('minPlayers', 'maxPlayers'));
      expect(
        property.constraints,
        const PropertyConstraints(
          minLength: 1,
          maxLength: 280,
          minimum: DecimalNumber('0'),
          maximum: DecimalNumber('123456789012345678901234567890'),
          exclusiveMinimum: DecimalNumber('0.5'),
          exclusiveMaximum: DecimalNumber('1.5'),
          multipleOf: DecimalNumber('1e-2'),
          minItems: 1,
          maxItems: 10,
          uniqueItems: true,
          pattern: r'^[a-z]+$',
          format: 'email',
        ),
      );
      expect(
        [property.maxSize, property.mediaTypes],
        [
          1048576,
          ['application/pdf', 'image/*'],
        ],
      );
      expect(property.description, 'A note.');
      expect(property.json['x-note'], 'kept');
    });

    test('when it declares only its type, then each other key is false, null or none', () {
      // When
      final property = read({'type': 'list<Line>'});

      // Then
      expect(
        [
          property.nullable,
          property.relation,
          property.defaultValue,
          property.immutable,
          property.requiredWhen,
          property.absentWhen,
          property.minimumOf,
          property.maximumOf,
          property.maxSize,
          property.mediaTypes,
          property.description,
        ],
        [false, null, null, false, null, null, null, null, null, null, null],
      );
      expect(property.constraints.isEmpty, isTrue);
    });

    test('when it is owned, or its default has another phase or a null value, then each is read', () {
      // When
      final owned = read({'type': 'list<Line>', 'relation': 'owned'});
      final decoded = read({
        'type': 'int32',
        'nullable': true,
        'default': {'value': null, 'phase': 'decode'},
      });
      final stored = read({
        'type': 'list<int32>',
        'default': {
          'value': [1, 2],
          'phase': 'storage',
        },
      });

      // Then
      expect(owned.relation, PropertyRelation.owned);
      expect((decoded.defaultValue!.value, decoded.defaultValue!.phase), (null, PropertyDefaultPhase.decode));
      expect(
        [stored.defaultValue!.value, stored.defaultValue!.phase],
        [
          [1, 2],
          PropertyDefaultPhase.storage,
        ],
      );
      expect('${decoded.defaultValue}', 'null at decode');
      expect('${stored.defaultValue}', '[1, 2] at storage');
    });

    test('when a rule on another property is printed, then it reads as the property and its members', () {
      // When
      final rule = read({
        'type': 'string',
        'nullable': true,
        'requiredWhen': {
          'winCondition': ['score', 'time'],
        },
      }).requiredWhen;

      // Then
      expect('$rule', 'winCondition: [score, time]');
    });

    test('when it is read from YAML, then its numeric bounds are exact as written', () {
      // Given
      final document = readText('''
types:
  Amount:
    kind: value
    properties:
      value: {type: decimal, minimum: 0.10, maximum: 1e3, multipleOf: 0.01, exclusiveMaximum: 99999999999999999999}
''', 'contract.yaml');

      // When
      final property = (Contract(document.root).types['Amount'] as TypeDeclarationValue).properties['value']!;

      // Then
      final constraints = property.constraints;
      expect(
        [constraints.minimum, constraints.maximum, constraints.multipleOf, constraints.exclusiveMaximum],
        const [
          DecimalNumber('0.10'),
          DecimalNumber('1e3'),
          DecimalNumber('0.01'),
          DecimalNumber('99999999999999999999'),
        ],
      );
    });

    test('when a key is not in its form, then the type is malformed at that key', () {
      // Given
      final cases = <String, Map<String, Object?>>{
        '/nullable: is no boolean': {'nullable': 'yes'},
        '/relation: is none of owned, reference: weak': {'relation': 'weak'},
        '/relation: is no string': {'relation': true},
        '/default: is no object': {'default': 'none'},
        '/default: has no value': {
          'default': {'phase': 'decode'},
        },
        '/default: has no phase': {
          'default': {'value': 1},
        },
        '/default/phase: is none of decode, business, storage: runtime': {
          'default': {'value': 1, 'phase': 'runtime'},
        },
        '/immutable: is no boolean': {'immutable': 1},
        '/requiredWhen: is no object': {
          'requiredWhen': ['score'],
        },
        '/requiredWhen: is no single property with its members': {'requiredWhen': <String, Object?>{}},
        '/absentWhen: is no single property with its members': {
          'absentWhen': {
            'a': ['x'],
            'b': ['y'],
          },
        },
        '/absentWhen/kind: is no list': {
          'absentWhen': {'kind': 'score'},
        },
        '/requiredWhen/kind/0: is no string': {
          'requiredWhen': {
            'kind': [1],
          },
        },
        '/minimumOf: is no string': {'minimumOf': 1},
        '/maximumOf: is no string': {'maximumOf': false},
        '/minLength: is no whole number from 0 to 2147483647': {'minLength': 1.5},
        '/maxLength: is no whole number from 0 to 2147483647': {'maxLength': '10'},
        '/minimum: is no number': {'minimum': '0'},
        '/maximum: is no number': {'maximum': double.infinity},
        '/exclusiveMinimum: is no number': {'exclusiveMinimum': double.nan},
        '/exclusiveMaximum: is no number': {'exclusiveMaximum': true},
        '/multipleOf: is no number': {'multipleOf': null},
        '/minItems: is no whole number from 0 to 2147483647': {'minItems': 'one'},
        '/maxItems: is no whole number from 0 to 2147483647': {'maxItems': 0.5},
        '/uniqueItems: is no boolean': {'uniqueItems': 'true'},
        '/pattern: is no string': {'pattern': 1},
        '/format: is no string': {'format': 1},
        '/maxSize: is no whole number from 1 to 2147483647': {'maxSize': '1MB'},
        '/mediaTypes: is no list': {'mediaTypes': 'image/*'},
        '/mediaTypes/1: is no string': {
          'mediaTypes': ['image/*', 1],
        },
        '/description: is no string': {'description': 1},
      };

      for (final MapEntry(key: fault, value: keys) in cases.entries) {
        // When
        final read = faults({'type': 'string', ...keys});

        // Then
        expect(read.map((fault) => '$fault'), ['/types/Thing/properties/p$fault'], reason: '$keys');
      }
    });

    test('when uniqueItems is true, then it is read; when it is false, then it is a fault', () {
      // When
      final declared = read({'type': 'list<string>', 'uniqueItems': true});
      final none = faults({'type': 'list<string>', 'uniqueItems': false});

      // Then
      expect(declared.constraints.uniqueItems, isTrue);
      expect(none, [const ContractFault('/types/Thing/properties/p/uniqueItems', 'is not true: false')]);
    });

    test('when it has no type and other faults, then it gives every fault, not only the first', () {
      // When
      final read = faults({'nullable': 'yes', 'relation': 'weak'});

      // Then
      expect(read, [
        const ContractFault('/types/Thing/properties/p', 'has no type'),
        const ContractFault('/types/Thing/properties/p/nullable', 'is no boolean'),
        const ContractFault('/types/Thing/properties/p/relation', 'is none of owned, reference: weak'),
      ]);
    });
  });

  group('given the constraints of a property', () {
    test('when two are compared, then they equal by each constraint, with the same hash code', () {
      // Given
      const one = PropertyConstraints(minLength: 1, pattern: 'x', minimum: DecimalNumber('0'));
      const same = PropertyConstraints(minLength: 1, pattern: 'x', minimum: DecimalNumber('0'));
      final others = [
        const PropertyConstraints(minLength: 2, pattern: 'x', minimum: DecimalNumber('0')),
        const PropertyConstraints(minLength: 1, pattern: 'x', minimum: DecimalNumber('0'), maxItems: 1),
        const PropertyConstraints(minLength: 1, pattern: 'y', minimum: DecimalNumber('0')),
        const PropertyConstraints(minLength: 1, pattern: 'x', minimum: DecimalNumber('0'), uniqueItems: true),
      ];

      // Then
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      for (final other in others) {
        expect(one, isNot(other));
      }
      expect(one, isNot('$one'));
      expect(one.isEmpty, isFalse);
      expect(const PropertyConstraints().isEmpty, isTrue);
    });
  });

  group('given the default or a rule of a property', () {
    test('when two defaults are compared, then they equal by their JSON value and phase, with the same hash code', () {
      // Given
      const map = PropertyDefault(
        JsonValue({
          'a': [1, 2],
          'b': null,
        }),
        PropertyDefaultPhase.decode,
      );
      const sameMap = PropertyDefault(
        JsonValue({
          'b': null,
          'a': [1, 2],
        }),
        PropertyDefaultPhase.decode,
      );

      // Then
      expect(map, sameMap);
      expect(map.hashCode, sameMap.hashCode);
      for (final other in [
        const PropertyDefault(
          JsonValue({
            'a': [1, 2],
            'b': null,
          }),
          PropertyDefaultPhase.storage,
        ),
        const PropertyDefault(
          JsonValue({
            'a': [1, 3],
            'b': null,
          }),
          PropertyDefaultPhase.decode,
        ),
        const PropertyDefault(
          JsonValue({
            'a': [1],
            'b': null,
          }),
          PropertyDefaultPhase.decode,
        ),
        const PropertyDefault(
          JsonValue({
            'a': [1, 2],
            'c': null,
          }),
          PropertyDefaultPhase.decode,
        ),
        const PropertyDefault(
          JsonValue({
            'a': [1, 2],
          }),
          PropertyDefaultPhase.decode,
        ),
        const PropertyDefault(JsonValue([1, 2]), PropertyDefaultPhase.decode),
      ]) {
        expect(map, isNot(other), reason: '$other');
      }
      // A default never equals what is no default, such as its text.
      expect(map == ('$map' as Object), isFalse);
      expect(
        const PropertyDefault(JsonValue('x'), PropertyDefaultPhase.business),
        const PropertyDefault(JsonValue('x'), PropertyDefaultPhase.business),
      );
    });

    test('when two rules are compared, then they equal by their property and members, with the same hash code', () {
      // Given
      const rule = PropertyCondition('winCondition', ['score', 'time']);
      const same = PropertyCondition('winCondition', ['score', 'time']);

      // Then
      expect(rule, same);
      expect(rule.hashCode, same.hashCode);
      expect(rule, isNot(const PropertyCondition('kind', ['score', 'time'])));
      expect(rule, isNot(const PropertyCondition('winCondition', ['time', 'score'])));
      expect(rule, isNot(const PropertyCondition('winCondition', ['score'])));
      expect(rule == ('$rule' as Object), isFalse);
    });
  });

  group('given a shape of the domain profile', () {
    test('when it declares every key, then each is read typed', () {
      // When
      final shapes = Contract(
        JsonObject({
          'shapes': {
            'CreateShipment': {
              'source': 'Shipment',
              'command': 'create',
              'description': 'Creates a shipment.',
              'properties': {
                'note': {'role': 'caller', 'maxLength': 140, 'pattern': '^[A-Z]', 'uniqueItems': true},
                'number': {'role': 'application', 'provider': 'nextNumber'},
                'owner': {'role': 'actor', 'via': 'ownerOf'},
                'warehouse': {'role': 'caller', 'as': 'identity'},
                'lines': {'role': 'caller', 'as': 'command', 'shape': 'CreateLine'},
                'carrier': {
                  'role': 'caller',
                  'as': ['identity', 'command'],
                  'shape': 'CreateCarrier',
                },
                'state': {'role': 'caller', 'as': 'value'},
              },
            },
            'PatchShipment': {
              'source': 'Shipment',
              'command': 'update',
              'strategy': 'merge-patch',
              'partial': true,
              'properties': {
                'note': {'role': 'caller'},
              },
            },
            'ReplaceShipment': {
              'source': 'Shipment',
              'command': 'update',
              'strategy': 'replace',
              'properties': <String, Object?>{},
            },
          },
        }),
      ).shapes;

      // Then
      final create = shapes['CreateShipment'] as Shape;
      expect((create.command, create.strategy, create.description), (ShapeCommand.create, null, 'Creates a shipment.'));
      final properties = create.properties;
      expect(
        properties['note']!.constraints,
        const PropertyConstraints(maxLength: 140, pattern: '^[A-Z]', uniqueItems: true),
      );
      expect((properties['number']!.role, properties['number']!.provider), (ShapeRole.application, 'nextNumber'));
      expect((properties['owner']!.role, properties['owner']!.via), (ShapeRole.actor, 'ownerOf'));
      expect(properties['warehouse']!.sentAs, [ShapeCallerForm.identity]);
      expect(
        [properties['lines']!.sentAs, properties['lines']!.shape],
        [
          [ShapeCallerForm.command],
          'CreateLine',
        ],
      );
      expect(properties['carrier']!.sentAs, [ShapeCallerForm.identity, ShapeCallerForm.command]);
      expect(properties['state']!.sentAs, [ShapeCallerForm.value]);
      final patch = shapes['PatchShipment'] as Shape;
      expect(
        (patch.command, patch.strategy, patch.partial),
        (ShapeCommand.update, ShapeUpdateStrategy.mergePatch, true),
      );
      expect((shapes['ReplaceShipment'] as Shape).strategy, ShapeUpdateStrategy.replace);
    });

    test('when it leaves out what it may, then each is null, none or sent as a value', () {
      // When
      final shape =
          ShapeDeclaration.read('ThingInput', {
                'source': 'Thing',
                'properties': {
                  'id': {'role': 'caller'},
                },
              })
              as Shape;

      // Then
      expect((shape.command, shape.strategy, shape.description, shape.partial), (null, null, null, false));
      final id = shape.properties['id']!;
      expect(
        [id.provider, id.via, id.shape, id.sentAs],
        [
          null,
          null,
          null,
          [ShapeCallerForm.value],
        ],
      );
      expect(id.constraints.isEmpty, isTrue);
    });

    test('when uniqueItems of a property is false, then the shape is malformed at uniqueItems', () {
      // When
      final shape = ShapeDeclaration.read('S', {
        'source': 'T',
        'properties': {
          'p': {'role': 'caller', 'uniqueItems': false},
        },
      });

      // Then
      expect((shape as ShapeDeclarationMalformed).faults, [
        const ContractFault('/shapes/S/properties/p/uniqueItems', 'is not true: false'),
      ]);
    });

    test('when a key is not in its form, then the shape is malformed at that key', () {
      // Given
      final shapeCases = <String, Map<String, Object?>>{
        '/command: is none of create, update: delete': {'command': 'delete'},
        '/strategy: is none of merge-patch, replace: patch': {'command': 'update', 'strategy': 'patch'},
        '/description: is no string': {'description': 1},
      };
      final propertyCases = <String, Map<String, Object?>>{
        '/provider: is no string': {'role': 'application', 'provider': 1},
        '/via: is no string': {'role': 'actor', 'via': 1},
        '/as: is none of value, identity, command: thing': {'role': 'caller', 'as': 'thing'},
        '/as/0: is none of identity, command: value': {
          'role': 'caller',
          'as': ['value', 'command'],
        },
        '/as/1: is no string': {
          'role': 'caller',
          'as': ['identity', 1],
        },
        '/as: is no form, nor a list of forms': {'role': 'caller', 'as': 3},
        '/shape: is no string': {'role': 'caller', 'as': 'command', 'shape': 1},
        '/maxLength: is no whole number from 0 to 2147483647': {'role': 'caller', 'maxLength': 'x'},
        '/minimum: is no number': {'role': 'caller', 'minimum': 'x'},
      };

      for (final MapEntry(key: fault, value: keys) in shapeCases.entries) {
        // When
        final shape = ShapeDeclaration.read('S', {'source': 'Thing', 'properties': <String, Object?>{}, ...keys});

        // Then
        expect((shape as ShapeDeclarationMalformed).faults.map((fault) => '$fault'), [
          '/shapes/S$fault',
        ], reason: '$keys');
      }

      for (final MapEntry(key: fault, value: property) in propertyCases.entries) {
        // When
        final shape = ShapeDeclaration.read('S', {
          'source': 'Thing',
          'properties': {'p': property},
        });

        // Then
        expect(
          (shape as ShapeDeclarationMalformed).faults.map((fault) => '$fault'),
          ['/shapes/S/properties/p$fault'],
          reason: '$property',
        );
      }
    });
  });
}
