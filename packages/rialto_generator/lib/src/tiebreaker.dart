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

import 'contract_fault.dart';
import 'contract_terms.dart';
import 'declaration_reader.dart';

/// The tiebreaker of a sort (Q1.3), read in the form the specification gives it: a field name, or
/// `{field, direction}`; a [MalformedTiebreaker] when it is in neither form.
sealed class TiebreakerDeclaration {
  const TiebreakerDeclaration();

  /// The tiebreaker [value], at [pointer] in the contract.
  factory TiebreakerDeclaration.read(String pointer, Object? value) {
    if (value is String) {
      return Tiebreaker(field: value);
    }

    if (value is! Map) {
      return MalformedTiebreaker(
        faults: List.unmodifiable([ContractFault(pointer, 'is no field, nor {field, direction}')]),
      );
    }

    return readDeclaration(
      pointer: pointer,
      value: value,
      read: Tiebreaker._read,
      malformed: (faults) => MalformedTiebreaker(faults: faults),
    );
  }
}

/// The field a sort falls back on, and its direction: ascending when it declares none (Q1.3).
final class Tiebreaker extends TiebreakerDeclaration {
  final String field;
  final SortDirection direction;

  const Tiebreaker({
    required this.field,
    this.direction = SortDirection.asc,
  });

  static Tiebreaker? _read(DeclarationReader tiebreaker) {
    final field = tiebreaker.string(Key.field);
    final direction = tiebreaker.optional(Key.direction, (key) => tiebreaker.choice(key, SortDirection._byText));
    if (tiebreaker.hasFaults) {
      return null;
    }

    return Tiebreaker(field: field!, direction: direction ?? SortDirection.asc);
  }

  @override
  bool operator ==(Object other) => other is Tiebreaker && (other.field, other.direction) == (field, direction);

  @override
  int get hashCode => Object.hash(field, direction);

  @override
  String toString() => '$field ${direction.name}';
}

/// The direction of a sort.
enum SortDirection {
  asc,
  desc;

  /// Each direction by its text in the contract.
  static const _byText = {Value.asc: asc, Value.desc: desc};
}

/// A tiebreaker that is in neither form: every fault, with where it is and why.
final class MalformedTiebreaker extends TiebreakerDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedTiebreaker({required this.faults});
}
