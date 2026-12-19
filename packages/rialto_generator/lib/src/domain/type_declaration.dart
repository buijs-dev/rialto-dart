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
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';
import 'type_expression.dart';
import 'property_declaration.dart';

/// One entry in the contract's `types` section.
///
/// The `kind` selects [TypeDeclarationEntity], [TypeDeclarationValue], [TypeDeclarationEnum],
/// [TypeDeclarationProjection] or [TypeDeclarationUnion]. The reader checks type expressions and returns
/// [TypeDeclarationMalformed] for an invalid declaration. The CLI checks that named types exist.
sealed class TypeDeclaration {
  /// The reader of each kind of type, by the text of its `kind`; each also receives the description, which every
  /// kind may have.
  static const _kinds = <String, TypeDeclaration? Function(DeclarationReader type, String? description)>{
    ContractValue.entity: TypeDeclarationEntity._read,
    ContractValue.value: TypeDeclarationValue._read,
    ContractValue.enumeration: TypeDeclarationEnum._read,
    ContractValue.projection: TypeDeclarationProjection._read,
    ContractValue.union: TypeDeclarationUnion._read,
  };

  /// The original object, including untyped keys. If the reader received a non-object entry,
  /// this is an empty object and the malformed declaration reports the fault.
  final JsonObject json;

  /// What the type means, in CommonMark (K3), or null when it has no description.
  ///
  /// For a [TypeDeclarationMalformed] this is always null. Use [json] to inspect the original description.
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
    malformed: (faults) => TypeDeclarationMalformed(json: JsonObject(asMap(value)), faults: faults),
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
final class TypeDeclarationEntity extends TypeDeclaration {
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

  const TypeDeclarationEntity({
    required super.json,
    super.description,
    required this.identity,
    required this.properties,
    this.aggregateRoot = false,
    this.invariant,
  });

