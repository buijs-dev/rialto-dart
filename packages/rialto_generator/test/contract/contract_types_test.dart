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

/// The contract types of a contract: the properties of its types and shapes, and the property paths through them.
void main() {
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
      expect(properties!['id']!.type, const TypeExpressionScalar(name: 'uuid'));
    });

    test('when a projection takes its properties from a shape, then it has those the shape selects', () {
      // Given
      final contractTypes = ContractTypes(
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
              'ThingView': {
                'kind': 'projection',
                'source': 'ThingInput',
                'properties': ['id'],
              },
            },
            'shapes': {
              'ThingInput': {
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
      final properties = contractTypes.propertiesOf('ThingView');

      // Then
      expect(properties!['id']!.type, const TypeExpressionScalar(name: 'uuid'));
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
          const TypeExpressionScalar(name: 'string'),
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
