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
import 'json_object.dart';
import 'json_pointer.dart';
import 'json_values.dart';
import 'type_expression.dart';

/// A type of the contract's `types`, read in the form its kind gives it; a [MalformedType] when it is not in that
/// form.
///
/// Reading checks that each required key is there, that each key holds the JSON type the specification gives it,
/// that each value is one the specification names, and that each type expression parses; the `rialto` command line
/// validates the rest.
sealed class TypeDeclaration {
  /// Per kind of type, how a type of that kind reads.
  static const _kinds = <String, TypeDeclaration? Function(DeclarationReader type)>{
    Value.entity: EntityType._read,
    Value.value: ValueType._read,
    Value.enumeration: EnumType._read,
    Value.projection: ProjectionType._read,
    Value.union: UnionType._read,
  };

  /// The type as written, with the keys the model does not read, such as `description` or `x-` extensions.
  final JsonObject json;

  const TypeDeclaration({required this.json});

  /// The type [name] of a contract's `types`, as [value] holds it.
  factory TypeDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: '/${Key.types}/${pointerSegment(name)}',
    value: value,
    read: _read,
    malformed: (faults) => MalformedType(json: JsonObject(asMap(value)), faults: faults),
  );

  static TypeDeclaration? _read(DeclarationReader type) {
    final kind = type.string(Key.kind);
    if (kind == null) {
      return null;
    }

    final read = _kinds[kind];
    if (read == null) {
      return type.fault(type.at(Key.kind), 'is no kind of type: $kind');
    }

    return read(type);
  }
}

/// A type with an identity.
final class EntityType extends TypeDeclaration {
  /// The names of the properties that identify it.
  final List<String> identity;
  final Map<String, PropertyDeclaration> properties;

  const EntityType({
    required super.json,
    required this.identity,
    required this.properties,
  });

  static EntityType? _read(DeclarationReader type) {
    final identity = type.strings(Key.identity);
    final properties = type.objects(Key.properties, PropertyDeclaration._read);
    if (type.hasFaults) {
      return null;
    }

    return EntityType(json: type.json, identity: identity!, properties: properties!);
  }
}

/// A type without an identity: either one that wraps a scalar, or one with properties.
final class ValueType extends TypeDeclaration {
  /// The scalar it wraps; null for a value with properties.
  final ScalarType? wraps;

  /// Its properties; empty for a value that wraps a scalar.
  final Map<String, PropertyDeclaration> properties;

  const ValueType({
    required super.json,
    this.wraps,
    this.properties = const {},
  });

  static ValueType? _read(DeclarationReader type) {
    if (type.has(Key.wraps) && type.has(Key.properties)) {
      type.fault(type.pointer, 'has both wraps and properties');
    }

    if (!type.has(Key.wraps) && !type.has(Key.properties)) {
      type.fault(type.pointer, 'has neither wraps nor properties');
    }

    final wraps = type.optional(Key.wraps, (_) => _scalar(type));
    final properties = type.optional(Key.properties, (key) => type.objects(key, PropertyDeclaration._read));
    if (type.hasFaults) {
      return null;
    }

    return ValueType(json: type.json, wraps: wraps, properties: properties ?? const {});
  }

  static ScalarType? _scalar(DeclarationReader type) {
    final text = type.string(Key.wraps);
    if (text == null) {
      return null;
    }

    final scalar = TypeExpression.parse(text);
    if (scalar is! ScalarType || scalar.name == Scalar.binary) {
      return type.fault(type.at(Key.wraps), 'is no scalar a value can wrap: $text');
    }

    return scalar;
  }
}

/// A type with a fixed set of members.
final class EnumType extends TypeDeclaration {
  final List<String> members;

  const EnumType({
    required super.json,
    required this.members,
  });

  static EnumType? _read(DeclarationReader type) {
    final members = type.strings(Key.members);
    if (members == null) {
      return null;
    }

    return EnumType(json: type.json, members: members);
  }
}

/// A type that takes its properties from those of another type, its source.
final class ProjectionType extends TypeDeclaration {
  /// The type it takes its properties from.
  final String source;

  /// Per property its path in [source]: `[id, state]` names them after their source, `{id: id, city:
  /// destination.city}` maps them.
  final Map<String, String> paths;

  const ProjectionType({
    required super.json,
    required this.source,
    required this.paths,
  });

  static ProjectionType? _read(DeclarationReader type) {
    final source = type.string(Key.source);
    final paths = _paths(type);
    if (type.hasFaults) {
      return null;
    }

    return ProjectionType(json: type.json, source: source!, paths: paths!);
  }

  /// The properties as a list of names or as a map of paths.
  static Map<String, String>? _paths(DeclarationReader type) {
    final properties = type.json[Key.properties];
    if (properties is Map) {
      return type.stringMap(Key.properties);
    }

    if (properties is List) {
      return _named(type.strings(Key.properties));
    }

    if (type.has(Key.properties)) {
      return type.fault(type.at(Key.properties), 'is no list of names, nor a map of paths');
    }

    return type.fault(type.pointer, 'has no properties');
  }

  /// Each property of [names] by the name of its source.
  static Map<String, String>? _named(List<String>? names) => switch (names) {
    final names? => Map.unmodifiable({for (final name in names) name: name}),
    null => null,
  };
}

/// A type that is one of its variants, told apart by a discriminator.
final class UnionType extends TypeDeclaration {
  /// The property that tells the variants apart.
  final String discriminator;

  /// Per value of the [discriminator], the type of that variant.
  final Map<String, String> variants;

  const UnionType({
    required super.json,
    required this.discriminator,
    required this.variants,
  });

  static UnionType? _read(DeclarationReader type) {
    final discriminator = type.string(Key.discriminator);
    final variants = type.stringMap(Key.variants);
    if (type.hasFaults) {
      return null;
    }

    return UnionType(json: type.json, discriminator: discriminator!, variants: variants!);
  }
}

/// A type that is not in the form its kind gives it: every fault, with where it is and why.
final class MalformedType extends TypeDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedType({
    required super.json,
    required this.faults,
  });
}

/// A property of an entity or a value, with its parsed type.
final class PropertyDeclaration {
  /// The property as written, with the keys the model does not read, such as `nullable` or a constraint.
  final JsonObject json;
  final TypeExpression type;

  const PropertyDeclaration(
    this.json,
    this.type,
  );

  static PropertyDeclaration? _read(DeclarationReader property) {
    final text = property.string(Key.type);
    if (text == null) {
      return null;
    }

    final type = TypeExpression.parse(text);
    if (type == null) {
      return property.fault(property.at(Key.type), 'is no type expression: $text');
    }

    return PropertyDeclaration(property.json, type);
  }

  @override
  String toString() => '$type';
}
