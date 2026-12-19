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

/// The edges of reading declarations: whole numbers at the bounds of an int, the less common forms of a subject, a
/// transition, a rest reference and a tiebreaker, value equality of the typed parts, and escaped names.
void main() {
  /// The operation `op` with [json].
  OperationDeclaration operation(Object? json) => OperationDeclaration.read('op', json);

  /// The faults of the operation `op` with [json]; empty when it is read.
  List<ContractFault> faultsOf(Object? json) => switch (operation(json)) {
    OperationDeclarationMalformed(:final faults) => faults,
    Operation() => const [],
  };

  group('given maxItems as a number', () {
    /// The maxItems of an output `list<Thing>` with [maxItems].
    int? maxItemsOf(Object? maxItems) =>
        ((operation({'output': 'list<Thing>', 'maxItems': maxItems}) as Operation).output as OperationOutputList)
            .maxItems;

    test('when it is a whole number at the edges of its range, from 1 to that of an int32, then it is read', () {
      // Given
      final cases = <Object, int>{
        1: 1,
        1.0: 1,
        2147483647: 2147483647,
        2147483647.0: 2147483647,
        BigInt.from(2147483647): 2147483647,
        const DecimalNumber('1.0'): 1,
        const DecimalNumber('2.147483647e9'): 2147483647,
      };

      for (final MapEntry(key: written, value: integer) in cases.entries) {
        // When
        final maxItems = maxItemsOf(written);

        // Then
        expect(maxItems, integer, reason: '$written');
      }
    });

    test('when it is just beyond its range, or beyond an int, then the operation is malformed at maxItems', () {
      // Given: just below and above the range, and 2^63 as a double, a decimal and a BigInt, beyond an int.
      final cases = <Object>[
        0,
        -0.0,
        -1,
        2147483648,
        const DecimalNumber('2147483648.0'),
        9223372036854775807.0,
        const DecimalNumber('9223372036854775808.0'),
        const DecimalNumber('-9223372036854775809.0'),
        BigInt.parse('9223372036854775808'),
        -1e19,
      ];

      for (final maxItems in cases) {
        // When
        final faults = faultsOf({'output': 'list<Thing>', 'maxItems': maxItems});

        // Then
        expect(faults, [const ContractFault('/operations/op/maxItems', 'is no whole number from 1 to 2147483647')]);
      }
    });

    test('when it is written in YAML as a hexadecimal, a tagged or an exponent number, then it is read as an int', () {
      for (final written in ['0x32', '0o62', '!!float 50', '!!float 50.0', '5.0e1', '500e-1']) {
        // Given
        final document = readText('op: {output: list<Thing>, maxItems: $written}\n', 'doc.yaml');

        // When
        final read = OperationDeclaration.read('op', document.at('/op'));

        // Then
        expect(((read as Operation).output as OperationOutputList).maxItems, 50, reason: written);
      }
    });

    test('when it is written in YAML as a quoted number or beyond a double, then the operation is malformed', () {
      for (final written in ['"50"', '!!str 50', '1e400', '.inf', '.nan', '0xFFFFFFFFFFFFFFFF']) {
        // Given
        final document = readText('op: {output: list<Thing>, maxItems: $written}\n', 'doc.yaml');

        // When
        final read = OperationDeclaration.read('op', document.at('/op'));

        // Then
        expect(read, isA<OperationDeclarationMalformed>(), reason: written);
      }
    });

    test('when maxItems holds null, then it is a fault and not taken as absent', () {
      // When
      final faults = faultsOf({'output': 'list<Thing>', 'maxItems': null});

      // Then
      expect(faults, [const ContractFault('/operations/op/maxItems', 'is no whole number from 1 to 2147483647')]);
    });
  });

  group('given the output of an operation', () {
    test('when it is a type, then it is one output; when it is a list of one, then a bare list with its maxItems', () {
      // When
      final single = operation({'output': 'Thing'}) as Operation;
      final list = operation({'output': 'list<Thing>', 'maxItems': 5}) as Operation;

      // Then
      expect(single.output, const OperationOutputType('Thing'));
      expect(list.output, const OperationOutputList('Thing', maxItems: 5));
    });

    test('when maxItems is given without a list output, then it is a fault, also of an output not in its form', () {
      // When
      final type = faultsOf({'output': 'Thing', 'maxItems': 5});
      final scalars = faultsOf({'output': 'list<string>', 'maxItems': 5});

      // Then
      expect(type, [const ContractFault('/operations/op/maxItems', 'is only for an output list<T>')]);
      expect(scalars, [
        const ContractFault('/operations/op/output', 'is no type, shape or list<T>: list<string>'),
      ]);
    });

    test('when it is a scalar, a nullable type, a set or a map, then it is no output an operation can have', () {
      for (final output in ['string', 'Thing?', 'set<Thing>', 'map<string, Thing>', 'list<Thing>?', 'List<Thing>']) {
        // When
        final faults = faultsOf({'output': output});

        // Then
        expect(faults, [
          ContractFault('/operations/op/output', 'is no type, shape or list<T>: $output'),
        ], reason: output);
      }
    });

    test('when it holds no string, then the fault says so', () {
      // When
      final faults = faultsOf({'output': 1});

      // Then
      expect(faults, [const ContractFault('/operations/op/output', 'is no string')]);
    });

    test('when two outputs are compared, then they equal by element and maxItems, and print as written', () {
      // Given
      final type = OperationOutputType('Thing'.toString());
      final list = OperationOutputList('Thing'.toString(), maxItems: 5);

      // When
      const sameType = OperationOutputType('Thing');
      const sameList = OperationOutputList('Thing', maxItems: 5);

      // Then
      expect(type, sameType);
      expect(type.hashCode, sameType.hashCode);
      expect(list, sameList);
      expect(list.hashCode, sameList.hashCode);

      for (final (output, other) in <(Object, Object)>[
        (type, const OperationOutputType('Other')),
        (list, const OperationOutputList('Thing')),
        (list, const OperationOutputList('Other', maxItems: 5)),
        (const OperationOutputType('Thing'), const OperationOutputList('Thing')),
      ]) {
        // When, then
        expect(output, isNot(other), reason: '$output against $other');
      }

      // When
      final printed = ('$type', '$list');

      // Then
      expect(printed, ('Thing', 'list<Thing>'));
    });
  });

  group('given the subject of an operation', () {
    test('when it is {type, by: actor}, then it is the entity of the verified principal', () {
      // When
      final read = operation({
        'subject': {'type': 'User', 'by': 'actor'},
      });

      // Then
      expect((read as Operation).subject, const OperationSubject('User', byActor: true));
      expect('${read.subject}', 'User by actor');
    });

    test('when it is an object without by or without type, then each missing key is a fault', () {
      // When
      final faults = faultsOf({'subject': <String, Object?>{}});

      // Then
      expect(faults, [
        const ContractFault('/operations/op/subject', 'has no type'),
        const ContractFault('/operations/op/subject', 'has no by'),
      ]);
    });

    test('when by is another string than actor, then the fault is at by', () {
      // When
      final faults = faultsOf({
        'subject': {'type': 'User', 'by': 'user'},
      });

      // Then
      expect(faults, [const ContractFault('/operations/op/subject/by', 'is not actor: user')]);
    });

    test('when by is not a string, then the fault is at by', () {
      // When
      final faults = faultsOf({
        'subject': {'type': 'User', 'by': true},
      });

      // Then
      expect(faults, [const ContractFault('/operations/op/subject/by', 'is no string')]);
    });

    test('when two subjects are compared, then they equal by type and by actor', () {
      // Given
      final subject = OperationSubject('User'.toString());

      // When
      const same = OperationSubject('User');

      // Then
      expect(subject, same);
      expect(subject.hashCode, same.hashCode);

      for (final other in [const OperationSubject('User', byActor: true), const OperationSubject('Other')]) {
        // When, then
        expect(subject, isNot(other), reason: '$other');
      }

      // When
      final printed = '$subject';

      // Then
      expect(printed, 'User');
    });
  });

  group('given the transition of an operation', () {
    test('when a rule misses its type or its rule, or has more than one dot, then it is no <Type>.<rule>', () {
      for (final written in ['', '.', 'Thing', '.close', 'Thing.', 'Thing..close', 'a.b.c']) {
        // When
        final faults = faultsOf({'transition': written});

        // Then
        expect(faults, [ContractFault('/operations/op/transition', 'is no <Type>.<rule>: $written')], reason: written);
      }
    });

    test('when it is neither a rule nor an object, then the fault names both forms', () {
      for (final written in [
        1,
        true,
        null,
        const ['Thing.close'],
      ]) {
        // When
        final faults = faultsOf({'transition': written});

        // Then
        expect(
          faults,
          [const ContractFault('/operations/op/transition', 'is no <Type>.<rule>, nor {select, rules}')],
          reason: '$written',
        );
      }
    });

    test('when a select transition has no rules, or rules that are no object, then each is a fault', () {
      // When
      final missing = faultsOf({
        'transition': {'select': '/state'},
      });
      final wrong = faultsOf({
        'transition': {'select': 1, 'rules': 'Thing.close'},
      });

      // Then
      expect(missing, [const ContractFault('/operations/op/transition', 'has no rules')]);
      expect(wrong, [
        const ContractFault('/operations/op/transition/select', 'is no string'),
        const ContractFault('/operations/op/transition/rules', 'is no object'),
      ]);
    });

    test('when a rule of a select transition is no string, then the fault is at that rule', () {
      // When
      final faults = faultsOf({
        'transition': {
          'select': '/state',
          'rules': {'open': 'Thing.open', 'close': 1},
        },
      });

      // Then
      expect(faults, [const ContractFault('/operations/op/transition/rules/close', 'is no string')]);
    });

    test('when a select transition has empty rules, then the operation is malformed at its rules', () {
      // When
      final faults = faultsOf({
        'transition': {'select': '/state', 'rules': <String, Object?>{}},
      });

      // Then
      expect(faults, [const ContractFault('/operations/op/transition/rules', 'has fewer than 1')]);
    });

    test('when select transitions differ only in the order of their rules, then they are equal', () {
      // Given
      const first = OperationTransitionSelect('/s', {
        'a': OperationTransitionRule('T', 'x'),
        'b': OperationTransitionRule('T', 'y'),
      });

      // When
      const second = OperationTransitionSelect('/s', {
        'b': OperationTransitionRule('T', 'y'),
        'a': OperationTransitionRule('T', 'x'),
      });

      // Then
      expect(first, second);
      expect(first.hashCode, second.hashCode);

      for (final other in <Object>[
        const OperationTransitionSelect('/other', {
          'a': OperationTransitionRule('T', 'x'),
          'b': OperationTransitionRule('T', 'y'),
        }),
        const OperationTransitionSelect('/s', {
          'a': OperationTransitionRule('T', 'x'),
          'b': OperationTransitionRule('T', 'z'),
        }),
        const OperationTransitionSelect('/s', {
          'a': OperationTransitionRule('T', 'x'),
          'c': OperationTransitionRule('T', 'y'),
        }),
        const OperationTransitionRule('T', 'x'),
      ]) {
        // When, then
        expect(first, isNot(other), reason: '$other');
      }
    });

    test('when two rules are compared, then they equal by type and rule', () {
      // Given
      final rule = OperationTransitionRule('Thing'.toString(), 'close');

      // When
      const same = OperationTransitionRule('Thing', 'close');

      // Then
      expect(rule, same);
      expect(rule.hashCode, same.hashCode);

      for (final other in [
        const OperationTransitionRule('Thing', 'open'),
        const OperationTransitionRule('Other', 'close'),
      ]) {
        // When, then
        expect(rule, isNot(other), reason: '$other');
      }
    });
  });

  group('given the rest of an operation', () {
    test('when a reference has an empty location, then it is read; when it has no source, then it is a fault', () {
      // When
      final empty = operation({'rest': 'api#'});
      final faults = faultsOf({'rest': '#/paths'});

      // Then
      expect((empty as Operation).rest, {'api': 'api#'});
      expect(faults, [const ContractFault('/operations/op/rest', 'is no reference <source>#<location>: #/paths')]);
    });

    test('when it is an empty object, then the operation is malformed at its rest', () {
      // When
      final faults = faultsOf({'rest': <String, Object?>{}});

      // Then
      expect(faults, [const ContractFault('/operations/op/rest', 'has fewer than 1')]);
    });

    test('when a location holds a second #, then the source is what comes before the first', () {
      // When
      final read = operation({'rest': 'api#/a#b'});

      // Then
      expect((read as Operation).rest, {'api': 'api#/a#b'});
    });
  });

  group('given the handler of an operation', () {
    test('when it is authored, then the operation has an authored handler', () {
      // When
      final read = operation({'handler': 'authored'});

      // Then
      expect((read as Operation).authoredHandler, isTrue);
    });

    test('when it is authored in another case or is no string, then it is a fault', () {
      // When
      final upper = faultsOf({'handler': 'Authored'});
      final number = faultsOf({'handler': 1});

      // Then
      expect(upper, [const ContractFault('/operations/op/handler', 'is not authored: Authored')]);
      expect(number, [const ContractFault('/operations/op/handler', 'is no string')]);
    });
  });

  group('given a tiebreaker', () {
    const pointer = '/list/tiebreaker';

    test('when it is an object without direction, then it is a fault; only the field alone is ascending', () {
      // When
      final object = TiebreakerDeclaration.read(pointer, {'field': 'id'});
      final field = TiebreakerDeclaration.read(pointer, 'id');

      // Then
      expect((object as TiebreakerDeclarationMalformed).faults, [const ContractFault(pointer, 'has no direction')]);
      expect(field, const Tiebreaker(field: 'id', direction: TiebreakerSortDirection.asc));
    });

    test('when its direction is written in another case or is no string, then it is a fault at direction', () {
      // When
      final upper = TiebreakerDeclaration.read(pointer, {'field': 'id', 'direction': 'ASC'});
      final number = TiebreakerDeclaration.read(pointer, {'field': 'id', 'direction': 1});

      // Then
      expect((upper as TiebreakerDeclarationMalformed).faults, [
        const ContractFault('$pointer/direction', 'is none of asc, desc: ASC'),
      ]);
      expect((number as TiebreakerDeclarationMalformed).faults, [
        const ContractFault('$pointer/direction', 'is no string'),
      ]);
    });

    test('when it is no member name, written alone or as an object, then it is malformed at its field', () {
      // When
      final alone = TiebreakerDeclaration.read(pointer, '');
      final inObject = TiebreakerDeclaration.read(pointer, {'field': 'Id', 'direction': 'asc'});

      // Then
      expect((alone as TiebreakerDeclarationMalformed).faults, [const ContractFault(pointer, 'is no member name: ')]);
      expect((inObject as TiebreakerDeclarationMalformed).faults, [
        const ContractFault('$pointer/field', 'is no member name: Id'),
      ]);
    });

    test('when two tiebreakers are compared, then they equal by field and direction, and print both', () {
      // Given
      final tiebreaker = Tiebreaker(field: 'id'.toString(), direction: TiebreakerSortDirection.desc);

      // When
      const same = Tiebreaker(field: 'id', direction: TiebreakerSortDirection.desc);

      // Then
      expect(tiebreaker, same);
      expect(tiebreaker.hashCode, same.hashCode);

      for (final other in [
        const Tiebreaker(field: 'id'),
        const Tiebreaker(field: 'name', direction: TiebreakerSortDirection.desc),
      ]) {
        // When, then
        expect(tiebreaker, isNot(other), reason: '$other');
      }

      // When
      final printed = ('$tiebreaker', '${const Tiebreaker(field: 'id')}');

      // Then
      expect(printed, ('id desc', 'id asc'));
    });
  });

  group('given a declaration whose name holds a / or a ~', () {
    test('when it is malformed, then the pointer of each fault escapes the name (RFC 6901)', () {
      // When
      final operationFaults = (OperationDeclaration.read('a/b~c', 1) as OperationDeclarationMalformed).faults;
      final eventFaults = (EventDeclaration.read('~/', 1) as EventDeclarationMalformed).faults;
      final shapeFaults = (ShapeDeclaration.read('x/y', 1) as ShapeDeclarationMalformed).faults;
      final typeFaults = (TypeDeclaration.read('~1', 1) as TypeDeclarationMalformed).faults;

      // Then
      expect(operationFaults.single.pointer, '/operations/a~1b~0c');
      expect(eventFaults.single.pointer, '/events/~0~1');
      expect(shapeFaults.single.pointer, '/shapes/x~1y');
      expect(typeFaults.single.pointer, '/types/~01');
      expect(LocatedDocument.segment('a/b~c'), 'a~1b~0c');
    });

    test('when a property name holds a /, then the faults at and below it escape it as well', () {
      // When
      final type = TypeDeclaration.read('Thing', {
        'kind': 'value',
        'properties': {
          'a/b': {'type': 'nope'},
        },
      });

      // Then
      expect((type as TypeDeclarationMalformed).faults, [
        const ContractFault('/types/Thing/properties/a~1b/type', 'is no type expression: nope'),
        const ContractFault('/types/Thing/properties/a~1b', 'is no member name: a/b'),
      ]);
    });
  });

  group('given a value type that wraps a scalar', () {
    test('when the scalar is one a value can wrap, then it is read typed', () {
      for (final (written, scalar) in [
        ('string', const TypeExpressionScalar(name: 'string')),
        ('json', const TypeExpressionScalar(name: 'json')),
        ('decimal(1,0)', const TypeExpressionScalar(name: 'decimal', precision: 1, scale: 0)),
        ('decimal(38,38)', const TypeExpressionScalar(name: 'decimal', precision: 38, scale: 38)),
      ]) {
        // When
        final type = TypeDeclaration.read('Code', {'kind': 'value', 'wraps': written});

        // Then
        expect((type as TypeDeclarationValue).wraps, scalar, reason: written);
      }
    });

    test('when it wraps binary, a collection, a named type or no type, then it is malformed at wraps', () {
      for (final written in ['binary', 'list<string>', 'Thing', 'decimal(2,3)', 'String']) {
        // When
        final type = TypeDeclaration.read('Code', {'kind': 'value', 'wraps': written});

        // Then
        expect(
          (type as TypeDeclarationMalformed).faults,
          [ContractFault('/types/Code/wraps', 'is no scalar a value can wrap: $written')],
          reason: written,
        );
      }
    });
  });

  group('given an enum or a union not in its form', () {
    test('when an enum has no members, or members that are no strings, then each is a fault', () {
      // When
      final missing = TypeDeclaration.read('Size', {'kind': 'enum'});
      final numbers = TypeDeclaration.read('Size', {
        'kind': 'enum',
        'members': ['small', 1, 2.5],
      });

      // Then
      expect((missing as TypeDeclarationMalformed).faults, [const ContractFault('/types/Size', 'has no members')]);
      expect((numbers as TypeDeclarationMalformed).faults, [
        const ContractFault('/types/Size/members/1', 'is no string'),
        const ContractFault('/types/Size/members/2', 'is no string'),
      ]);
    });

    test('when an enum has no members at all, then it is malformed at its members', () {
      // When
      final type = TypeDeclaration.read('Size', {'kind': 'enum', 'members': <Object?>[]});

      // Then
      expect((type as TypeDeclarationMalformed).faults, [
        const ContractFault('/types/Size/members', 'has fewer than 1'),
      ]);
    });

    test('when a union has a variant that is no string, then the fault is at that variant', () {
      // When
      final type = TypeDeclaration.read('Any', {
        'kind': 'union',
        'discriminator': 'kind',
        'variants': {'a': 'A', 'b': 2},
      });

      // Then
      expect((type as TypeDeclarationMalformed).faults, [const ContractFault('/types/Any/variants/b', 'is no string')]);
    });

    test('when the kind is no string, then the fault is at kind', () {
      // When
      final type = TypeDeclaration.read('Thing', {'kind': 1});

      // Then
      expect((type as TypeDeclarationMalformed).faults, [const ContractFault('/types/Thing/kind', 'is no string')]);
    });

    test('when a value wraps no string, then the fault is at wraps', () {
      // When
      final type = TypeDeclaration.read('Code', {'kind': 'value', 'wraps': 1});

      // Then
      expect((type as TypeDeclarationMalformed).faults, [const ContractFault('/types/Code/wraps', 'is no string')]);
    });

    test('when a projection has no properties, then the fault is at the projection', () {
      // When
      final type = TypeDeclaration.read('View', {'kind': 'projection', 'source': 'Thing'});

      // Then
      expect((type as TypeDeclarationMalformed).faults, [const ContractFault('/types/View', 'has no properties')]);
    });
  });

  group('given a shape that is its own source', () {
    test('when a path is resolved through it, then it resolves to nothing instead of going round', () {
      // Given
      final types = ContractTypes(
        Contract(
          JsonObject({
            'shapes': {
              'Self': {
                'source': 'Self',
                'properties': {
                  'id': {'role': 'caller'},
                },
              },
            },
          }),
        ),
      );

      // When
      final resolved = types.resolvePath('Self', 'id');

      // Then
      expect(resolved, isNull);
      expect(types.propertiesOf('Self'), isNull);
    });
  });

  group('given two contract faults', () {
    test('when they have the same pointer and message, then they are equal, with the same hash code', () {
      // Given
      final fault = ContractFault('/a'.toString(), 'is no string');

      // When
      const same = ContractFault('/a', 'is no string');

      // Then
      expect(fault, same);
      expect(fault.hashCode, same.hashCode);

      for (final other in [const ContractFault('/b', 'is no string'), const ContractFault('/a', 'is no object')]) {
        // When, then
        expect(fault, isNot(other), reason: '$other');
      }

      // When
      final printed = '$fault';

      // Then
      expect(printed, '/a: is no string');
    });
  });
}
