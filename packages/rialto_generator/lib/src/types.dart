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

import 'constraints.dart';
import 'contract_fault.dart';
import 'contract_terms.dart';
import 'declaration_reader.dart';
import 'json_object.dart';
import 'json_pointer.dart';
import 'json_value.dart';
import 'json_values.dart';
import 'type_expression.dart';

/// One entry of the contract's `types`, read as the class that matches its `kind`, or as a [MalformedType] when the
/// entry does not have the form the specification gives that kind.
///
/// Switch over the subclasses to handle each kind: [EntityType], [ValueType], [EnumType], [ProjectionType] and
/// [UnionType]. Keys this model does not read yet, such as `transitions` of the lifecycle profile or an `x-`
/// extension, stay available in [json].
///
/// Reading checks the form of every key it reads and that each type expression parses. It does not check what needs
/// the rest of the contract, such as whether a named type exists: the `rialto` command line has validated that
/// before a generator runs.
sealed class TypeDeclaration {
  /// The reader of each kind of type, by the text of its `kind`; each also receives the description, which every
  /// kind may have.
  static const _kinds = <String, TypeDeclaration? Function(DeclarationReader type, String? description)>{
    ContractValue.entity: EntityType._read,
    ContractValue.value: ValueType._read,
    ContractValue.enumeration: EnumType._read,
    ContractValue.projection: ProjectionType._read,
    ContractValue.union: UnionType._read,
  };

  /// The type exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
  final JsonObject json;

  /// What the type means, in CommonMark (K3), or null when it has no description.
  ///
  /// A [MalformedType] always has null here, even when the contract gives a description; read it from [json] if you
  /// need it in a diagnostic.
  final String? description;

  const TypeDeclaration({
    required this.json,
    this.description,
  });

  /// Reads [value] as the type called [name] in the contract's `types`.
  ///
  /// The name only serves to locate faults, as in `/types/<name>/kind`. `Contract.types` calls this for every entry,
  /// so a generator rarely needs to.
  factory TypeDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: JsonPointer.root.child(ContractKey.types).child(name),
    value: value,
    read: _read,
    malformed: (faults) => MalformedType(json: JsonObject(asMap(value)), faults: faults),
  );

  /// Reads the description before the kind, because every kind may have one: a faulty description is then reported
  /// even when the kind itself is missing or unknown.
  static TypeDeclaration? _read(DeclarationReader type) {
    final description = type.optional(ContractKey.description, type.string);
    final kind = type.string(ContractKey.kind);
    if (kind == null) {
      return null;
    }

    final read = _kinds[kind];
    if (read == null) {
      return type.fault(type.at(ContractKey.kind), 'is no kind of type: $kind');
    }

    return read(type, description);
  }
}

/// A type with an identity (`kind: entity`): two entities are the same when their identity properties are equal, not
/// when all their data is.
///
/// Ownership between entities comes only from [aggregateRoot] and the `relation` of a property, never from how one
/// entity uses another as the type of a property (D3.3).
final class EntityType extends TypeDeclaration {
  /// The names of the properties that together identify the entity: one name for a single identity, more for a
  /// composite one. It always holds at least one.
  final List<String> identity;

  /// The properties of the entity, by name, in the order the contract declares them.
  final Map<String, PropertyDeclaration> properties;

  /// Whether the entity is the root of an aggregate (D3.3); false when the contract does not say.
  final bool aggregateRoot;

  /// The name of the authored validation or construction of the entity (D3.2), or null when it has none.
  ///
  /// It names authored code and is not a rule in itself: a generator calls that code and must not infer authorization
  /// or workflow from it.
  final String? invariant;

  const EntityType({
    required super.json,
    super.description,
    required this.identity,
    required this.properties,
    this.aggregateRoot = false,
    this.invariant,
  });

  static EntityType? _read(DeclarationReader type, String? description) {
    final identity = type.strings(ContractKey.identity, TextForm.memberName);
    type.atLeast(ContractKey.identity, 1);
    final properties = PropertyDeclaration._readAll(type);
    final aggregateRoot = type.optional(ContractKey.aggregateRoot, type.boolean);
    final invariant = type.optional(ContractKey.invariant, (key) => type.string(key, TextForm.text));
    if (type.hasFaults) {
      return null;
    }

    return EntityType(
      json: type.json,
      description: description,
      identity: identity!,
      properties: properties!,
      aggregateRoot: aggregateRoot ?? false,
      invariant: invariant,
    );
  }
}

/// A type without an identity (`kind: value`): two values are the same when all their data is equal.
///
/// A value comes in three forms. It wraps a single scalar ([wraps] is set), it has [properties], or it has neither
/// and carries no data at all, such as the variant of a union that its discriminator value alone tells apart (K2.8).
/// The contract never declares both `wraps` and `properties`. Check [wraps] first: a wrapper and a value without data
/// both have empty [properties].
final class ValueType extends TypeDeclaration {
  /// The scalar the value wraps, such as `string` or `decimal(8,3)`, or null when it does not wrap one. It is never
  /// `binary`.
  final ScalarType? wraps;

