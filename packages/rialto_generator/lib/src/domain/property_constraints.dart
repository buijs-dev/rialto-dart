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

import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/decimal_number.dart';

/// The declarative constraints of a property or of a property of a shape, each with the meaning JSON Schema
/// validation (2020-12) gives the keyword of the same name.
///
/// An absent constraint is null, except [uniqueItems], which defaults to false. Numeric bounds use
/// [DecimalNumber] to preserve exact values such as `0.1` and integers beyond 64 bits. The reader
/// normalizes hexadecimal and octal integers to decimal digits.
///
/// A constraint applies only in the scope where it is declared (D3.5). The constraints of a shape property narrow
/// those of its source property and apply on top of them; a generator must check both and must not merge them into
/// one rule. So `ShapeProperty.constraints` holds only what the shape itself declares.
final class PropertyConstraints {
  /// The constraints of a property that declares none.
  static const none = PropertyConstraints();

  /// The fewest characters a string may have.
  final int? minLength;

  /// The most characters a string may have.
  final int? maxLength;

  /// The smallest value a number may have.
  final DecimalNumber? minimum;

  /// The largest value a number may have.
  final DecimalNumber? maximum;

  /// The value a number must be greater than.
  final DecimalNumber? exclusiveMinimum;

  /// The value a number must be less than.
  final DecimalNumber? exclusiveMaximum;

  /// The number a value must be a multiple of; always greater than zero.
  final DecimalNumber? multipleOf;

  /// The fewest elements a collection may have.
  final int? minItems;

  /// The most elements a collection may have.
  final int? maxItems;

  /// Whether no two elements of a `list<T>` may be equal (D3.8); false when it is not declared.
  ///
  /// The contract may only write `uniqueItems: true`: an explicit `false` is a fault.
  ///
  /// Two elements are equal when their JSON representations are, and two entities when their identities are.
  final bool uniqueItems;

  /// An ECMA-262 regular expression that a string must match (K2.6).
  ///
  /// This library does not check that it is a valid regular expression; the `rialto` command line has.
  final String? pattern;

  /// A format of JSON Schema validation that a string must have, such as `email` or `uri`.
  final String? format;

  const PropertyConstraints({
    this.minLength,
    this.maxLength,
    this.minimum,
    this.maximum,
    this.exclusiveMinimum,
    this.exclusiveMaximum,
    this.multipleOf,
    this.minItems,
    this.maxItems,
    this.uniqueItems = false,
    this.pattern,
    this.format,
  });

  /// Whether no constraint is declared at all.
  bool get isEmpty => this == none;

  @override
  bool operator ==(Object other) =>
      other is PropertyConstraints &&
      (
            other.minLength,
            other.maxLength,
            other.minimum,
            other.maximum,
            other.exclusiveMinimum,
            other.exclusiveMaximum,
            other.multipleOf,
            other.minItems,
            other.maxItems,
            other.uniqueItems,
            other.pattern,
            other.format,
          ) ==
          (
            minLength,
            maxLength,
            minimum,
            maximum,
            exclusiveMinimum,
            exclusiveMaximum,
            multipleOf,
            minItems,
            maxItems,
            uniqueItems,
            pattern,
            format,
          );

  @override
  int get hashCode => Object.hash(
    minLength,
    maxLength,
    minimum,
    maximum,
    exclusiveMinimum,
    exclusiveMaximum,
    multipleOf,
    minItems,
    maxItems,
    uniqueItems,
    pattern,
    format,
  );
}

/// Reads the constraints that [declaration] declares, recording a fault for each one that is not in its form, which
/// makes the whole declaration malformed.
///
/// A length or a count must be a whole number from zero up to the largest `int32`, `multipleOf` a number greater than
/// zero, and `uniqueItems` may only be `true`. Whether a `pattern` is a valid ECMA-262 regular expression, and whether
/// a constraint fits the type of its property, is left to the `rialto` command line (D3.1, D3.8, and D3.5 for a
/// shape).
PropertyConstraints readConstraints(DeclarationReader declaration) => PropertyConstraints(
  minLength: declaration.optional(ContractKey.minLength, declaration.integer),
  maxLength: declaration.optional(ContractKey.maxLength, declaration.integer),
  minimum: declaration.optional(ContractKey.minimum, declaration.number),
  maximum: declaration.optional(ContractKey.maximum, declaration.number),
  exclusiveMinimum: declaration.optional(ContractKey.exclusiveMinimum, declaration.number),
  exclusiveMaximum: declaration.optional(ContractKey.exclusiveMaximum, declaration.number),
  multipleOf: declaration.optional(ContractKey.multipleOf, declaration.positiveNumber),
  minItems: declaration.optional(ContractKey.minItems, declaration.integer),
  maxItems: declaration.optional(ContractKey.maxItems, declaration.integer),
  uniqueItems: declaration.optional(ContractKey.uniqueItems, declaration.flag) ?? false,
  pattern: declaration.optional(ContractKey.pattern, declaration.string),
  format: declaration.optional(ContractKey.format, (key) => declaration.string(key, ContractTextForm.text)),
);
