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

/// A fault in the form of the contract: where it is, as a JSON Pointer, and why.
///
/// A generator locates it with `LocatedDocument.locate` of the contract document.
final class ContractFault {
  /// The JSON Pointer of the fault in the contract, such as `/types/Thing/properties/id/type`.
  final String pointer;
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

/// A declaration that is not in the form the specification gives it, such as a `MalformedType`: every fault, with
/// where it is and why.
mixin Malformed {
  List<ContractFault> get faults;

  @override
  String toString() => faults.join('\n');
}