  /// The properties of the value, by name; empty for a wrapper and for a value without data.
  final Map<String, PropertyDeclaration> properties;

  /// The name of the authored validation or construction of the value (D4.3), or null when it has none.
  ///
  /// Generated code that constructs the value must go through this code and keep its failures, instead of assigning
  /// the fields directly.
  final String? invariant;

  const ValueType({
    required super.json,
    super.description,
    this.wraps,
    this.properties = const {},
    this.invariant,
  });

  static ValueType? _read(DeclarationReader type, String? description) {
    if (type.has(ContractKey.wraps)) {
      type.disallow(ContractKey.properties, 'is not with ${ContractKey.wraps}');
    }

    final wraps = type.optional(ContractKey.wraps, (_) => _scalar(type));
    final properties = type.optional(ContractKey.properties, (_) => PropertyDeclaration._readAll(type));
    final invariant = type.optional(ContractKey.invariant, (key) => type.string(key, TextForm.text));
    if (type.hasFaults) {
      return null;
    }

    return ValueType(
      json: type.json,
      description: description,
      wraps: wraps,
      properties: properties ?? const {},
      invariant: invariant,
    );
  }

  static ScalarType? _scalar(DeclarationReader type) {
    final text = type.string(ContractKey.wraps);
    if (text == null) {
      return null;
    }

    final scalar = TypeExpression.parse(text);
    if (scalar is! ScalarType || scalar.name == ContractScalar.binary) {
      return type.fault(type.at(ContractKey.wraps), 'is no scalar a value can wrap: $text');
    }

    return scalar;
  }
}

/// A type whose value is one of a declared list of members (`kind: enum`).
///
/// An enum is closed unless it is [extensible]. A generator must then be prepared for values it does not know yet.
final class EnumType extends TypeDeclaration {
  /// The members, in the order the contract declares them; at least one, none twice.
  ///
  /// A mapping never relates members by their position, nor by equal names: only as its `members` declare (M3.5).
  final List<String> members;

  /// Whether members may be added later (K2.7); false when the contract does not say.
  ///
  /// A value of an extensible enum that is not one of [members] is kept, not rejected, so generated code needs a way
  /// to hold an unknown member.
  final bool extensible;

  const EnumType({
    required super.json,
    super.description,
    required this.members,
    this.extensible = false,
  });

  static EnumType? _read(DeclarationReader type, String? description) {
    final members = type.strings(ContractKey.members, TextForm.text);
    type.atLeast(ContractKey.members, 1);
    final extensible = type.optional(ContractKey.extensible, type.boolean);
    if (type.hasFaults) {
      return null;
    }

    return EnumType(json: type.json, description: description, members: members!, extensible: extensible ?? false);
  }
}

/// A read-only view on another type, its source, that selects some of the source's properties (`kind: projection`).
///
/// A projection declares no property types of its own: each property has the type and constraints of the property
/// its path ends at, and is nullable when any property on that path is. Use `ContractTypes.propertiesOf` to get them
/// resolved. A projection never gains write semantics, even when it exposes an identity (D2.5).
final class ProjectionType extends TypeDeclaration {
  /// The name of the type the projection reads from.
  final String source;

  /// The path in [source] of each property of the projection, by the name of that property.
  ///
  /// The contract writes this in one of two forms, and both read into this map. The list `[id, state]` keeps the
  /// names of the source and reads as `{id: id, state: state}`; the map `{id: id, city: destination.city}` renames
  /// properties and may reach into nested types.
  final Map<String, String> paths;

  const ProjectionType({
    required super.json,
    super.description,
    required this.source,
    required this.paths,
  });

  static ProjectionType? _read(DeclarationReader type, String? description) {
    final source = type.string(ContractKey.source, TextForm.typeName);
    final paths = _paths(type);
    type.atLeast(ContractKey.properties, 1);
    if (type.hasFaults) {
      return null;
    }

    return ProjectionType(json: type.json, description: description, source: source!, paths: paths!);
  }

  /// Reads `properties` in either of its forms, a list of names or a map of paths, into one map of paths.
  static Map<String, String>? _paths(DeclarationReader type) {
    final properties = type.json[ContractKey.properties];
    if (properties is Map) {
      return type.stringMap(key: ContractKey.properties, names: TextForm.memberName, values: TextForm.propertyPath);
    }

    if (properties is List) {
      return _named(type.strings(ContractKey.properties, TextForm.memberName));
    }

    if (type.has(ContractKey.properties)) {
      return type.fault(type.at(ContractKey.properties), 'is no list of names, nor a map of paths');
    }

    return type.fault(type.pointer, 'has no properties');
  }

