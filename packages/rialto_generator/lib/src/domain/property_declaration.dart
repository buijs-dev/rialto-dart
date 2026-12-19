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

import 'property_constraints.dart';
import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/json_object.dart';
import '../json/json_value.dart';
import '../json/json_values.dart';
import 'type_declaration.dart';
import 'type_expression.dart';

/// Reads the `properties` of [type], by name: what a [TypeDeclaration] reads its properties with.
Map<String, PropertyDeclaration>? readProperties(DeclarationReader type) =>
    type.objects(key: ContractKey.properties, read: PropertyDeclaration._read, names: ContractTextForm.memberName);

/// A property of an entity or a value: its parsed type, whether it may be null, and the rules and constraints it
/// declares.
///
/// Every key that is absent reads as its neutral value: false for a flag, null for an optional setting and
/// [PropertyConstraints.none] for the constraints. Reading checks the form of each key. Whether a rule names a
/// property the type actually has, or whether a bound or a default fits the type, needs the rest of the contract, and
/// the `rialto` command line has validated that (D3.1, D3.6, D3.7).
final class PropertyDeclaration {
  /// The property exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
  final JsonObject json;

  /// The parsed type of the property, such as `string`, `Address` or `list<Line>`.
  final TypeExpression type;

  /// Whether null is an allowed value; false when the contract does not say.
  ///
  /// This says nothing about presence. Whether a property may be absent from a request is decided by a shape or an
  /// operation, not by the type (C3.1).
  final bool nullable;

  /// Whether the property owns the entity it holds or only refers to it (D3.3, D3.9), or null when it declares
  /// neither.
  final PropertyRelation? relation;

  /// The default of the property, with the phase in which it applies, or null when it has none.
  ///
  /// A property that is neither [nullable] nor has a default is required: a `command: create` shape must declare it
  /// unless storage supplies it (D4.2), and a mapping toward this type must cover it (M2.8).
  final PropertyDefault? defaultValue;

  /// Whether the value is set at creation and never changes afterwards (L1.6); false when the contract does not say.
  final bool immutable;

  /// The rule that this property must not be null while an enum property of the same type holds one of the given
  /// members (D3.6), or null when it declares none.
  final PropertyCondition? requiredWhen;

  /// The rule that this property must be null while an enum property of the same type holds one of the given members
  /// (D3.6), or null when it declares none.
  final PropertyCondition? absentWhen;

  /// The name of another property of the same type that this property must be greater than or equal to (D3.7), or
  /// null when it declares none. The rule does not apply while either value is null.
  final String? minimumOf;

  /// The name of another property of the same type that this property must be less than or equal to (D3.7), or null
  /// when it declares none. The rule does not apply while either value is null.
  final String? maximumOf;

  /// The constraints of the property, such as `maxLength` or `minimum`; [PropertyConstraints.none] when it declares none.
  final PropertyConstraints constraints;

  /// For a `binary` property, the largest size in bytes (K2.11), or null when it declares none.
  ///
  /// A `binary` property must declare it, so in a validated contract it is always set for one; this library does not
  /// check that.
  final int? maxSize;

  /// For a `binary` property, the media types its content may have, such as `application/pdf` or `image/*`, or null
  /// when any media type is allowed.
  final List<String>? mediaTypes;

  /// What the property means, in CommonMark (K3), or null when it has no description.
  final String? description;

  const PropertyDeclaration({
    required this.json,
    required this.type,
    this.nullable = false,
    this.relation,
    this.defaultValue,
    this.immutable = false,
    this.requiredWhen,
    this.absentWhen,
    this.minimumOf,
    this.maximumOf,
    this.constraints = PropertyConstraints.none,
    this.maxSize,
    this.mediaTypes,
    this.description,
  });

  static PropertyDeclaration? _read(DeclarationReader property) {
    final type = _type(property);
    final nullable = property.optional(ContractKey.nullable, property.boolean);
    final relation = property.optional(ContractKey.relation, (key) => property.choice(key, PropertyRelation._byText));
    final defaultValue = property.optional(
      ContractKey.defaultValue,
      (key) => property.nested(key, PropertyDefault._read),
    );
    final immutable = property.optional(ContractKey.immutable, property.boolean);
    final requiredWhen = property.optional(ContractKey.requiredWhen, (key) => PropertyCondition._read(property, key));
    final absentWhen = property.optional(ContractKey.absentWhen, (key) => PropertyCondition._read(property, key));
    final minimumOf = property.optional(
      ContractKey.minimumOf,
      (key) => property.string(key, ContractTextForm.memberName),
    );
    final maximumOf = property.optional(
      ContractKey.maximumOf,
      (key) => property.string(key, ContractTextForm.memberName),
    );
    final constraints = readConstraints(property);
    final maxSize = property.optional(ContractKey.maxSize, (key) => property.integer(key, 1));
    final mediaTypes = property.optional(ContractKey.mediaTypes, (key) => _mediaTypes(property, key));
    final description = property.optional(ContractKey.description, property.string);
    if (property.hasFaults) {
      return null;
    }

    return PropertyDeclaration(
      json: property.json,
      type: type!,
      nullable: nullable ?? false,
      relation: relation,
      defaultValue: defaultValue,
      immutable: immutable ?? false,
      requiredWhen: requiredWhen,
      absentWhen: absentWhen,
      minimumOf: minimumOf,
      maximumOf: maximumOf,
      constraints: constraints,
      maxSize: maxSize,
      mediaTypes: mediaTypes,
      description: description,
    );
  }

