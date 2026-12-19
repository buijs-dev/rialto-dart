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

import '../contract/contract_fault.dart';
import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/json_pointer.dart';

/// The tiebreaker of a sort (Q1.3), read as a [Tiebreaker], or as a [TiebreakerDeclarationMalformed] when it is in neither of
/// its two forms: a field name alone, or `{field, direction}`.
sealed class TiebreakerDeclaration {
  const TiebreakerDeclaration();

  /// Reads [value] as a tiebreaker; [pointer] is where it is in the contract, to locate faults.
  factory TiebreakerDeclaration.read(String pointer, Object? value) {
    if (value is String) {
      return _field(pointer, value);
    }

    if (value is! Map) {
      return TiebreakerDeclarationMalformed(
        faults: List.unmodifiable([ContractFault(pointer, 'is no field, nor {field, direction}')]),
      );
    }

    return readDeclaration(
      pointer: JsonPointer(pointer),
      value: value,
      read: Tiebreaker._read,
      malformed: (faults) => TiebreakerDeclarationMalformed(faults: faults),
    );
  }

  /// Reads the tiebreaker written as its [field] alone.
  static TiebreakerDeclaration _field(String pointer, String field) {
    if (ContractTextForm.memberName.matches(field)) {
      return Tiebreaker(field: field);
    }

    return TiebreakerDeclarationMalformed(
      faults: List.unmodifiable([ContractFault(pointer, ContractTextForm.memberName.faultOf(field))]),
    );
  }
}

/// The field a sort falls back on when the sort fields of two items are equal, and the direction to sort it in
/// (Q1.3).
///
/// Written as the field alone, it sorts ascending; written as `{field, direction}`, it must declare its direction.
final class Tiebreaker extends TiebreakerDeclaration {
  /// The name of the field.
  final String field;

  /// The direction to sort the field in.
  final TiebreakerSortDirection direction;

  const Tiebreaker({
    required this.field,
    this.direction = TiebreakerSortDirection.asc,
  });

  static Tiebreaker? _read(DeclarationReader tiebreaker) {
    final field = tiebreaker.string(ContractKey.field, ContractTextForm.memberName);
    final direction = tiebreaker.choice(ContractKey.direction, TiebreakerSortDirection._byText);
    if (tiebreaker.hasFaults) {
      return null;
    }

    return Tiebreaker(field: field!, direction: direction!);
  }

  @override
  bool operator ==(Object other) => other is Tiebreaker && (other.field, other.direction) == (field, direction);

  @override
  int get hashCode => Object.hash(field, direction);

  @override
  String toString() => '$field ${direction.name}';
}

/// The direction of a sort.
enum TiebreakerSortDirection {
  /// `asc`: from low to high.
  asc,

  /// `desc`: from high to low.
  desc;

  /// Each direction by its text in the contract.
  static const _byText = {ContractValue.asc: asc, ContractValue.desc: desc};
}

/// A tiebreaker that is in neither of its forms, with every fault found in it.
final class TiebreakerDeclarationMalformed extends TiebreakerDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const TiebreakerDeclarationMalformed({required this.faults});
}
