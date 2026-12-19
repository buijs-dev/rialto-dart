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

/// A place where the contract does not have the form the specification gives it: where, as a JSON Pointer, and why.
///
/// To report it with a file, line and column, pass [pointer] to `LocatedDocument.locate` of the contract document.
final class ContractFault {
  /// The JSON Pointer of the faulty element in the contract, such as `/types/Thing/properties/id/type`.
  ///
  /// It points at the faulty key when there is one, and at the object that lacks a key when a key is missing.
  final String pointer;

  /// What is wrong, phrased to follow the element, such as `is no boolean` or `has no source`.
  final String message;

  const ContractFault(
    this.pointer,
    this.message,
  );

  @override
  bool operator ==(Object other) => other is ContractFault && (other.pointer, other.message) == (pointer, message);

  @override
  int get hashCode => Object.hash(pointer, message);

  @override
  String toString() => '$pointer: $message';
}

/// What every malformed declaration is, such as a `TypeDeclarationMalformed`: a declaration that does not have the form the
/// specification gives it, with every fault found in it.
///
/// Use it to handle the malformed declarations of every section alike, as in
/// `if (declaration case DeclarationMalformed(:final faults))`.
mixin DeclarationMalformed {
  /// Every fault found in the declaration; never empty.
  List<ContractFault> get faults;

  @override
  String toString() => faults.join('\n');
}