  static TypeExpression? _type(DeclarationReader property) {
    final text = property.string(ContractKey.type);
    if (text == null) {
      return null;
    }

    return TypeExpression.parse(text) ?? property.fault(property.at(ContractKey.type), 'is no type expression: $text');
  }

  /// Reads the media types under [key], of which there must be at least one.
  static List<String>? _mediaTypes(DeclarationReader property, ContractKey key) {
    property.atLeast(key, 1);
    return property.strings(key, ContractTextForm.mediaType);
  }

  /// A copy of this property with [nullable] set to true, or this property itself when it already is nullable.
  ///
  /// A projection uses it for a property whose path passes through a nullable property, because the projected
  /// property can then be null too (domain profile, `properties` of a projection). Only [nullable] changes: [json]
  /// still holds the property as written in the source type.
  PropertyDeclaration asNullable() {
    if (nullable) {
      return this;
    }

    return PropertyDeclaration(
      json: json,
      type: type,
      nullable: true,
      relation: relation,
      defaultValue: defaultValue,
      immutable: immutable,
      requiredWhen: requiredWhen,
      absentWhen: absentWhen,
      minimumOf: minimumOf,
      maximumOf: maximumOf,
      constraints: constraints,
      maxSize: maxSize,
      mediaTypes: mediaTypes,
      description: description,
    );
  }

  @override
  String toString() => '$type';
}

/// Whether a property owns the entity it holds or only refers to it (D3.3, D3.9).
///
/// Ownership is never inferred from foreign keys or from how a type is used; only this relation and
/// [TypeDeclarationEntity.aggregateRoot] declare it.
enum PropertyRelation {
  /// `owned`: the entity belongs to the aggregate of the type that holds it.
  owned,

  /// `reference`: the property refers to an entity by its identity; generated code never creates or deletes that
  /// entity through this property.
  reference;

  /// Each relation by its text in the contract.
  static const _byText = {ContractValue.owned: owned, ContractValue.reference: reference};
}

/// The default of a property, `default: {value, phase}`, and the phase in which it applies (D3.1).
///
/// A default never fills in a property that a partial update leaves out (D4.5): absent means unchanged there.
final class PropertyDefault {
  /// The value exactly as written, which may be any JSON value, also an object or a list for a structured type.
  ///
  /// A number stays exact, as `LocatedDocument` reads it, so take its text when writing it into code rather than
  /// converting it to a `double`.
  final JsonValue value;

  /// The phase in which the default applies.
  final PropertyDefaultPhase phase;

  const PropertyDefault(
    this.value,
    this.phase,
  );

  static PropertyDefault? _read(DeclarationReader defaultValue) {
    defaultValue.require(ContractKey.value, 'has no ${ContractKey.value}');
    defaultValue.checkJsonValue(ContractKey.value);
    final phase = defaultValue.choice(ContractKey.phase, PropertyDefaultPhase._byText);
    if (defaultValue.hasFaults) {
      return null;
    }

    return PropertyDefault(JsonValue(defaultValue.json[ContractKey.value]), phase!);
  }

  @override
  bool operator ==(Object other) {
    if (other is! PropertyDefault) {
      return false;
    }

    return other.phase == phase && jsonEquals(other.value.value, value.value);
  }

  @override
  int get hashCode => Object.hash(jsonHash(value.value), phase);

  @override
  String toString() => '${value.value} at ${phase.name}';
}

/// The phase in which the default of a property applies.
enum PropertyDefaultPhase {
  /// `decode`: when a representation without the property is decoded.
  decode,

  /// `business`: when the application creates the value.
  business,

  /// `storage`: when storage writes the value.
  storage;

  /// Each phase by its text in the contract.
  static const _byText = {
    ContractValue.decode: decode,
    ContractValue.business: business,
    ContractValue.storage: storage,
  };
}

/// The condition of a `requiredWhen` or `absentWhen` rule: an enum property of the same type, and the members for
/// which the rule applies (D3.6).
///
/// In `requiredWhen: {winCondition: [score]}`, [property] is `winCondition` and [members] is `[score]`: the rule
/// applies while `winCondition` holds `score`.
final class PropertyCondition {
  /// The name of the enum property of the same type that the rule looks at.
  final String property;

  /// The members of [property] for which the rule applies; at least one, none twice.
  final List<String> members;

  const PropertyCondition(
    this.property,
    this.members,
  );

  /// Reads the condition under [key] of [property]: an object with exactly one entry, from a property name to a list
  /// of at least one of its members.
  ///
  /// The number of entries is checked separately from the entries themselves, so that a condition with two faulty
  /// entries reports both the count and each entry.
  static PropertyCondition? _read(DeclarationReader property, ContractKey key) {
    if (property.json[key] case Map(length: != 1)) {
      property.fault(property.at(key), 'is no single property with its members');
    }

    final conditions = property.each(key: key, read: _members, names: ContractTextForm.memberName);
    if (conditions == null || conditions.length != 1) {
      return null;
    }

    final MapEntry(key: name, value: members) = conditions.entries.single;
    return PropertyCondition(name, members);
  }

  /// Reads the members under [name], of which there must be at least one.
  static List<String>? _members(DeclarationReader entries, ContractKey name) {
    entries.atLeast(name, 1);
    return entries.strings(name, ContractTextForm.text);
  }

  @override
  bool operator ==(Object other) {
    if (other is! PropertyCondition) {
      return false;
    }

    return other.property == property && jsonEquals(other.members, members);
  }

  @override
  int get hashCode => Object.hash(property, jsonHash(members));

  @override
  String toString() => '$property: $members';
}
