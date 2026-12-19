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

/// The entries of `mappings`, read typed: what the mapping profile declares.
void main() {
  group('given the mappings of a contract', () {
    test('when an entry declares every key, then its own keys are read typed', () {
      // When
      final mapping = readEveryKey();

      // Then
      expect(
        (mapping.source, mapping.target, mapping.direction),
        ('api#/components/schemas/Shipment', 'Shipment', MappingDirection.both),
      );
      expect(mapping.ignore, ['legacyReference']);
      expect(mapping.variants, {'person': 'individual', 'company': 'organisation'});
      expect(mapping.json['x-note'], 'kept');
    });

    test('when an entry declares every key, then the keys of each property are read typed', () {
      // When
      final mapping = readEveryKey();

      // Then
      final properties = mapping.properties;
      expect(properties.keys, [
        'state',
        'note',
        'createdAt',
        'tags',
        'priority',
        'loadout.attributes',
        'carrier',
        'summary',
        'etag',
        'noteSet',
      ]);
      final state = properties['state']!;
      expect(state.members, {'draft': 'draft', 'approved': 'approved'});
      expect((state.fallback, state.onDuplicate), ('draft', MappingDuplicatePolicy.keepFirst));
      expect(properties['note']!.source, const MappingSourcePath('deliveryNote'));
      expect(
        properties['createdAt']!.converter,
        const MappingConverter(
          toTarget: 'parseInstant',
          toSource: 'formatInstant',
          nulls: MappingConverterNulls.pass,
          scope: MappingConverterScope.whole,
        ),
      );
      expect(
        properties['tags']!.converter,
        const MappingConverter(
          toTarget: 'parseTag',
          nulls: MappingConverterNulls.skip,
          scope: MappingConverterScope.element,
        ),
      );
      expect(properties['priority']!.keepUnknown, isTrue);
      expect(properties['loadout.attributes']!.source, const MappingSourcePath('loadoutAttributes'));
      expect(properties['carrier']!.source, const MappingSourceForm('carrierId', 'newCarrier'));
      expect(properties['summary']!.custom, isTrue);
      expect(properties['etag']!.storedVersion, isTrue);
      expect(properties['noteSet']!.presence, 'note');
    });

    test('when an entry leaves out what it may, then each is false, null or empty, and a duplicate rejects', () {
      // When
      final mapping =
          MappingDeclaration.read(0, {
                'source': 'Thing',
                'target': 'api#/components/schemas/Thing',
                'direction': 'toSource',
                'properties': {'id': <String, Object?>{}},
              })
              as Mapping;
      final bare = MappingDeclaration.read(1, {'source': 'A', 'target': 'B', 'direction': 'toTarget'}) as Mapping;

      // Then
      expect(mapping.direction, MappingDirection.toSource);
      final id = mapping.properties['id']!;
      expect(
        [id.source, id.converter, id.custom, id.storedVersion, id.presence, id.members, id.fallback],
        [null, null, false, false, null, isEmpty, null],
      );
      expect((id.keepUnknown, id.onDuplicate), (false, MappingDuplicatePolicy.reject));
      expect(bare.direction, MappingDirection.toTarget);
      expect([bare.properties, bare.ignore, bare.variants], everyElement(isEmpty));
    });

    test('when the entries are read, then they are read once and cannot be changed', () {
      // Given
      final contract = Contract(
        JsonObject({
          'mappings': [
            {'source': 'A', 'target': 'B', 'direction': 'both'},
          ],
        }),
      );

      // When
      final mappings = contract.mappings;

      // Then
      expect(identical(mappings, contract.mappings), isTrue);
      expect(() => contract.mappings.clear(), throwsUnsupportedError);
      expect(contract.faults, isEmpty);
    });

    test('when an entry is not in its form, then it is malformed, and the contract gives its faults', () {
      // Given
      final contract = Contract(
        JsonObject({
          'mappings': [
            {'source': 'A', 'target': 'B', 'direction': 'both'},
            'A to B',
            <String, Object?>{},
            {'source': 1, 'target': 'B', 'direction': 'sideways'},
          ],
        }),
      );

      // When
      final faults = contract.faults;

      // Then
      expect(contract.mappings.map((mapping) => mapping.runtimeType), [
        Mapping,
        MappingDeclarationMalformed,
        MappingDeclarationMalformed,
        MappingDeclarationMalformed,
      ]);
      expect(faults, [
        const ContractFault('/mappings/1', 'is no object'),
        const ContractFault('/mappings/2', 'has no source'),
        const ContractFault('/mappings/2', 'has no target'),
        const ContractFault('/mappings/2', 'has no direction'),
        const ContractFault('/mappings/3/source', 'is no string'),
        const ContractFault('/mappings/3/direction', 'is none of toTarget, toSource, both: sideways'),
      ]);
      expect((contract.mappings[1] as MappingDeclarationMalformed).json, isEmpty);
    });

    test('when mappings is no list, then it is a fault, and there are none', () {
      // Given
      final contract = Contract(JsonObject({'mappings': <String, Object?>{}}));

      // When
      final faults = contract.faults;

      // Then
      expect(faults, [const ContractFault('/mappings', 'is no list')]);
      expect(contract.mappings, isEmpty);
    });

    test('when a key of an entry is not in its form, then the entry is malformed at that key', () {
      // Given
      final entryCases = <String, Map<String, Object?>>{
        '/properties: is no object': {'properties': <Object?>[]},
        '/properties/p: is no object': {
          'properties': {'p': 'q'},
        },
        '/ignore: is no list': {'ignore': 'legacy'},
        '/ignore/0: is no string': {
          'ignore': [1],
        },
        '/variants: is no object': {'variants': <Object?>[]},
        '/variants/a: is no string': {
          'variants': {'a': 1},
        },
      };
      final propertyCases = <String, Map<String, Object?>>{
        '/source: is no path, nor {identity, command}': {'source': 1},
        '/source: has no command': {
          'source': {'identity': 'id'},
        },
        '/source/identity: is no string': {
          'source': {'identity': 1, 'command': 'c'},
        },
        '/converter: is no object': {'converter': 'parse'},
        '/converter/toTarget: is no string': {
          'converter': {'toTarget': 1},
        },
        '/converter/toSource: is no string': {
          'converter': {'toSource': 1},
        },
        '/converter/nulls: is none of pass, skip: keep': {
          'converter': {'toTarget': 'f', 'nulls': 'keep'},
        },
        '/converter/scope: is none of whole, element: each': {
          'converter': {'toTarget': 'f', 'scope': 'each'},
        },
        '/custom: is no boolean': {'custom': 'yes'},
        '/version: is not stored: latest': {'version': 'latest'},
        '/presence: is no string': {'presence': true},
        '/members: is no object': {
          'members': ['a'],
        },
        '/members/a: is no string': {
          'members': {'a': 1},
        },
        '/fallback: is no string': {'fallback': 1},
        '/unknown: is not keep: drop': {'unknown': 'drop'},
        '/onDuplicate: is none of reject, keepFirst: keepLast': {'onDuplicate': 'keepLast'},
      };

      for (final MapEntry(key: fault, value: keys) in entryCases.entries) {
        // When
        final mapping = MappingDeclaration.read(0, {'source': 'A', 'target': 'B', 'direction': 'both', ...keys});

        // Then
        expect((mapping as MappingDeclarationMalformed).faults.map((fault) => '$fault'), [
          '/mappings/0$fault',
        ], reason: '$keys');
      }

      for (final MapEntry(key: fault, value: property) in propertyCases.entries) {
        // When
        final mapping = MappingDeclaration.read(2, {
          'source': 'A',
          'target': 'B',
          'direction': 'both',
          'properties': {'p': property},
        });

        // Then
        expect(
          (mapping as MappingDeclarationMalformed).faults.map((fault) => '$fault'),
          ['/mappings/2/properties/p$fault'],
          reason: '$property',
        );
      }
    });
  });

  group('given a key of a property mapping that holds one constant', () {
    /// The faults of the mapping `0` with the property `p` declared as [property]; empty when it is read.
    List<ContractFault> faultsOf(Map<String, Object?> property) => switch (MappingDeclaration.read(0, {
      'source': 'A',
      'target': 'B',
      'direction': 'both',
      'properties': {'p': property},
    })) {
      MappingDeclarationMalformed(:final faults) => faults,
      Mapping() => const [],
    };

    test('when custom is true, then it is read; when it is false, then it is a fault', () {
      // When
      final declared = faultsOf({'custom': true});
      final none = faultsOf({'custom': false});

      // Then
      expect(declared, isEmpty);
      expect(none, [const ContractFault('/mappings/0/properties/p/custom', 'is not true: false')]);
    });

    test('when version is stored or unknown is keep, then it is read; otherwise it is a fault', () {
      for (final (key, value) in [('version', 'stored'), ('unknown', 'keep')]) {
        // When
        final declared = faultsOf({key: value});
        final other = faultsOf({key: 'other'});
        final boolean = faultsOf({key: true});

        // Then
        expect(declared, isEmpty, reason: key);
        expect(other, [ContractFault('/mappings/0/properties/p/$key', 'is not $value: other')], reason: key);
        expect(boolean, [ContractFault('/mappings/0/properties/p/$key', 'is no string')], reason: key);
      }
    });
  });

  group('given the source of a property mapping', () {
    test('when two are compared, then they equal by their paths, with the same hash code, and print as written', () {
      // Given
      const path = MappingSourcePath('deliveryNote');
      const forms = MappingSourceForm('carrierId', 'newCarrier');

      // Then
      expect(path, const MappingSourcePath('deliveryNote'));
      expect(path.hashCode, const MappingSourcePath('deliveryNote').hashCode);
      expect(path, isNot(const MappingSourcePath('note')));
      expect(path, isNot(forms));
      expect('$path', 'deliveryNote');
      expect(forms, const MappingSourceForm('carrierId', 'newCarrier'));
      expect(forms.hashCode, const MappingSourceForm('carrierId', 'newCarrier').hashCode);
      expect(forms, isNot(const MappingSourceForm('carrierId', 'other')));
      expect(forms, isNot(path));
      expect('$forms', '{identity: carrierId, command: newCarrier}');
    });
  });

  group('given a converter', () {
    /// The mapping `0` with the property mappings [properties].
    MappingDeclaration mappingOf(Map<String, Object?> properties) => MappingDeclaration.read(0, {
      'source': 'A',
      'target': 'B',
      'direction': 'both',
      'properties': properties,
    });

    test(
      'when it declares neither toTarget nor toSource, then it is a fault; when it declares one, then it is read',
      () {
        // When
        final none = mappingOf({
          'p': {
            'converter': {'nulls': 'pass'},
          },
        });
        final toTarget = mappingOf({
          'p': {
            'converter': {'toTarget': 'parse'},
          },
        });
        final toSource = mappingOf({
          'p': {
            'converter': {'toSource': 'format'},
          },
        });

        // Then
        expect((none as MappingDeclarationMalformed).faults, [
          const ContractFault('/mappings/0/properties/p/converter', 'has neither toTarget nor toSource'),
        ]);
        expect((toTarget as Mapping).properties['p']!.converter, const MappingConverter(toTarget: 'parse'));
        expect((toSource as Mapping).properties['p']!.converter, const MappingConverter(toSource: 'format'));
      },
    );

    test('when it declares no null policy or scope, then nulls is skip and scope is left to the generator', () {
      // When
      final mapping =
          mappingOf({
                'p': {
                  'converter': {'toTarget': 'parse'},
                },
                'q': {
                  'converter': {'toTarget': 'parse', 'nulls': 'pass', 'scope': 'whole'},
                },
              })
              as Mapping;

      // Then
      final p = mapping.properties['p']!.converter!;
      expect([p.nulls, p.scope], [MappingConverterNulls.skip, null]);
      expect(p, const MappingConverter(toTarget: 'parse', nulls: MappingConverterNulls.skip));
      final q = mapping.properties['q']!.converter!;
      expect([q.nulls, q.scope], [MappingConverterNulls.pass, MappingConverterScope.whole]);
    });

    test('when two are compared, then they equal by each key, with the same hash code, and print as written', () {
      // Given
      const converter = MappingConverter(toTarget: 'parse', nulls: MappingConverterNulls.pass);

      // Then
      expect(converter, const MappingConverter(toTarget: 'parse', nulls: MappingConverterNulls.pass));
      expect(converter.hashCode, const MappingConverter(toTarget: 'parse', nulls: MappingConverterNulls.pass).hashCode);
      expect(converter, isNot(const MappingConverter(toTarget: 'parse')));
      expect(
        converter,
        isNot(
          const MappingConverter(
            toTarget: 'parse',
            nulls: MappingConverterNulls.pass,
            scope: MappingConverterScope.whole,
          ),
        ),
      );
      expect(converter, isNot('parse'));
      expect('$converter', '{toTarget: parse, toSource: null, nulls: pass, scope: null}');
      expect(
        '${const MappingConverter(toSource: 'format', scope: MappingConverterScope.element)}',
        '{toTarget: null, toSource: format, nulls: skip, scope: element}',
      );
    });
  });
}

/// The single mapping of a contract whose entry declares every key.
Mapping readEveryKey() {
  final document = readText('''
mappings:
- source: api#/components/schemas/Shipment
  target: Shipment
  direction: both
  properties:
    state:
      members: {draft: draft, approved: approved}
      fallback: draft
      onDuplicate: keepFirst
    note:
      source: deliveryNote
    createdAt:
      converter: {toTarget: parseInstant, toSource: formatInstant, nulls: pass, scope: whole}
    tags:
      converter: {toTarget: parseTag, nulls: skip, scope: element}
    priority:
      unknown: keep
    loadout.attributes:
      source: loadoutAttributes
    carrier:
      source: {identity: carrierId, command: newCarrier}
    summary:
      custom: true
    etag:
      version: stored
    noteSet:
      presence: note
  ignore: [legacyReference]
  variants: {person: individual, company: organisation}
  x-note: kept
''', 'contract.yaml');

  return Contract(document.root).mappings.single as Mapping;
}
