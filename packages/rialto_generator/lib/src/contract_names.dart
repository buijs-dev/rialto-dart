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

/// The name of a type or a shape of the contract, such as `Order`.
extension type const ContractTypeName(String text) implements String {}

/// The name of a property of a type or a shape, such as `destination`.
extension type const ContractPropertyName(String text) implements String {}

/// A dotted path of properties, such as `destination.city`.
extension type const ContractPropertyPath(String text) implements String {
  /// The properties of the path, in order; a path without dots has one.
  List<ContractPropertyName> get segments => [for (final segment in text.split('.')) ContractPropertyName(segment)];
}