  /// The paths of a list of [names]: each property keeps the name it has in the source.
  static Map<String, String>? _named(List<String>? names) => switch (names) {
    final names? => Map.unmodifiable({for (final name in names) name: name}),
    null => null,
  };
}

/// A type whose value is exactly one of several variant types, told apart by a discriminator (`kind: union`).
///
/// The variants are all entities or all values, and never unions themselves (D2.6). A union has no properties of its
/// own; for a union of entities, `ContractTypes.propertiesOf` gives the identity the variants share.
final class UnionType extends TypeDeclaration {
  /// The name of the string property whose value tells which variant a value is.
  ///
  /// A variant need not declare this property itself (K2.8); when it does, its type is `string`. So do not expect to
  /// find it among the properties of every variant.
  final String discriminator;

  /// The type of each variant, by the value of the [discriminator] that selects it; at least two.
  final Map<String, String> variants;

  const UnionType({
    required super.json,
    super.description,
    required this.discriminator,
    required this.variants,
  });

  static UnionType? _read(DeclarationReader type, String? description) {
    final discriminator = type.string(ContractKey.discriminator, TextForm.memberName);
    final variants = type.stringMap(key: ContractKey.variants, names: TextForm.text, values: TextForm.typeName);
    type.atLeast(ContractKey.variants, 2);
    if (type.hasFaults) {
      return null;
    }

    return UnionType(json: type.json, description: description, discriminator: discriminator!, variants: variants!);
  }
}

/// A type that does not have the form the specification gives its kind, with every fault found in it.
///
/// A type is malformed as a whole as soon as one of its keys or properties is faulty, so a generator never sees half
/// a type. Report its [faults] and do not generate from it.
final class MalformedType extends TypeDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedType({
    required super.json,
    required this.faults,
  });
}

/// A property of an entity or a value: its parsed type, whether it may be null, and the rules and constraints it
/// declares.
///
/// Every key that is absent reads as its neutral value: false for a flag, null for an optional setting and
/// [Constraints.none] for the constraints. Reading checks the form of each key. Whether a rule names a property the
/// type actually has, or whether a bound or a default fits the type, needs the rest of the contract, and the `rialto`
/// command line has validated that (D3.1, D3.6, D3.7).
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
  final Relation? relation;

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

  /// The constraints of the property, such as `maxLength` or `minimum`; [Constraints.none] when it declares none.
  final Constraints constraints;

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
    this.constraints = Constraints.none,
    this.maxSize,
    this.mediaTypes,
    this.description,
  });

  /// Reads the `properties` of [type], by name.
  static Map<String, PropertyDeclaration>? _readAll(DeclarationReader type) =>
      type.objects(key: ContractKey.properties, read: _read, names: TextForm.memberName);

  static PropertyDeclaration? _read(DeclarationReader property) {
    final type = _type(property);
    final nullable = property.optional(ContractKey.nullable, property.boolean);
    final relation = property.optional(ContractKey.relation, (key) => property.choice(key, Relation._byText));
    final defaultValue = property.optional(
      ContractKey.defaultValue,
      (key) => property.nested(key, PropertyDefault._read),
    );
    final immutable = property.optional(ContractKey.immutable, property.boolean);
    final requiredWhen = property.optional(ContractKey.requiredWhen, (key) => PropertyCondition._read(property, key));
    final absentWhen = property.optional(ContractKey.absentWhen, (key) => PropertyCondition._read(property, key));
    final minimumOf = property.optional(ContractKey.minimumOf, (key) => property.string(key, TextForm.memberName));
    final maximumOf = property.optional(ContractKey.maximumOf, (key) => property.string(key, TextForm.memberName));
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
    return property.strings(key, TextForm.mediaType);
  }

  /// A copy of this property with [nullable] set to true, or this property itself when it already is nullable.
  ///
  /// A projection uses it for a property whose path passes through a nullable property, because the projected
  /// property can then be null too (domain profile, `properties` of a projection). Only [nullable] changes: [json]
  /// still holds the property as written in the source type, without `nullable: true`.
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
/// [EntityType.aggregateRoot] declare it.
enum Relation {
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
  final DefaultPhase phase;

  const PropertyDefault(
    this.value,
    this.phase,
  );

  static PropertyDefault? _read(DeclarationReader defaultValue) {
    defaultValue.require(ContractKey.value, 'has no ${ContractKey.value}');
    defaultValue.checkJsonValue(ContractKey.value);
    final phase = defaultValue.choice(ContractKey.phase, DefaultPhase._byText);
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
enum DefaultPhase {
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

    final conditions = property.each(key: key, read: _members, names: TextForm.memberName);
    if (conditions == null || conditions.length != 1) {
      return null;
    }

    final MapEntry(key: name, value: members) = conditions.entries.single;
    return PropertyCondition(name, members);
  }

  /// Reads the members under [name], of which there must be at least one.
  static List<String>? _members(DeclarationReader entries, ContractKey name) {
    entries.atLeast(name, 1);
    return entries.strings(name, TextForm.text);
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
