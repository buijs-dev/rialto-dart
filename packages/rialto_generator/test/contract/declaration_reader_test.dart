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
import 'package:rialto_generator/src/contract/contract_terms.dart';
import 'package:rialto_generator/src/contract/declaration_reader.dart';
import 'package:rialto_generator/src/json/json_pointer.dart';
import 'package:test/test.dart';

/// The reads of [DeclarationReader] that the declarations build on, read through [readDeclaration].
void main() {
  /// What [read] gives of [value], and the faults it records.
  (Object? read, List<ContractFault> faults) readOf(
    Map<Object?, Object?> value,
    Object? Function(DeclarationReader reader) read,
  ) {
    Object? result;
    var faults = const <ContractFault>[];
    readDeclaration<Object>(
      pointer: const JsonPointer('/d'),
      value: value,
      read: (reader) {
        result = read(reader);
        return reader;
      },
      malformed: (found) => faults = found,
    );
    return (result, faults);
  }

  group('given an object whose keys are read each', () {
    test('when two keys have the same text, then the whole reads as null, with the faults of both entries', () {
      // Given
      final value = <Object?, Object?>{
        'm': <Object?, Object?>{2: 123, '2': 'b'},
      };

      // When
      final (read, faults) = readOf(value, (reader) => reader.stringMap(key: const ContractKey('m')));

      // Then
      expect(read, isNull);
      expect(faults, [
        const ContractFault('/d/m', 'has a key twice by its text'),
        const ContractFault('/d/m/2', 'is no string'),
      ]);
    });

    test('when every key is read, then it gives each, and records no fault', () {
      // When
      final (read, faults) = readOf({
        'm': {'a': 'x', 'b': 'y'},
      }, (reader) => reader.stringMap(key: const ContractKey('m')));

      // Then
      expect(read, {'a': 'x', 'b': 'y'});
      expect(faults, isEmpty);
    });
  });

  group('given a reference', () {
    test('when it is <source>#<location>, then it is read as written', () {
      // When
      final (read, faults) = readOf({
        'r': 'api#/paths',
      }, (reader) => reader.string(const ContractKey('r'), ContractTextForm.externalRef));

      // Then
      expect(read, 'api#/paths');
      expect(faults, isEmpty);
    });

    test('when it names no source, then it is a fault at its key', () {
      for (final text in ['/paths', '#/paths']) {
        // When
        final (read, faults) = readOf({
          'r': text,
        }, (reader) => reader.string(const ContractKey('r'), ContractTextForm.externalRef));

        // Then
        expect(read, isNull, reason: text);
        expect(faults, [ContractFault('/d/r', 'is no reference <source>#<location>: $text')], reason: text);
      }
    });
  });

  group('given a whole number', () {
    test('when it is an int, a BigInt, a double or a decimal number that fits an int, then it gives that int', () {
      for (final value in [50, BigInt.from(50), 50.0, const DecimalNumber('5e1')]) {
        // When
        final (read, faults) = readOf({'n': value}, (reader) => reader.integer(const ContractKey('n')));

        // Then
        expect(read, 50, reason: '$value');
        expect(faults, isEmpty, reason: '$value');
      }
    });

    test('when it is at the edges of its range, then it is read; when it is beyond them, then it is a fault', () {
      for (final (value, minimum) in [(0, 0), (2147483647, 0), (1, 1)]) {
        // When
        final (read, faults) = readOf({'n': value}, (reader) => reader.integer(const ContractKey('n'), minimum));

        // Then
        expect(read, value, reason: '$value');
        expect(faults, isEmpty, reason: '$value');
      }

      for (final (value, minimum) in [(-1, 0), (2147483648, 0), (0, 1)]) {
        // When
        final (read, faults) = readOf({'n': value}, (reader) => reader.integer(const ContractKey('n'), minimum));

        // Then
        expect(read, isNull, reason: '$value');
        expect(faults, [ContractFault('/d/n', 'is no whole number from $minimum to 2147483647')], reason: '$value');
      }
    });
  });
}