  static TypeDeclarationEntity? _read(DeclarationReader type, String? description) {
    final identity = type.strings(ContractKey.identity, ContractTextForm.memberName);
    type.atLeast(ContractKey.identity, 1);
    final properties = readProperties(type);
    final aggregateRoot = type.optional(ContractKey.aggregateRoot, type.boolean);
    final invariant = type.optional(ContractKey.invariant, (key) => type.string(key, ContractTextForm.text));
    if (type.hasFaults) {
      return null;
    }

    return TypeDeclarationEntity(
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
final class TypeDeclarationValue extends TypeDeclaration {
  /// The scalar the value wraps, such as `string` or `decimal(8,3)`, or null when it does not wrap one. It is never
  /// `binary`.
  final TypeExpressionScalar? wraps;

  /// The properties of the value, by name; empty for a wrapper and for a value without data.
  final Map<String, PropertyDeclaration> properties;

  /// The name of the authored validation or construction of the value (D4.3), or null when it has none.
  ///
  /// Generated code that constructs the value must go through this code and keep its failures, instead of assigning
  /// the fields directly.
  final String? invariant;

  const TypeDeclarationValue({
    required super.json,
    super.description,
    this.wraps,
    this.properties = const {},
    this.invariant,
  });

  static TypeDeclarationValue? _read(DeclarationReader type, String? description) {
    if (type.has(ContractKey.wraps)) {
      type.disallow(ContractKey.properties, 'is not with ${ContractKey.wraps}');
    }

    final wraps = type.optional(ContractKey.wraps, (_) => _scalar(type));
    final properties = type.optional(ContractKey.properties, (_) => readProperties(type));
    final invariant = type.optional(ContractKey.invariant, (key) => type.string(key, ContractTextForm.text));
    if (type.hasFaults) {
      return null;
    }

    return TypeDeclarationValue(
      json: type.json,
      description: description,
      wraps: wraps,
      properties: properties ?? const {},
      invariant: invariant,
    );
  }

  static TypeExpressionScalar? _scalar(DeclarationReader type) {
    final text = type.string(ContractKey.wraps);
    if (text == null) {
      return null;
    }

    final scalar = TypeExpression.parse(text);
    if (scalar is! TypeExpressionScalar || scalar.name == ContractScalar.binary) {
      return type.fault(type.at(ContractKey.wraps), 'is no scalar a value can wrap: $text');
    }

    return scalar;
  }
}

/// A type whose value is one of a declared list of members (`kind: enum`).
///
/// An enum is closed unless it is [extensible]. A generator must then be prepared for values it does not know yet.
final class TypeDeclarationEnum extends TypeDeclaration {
  /// The members, in the order the contract declares them; at least one, none twice.
  ///
  /// A mapping never relates members by their position, nor by equal names: only as its `members` declare (M3.5).
  final List<String> members;

  /// Whether members may be added later (K2.7); false when the contract does not say.
  ///
  /// A value of an extensible enum that is not one of [members] is kept, not rejected, so generated code needs a way
  /// to hold an unknown member.
  final bool extensible;

  const TypeDeclarationEnum({
    required super.json,
    super.description,
    required this.members,
    this.extensible = false,
  });

  static TypeDeclarationEnum? _read(DeclarationReader type, String? description) {
    final members = type.strings(ContractKey.members, ContractTextForm.text);
    type.atLeast(ContractKey.members, 1);
    final extensible = type.optional(ContractKey.extensible, type.boolean);
    if (type.hasFaults) {
      return null;
    }

    return TypeDeclarationEnum(
      json: type.json,
      description: description,
      members: members!,
      extensible: extensible ?? false,
    );
  }
}

/// A read-only view on another type, its source, that selects some of the source's properties (`kind: projection`).
///
/// Each projected property takes the type and constraints of the property its path ends at.
/// `ContractTypes.propertiesOf` makes it nullable if any property on the path is nullable or the path
/// passes through nullable collection elements. A projection remains read-only even when it exposes
/// an identity (D2.5).
final class TypeDeclarationProjection extends TypeDeclaration {
  /// The name of the type the projection reads from.
  final String source;

  /// The path in [source] of each property of the projection, by the name of that property.
  ///
  /// The contract writes this in one of two forms, and both read into this map. The list `[id, state]` keeps the
  /// names of the source and reads as `{id: id, state: state}`; the map `{id: id, city: destination.city}` renames
  /// properties and may reach into nested types.
  final Map<String, String> paths;

  const TypeDeclarationProjection({
    required super.json,
    super.description,
    required this.source,
    required this.paths,
  });

  static TypeDeclarationProjection? _read(DeclarationReader type, String? description) {
    final source = type.string(ContractKey.source, ContractTextForm.typeName);
    final paths = _paths(type);
    type.atLeast(ContractKey.properties, 1);
    if (type.hasFaults) {
      return null;
    }

    return TypeDeclarationProjection(json: type.json, description: description, source: source!, paths: paths!);
  }

  /// Reads `properties` in either of its forms, a list of names or a map of paths, into one map of paths.
  static Map<String, String>? _paths(DeclarationReader type) {
    final properties = type.json[ContractKey.properties];
    if (properties is Map) {
      return type.stringMap(
        key: ContractKey.properties,
        names: ContractTextForm.memberName,
        values: ContractTextForm.propertyPath,
      );
    }

    if (properties is List) {
      return _named(type.strings(ContractKey.properties, ContractTextForm.memberName));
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
final class TypeDeclarationUnion extends TypeDeclaration {
  /// The name of the string property whose value tells which variant a value is.
  ///
  /// A variant need not declare this property itself (K2.8); when it does, its type is `string`. So do not expect to
  /// find it among the properties of every variant.
  final String discriminator;

  /// The type of each variant, by the value of the [discriminator] that selects it; at least two.
  final Map<String, String> variants;

  const TypeDeclarationUnion({
    required super.json,
    super.description,
    required this.discriminator,
    required this.variants,
  });

  static TypeDeclarationUnion? _read(DeclarationReader type, String? description) {
    final discriminator = type.string(ContractKey.discriminator, ContractTextForm.memberName);
    final variants = type.stringMap(
      key: ContractKey.variants,
      names: ContractTextForm.text,
      values: ContractTextForm.typeName,
    );
    type.atLeast(ContractKey.variants, 2);
    if (type.hasFaults) {
      return null;
    }

    return TypeDeclarationUnion(
      json: type.json,
      description: description,
      discriminator: discriminator!,
      variants: variants!,
    );
  }
}

/// A type that does not have the form the specification gives its kind, with every fault found in it.
///
/// A type is malformed as a whole as soon as one of its keys or properties is faulty, so a generator never sees half
/// a type. Report its [faults] and do not generate from it.
final class TypeDeclarationMalformed extends TypeDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const TypeDeclarationMalformed({
    required super.json,
    required this.faults,
  });
}
