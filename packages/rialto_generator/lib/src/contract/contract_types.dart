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

import 'contract.dart';
import 'contract_names.dart';
import '../domain/shape.dart';
import '../domain/type_expression.dart';
import '../domain/property_declaration.dart';
import '../domain/type_declaration.dart';

/// The result of resolving a property path: the declaration of the property it ends at, whether it passes through or
/// ends in a list or a set, and whether its value may be null.
///
/// The value may be null when any property on the path is nullable, or when the path passes through a collection
/// whose elements may be null, such as `list<Address?>` (domain profile, `properties` of a projection).
typedef ContractTypesPath = ({PropertyDeclaration property, bool crossesCollection, bool nullable});

/// Looks up the properties of the types and shapes of a contract, and resolves property paths through them.
///
/// Not every type lists its properties: a projection takes them from its source, a shape from the type it selects
/// from, and a union of entities only has the identity its variants share. This class follows those links, so a
/// generator does not have to, and stops at a circle instead of looping.
final class ContractTypes {
  /// The contract that supplies the type and shape declarations.
  final Contract contract;

  const ContractTypes(this.contract);

  /// The properties of the type or shape [name], or null if its property map cannot be resolved.
  ///
  /// For an entity or a value these are its own; a value without data gives an empty map. A projection gives, for
  /// each of its properties, the declaration its path ends at, made nullable when the path may meet null; a property
  /// whose path does not resolve, such as one that leads back to itself, is left out. A shape gives the declarations
  /// in its source of the properties it selects; the shape's own entry for each, with its role and any narrower
  /// constraint, is in [Shape.properties]. A union of entities gives the identity properties that every variant has
  /// under the same name and with the same type, which may be none.
  ///
  /// It is null for an enum, a value that wraps a scalar, a union of values, a malformed type or shape, an unknown
  /// name, and a projection or shape whose sources go round in a circle. When a type and a shape have the same name,
  /// the type wins.
  Map<String, PropertyDeclaration>? propertiesOf(String name) =>
      _propertiesOf(ContractTypeName(name), const _Open.none());

  /// Resolves the dotted property [path], such as `destination.city`, starting at the type or shape [root].
  ///
  /// Each step goes into a named type or shape, or into the element of a list or a set. It does not go into a map or
  /// a scalar. The result is null when a segment is not a property of what comes before it, such as a property that a
  /// shape does not select.
  ContractTypesPath? resolvePath(String root, String path) => _resolve(
    root: ContractTypeName(root),
    path: ContractPropertyPath(path),
    open: const _Open.none(),
  );

  Map<String, PropertyDeclaration>? _propertiesOf(ContractTypeName name, _Open open) {
    if (open.hasType(name)) {
      return null;
    }

    return switch (contract.types[name]) {
      null => _propertiesOfShape(name, open),
      TypeDeclarationValue(wraps: _?) => null,
      TypeDeclarationEntity(:final properties) || TypeDeclarationValue(:final properties) => properties,
      final TypeDeclarationUnion union => _sharedIdentity(union),
      final TypeDeclarationProjection projection => _propertiesOfProjection(
        name: name,
        projection: projection,
        open: open,
      ),
      TypeDeclarationEnum() || TypeDeclarationMalformed() => null,
    };
  }

  /// The properties the shape [name] selects, as its source declares them; null when [name] is not a shape, is a
  /// malformed one, or when its source has no properties.
  Map<String, PropertyDeclaration>? _propertiesOfShape(ContractTypeName name, _Open open) {
    final shape = _shape(name);
    if (shape == null) {
      return null;
    }

    final source = _propertiesOf(ContractTypeName(shape.source), open.withType(name));
    if (source == null) {
      return null;
    }

    return Map.unmodifiable({for (final key in shape.properties.keys) key: ?source[key]});
  }

  /// Each property of the projection [name] is the property its source path ends in, nullable when the path is; none
  /// when its source has none.
  Map<String, PropertyDeclaration>? _propertiesOfProjection({
    required ContractTypeName name,
    required TypeDeclarationProjection projection,
    required _Open open,
  }) {
    if (!_hasProperties(ContractTypeName(projection.source), open.withType(name))) {
      return null;
    }

    return Map.unmodifiable({
      for (final property in projection.paths.keys)
        property: ?_projected(_propertyOf(owner: name, property: ContractPropertyName(property), open: open)),
    });
  }

  /// Whether the type or shape [name] has properties, following a projection or a shape to its source without
  /// resolving the paths of the projection.
  bool _hasProperties(ContractTypeName name, _Open open) {
    if (open.hasType(name)) {
      return false;
    }

    return switch (_sourceOf(name)) {
      final source? => _hasProperties(source, open.withType(name)),
      null => _propertiesOf(name, open) != null,
    };
  }

  /// The type or shape a projection or a shape [name] takes its properties from; null for any other name.
  ContractTypeName? _sourceOf(ContractTypeName name) {
    final type = contract.types[name];
    if (type is TypeDeclarationProjection) {
      return ContractTypeName(type.source);
    }

    return switch (_shape(name)) {
      final shape? => ContractTypeName(shape.source),
      null => null,
    };
  }

  /// The shape [name], or null when it is not a shape, is a malformed one, or when a type has that name, since a type
  /// comes first. The shapes are read only when no type has the name.
  Shape? _shape(ContractTypeName name) {
    if (contract.types.containsKey(name)) {
      return null;
    }

    final shape = contract.shapes[name];
    if (shape is! Shape) {
      return null;
    }

    return shape;
  }

  /// The identity properties every variant of [union] has, with the same type; null unless every variant is an
  /// entity, as a variant without an identity shares none.
  Map<String, PropertyDeclaration>? _sharedIdentity(TypeDeclarationUnion union) {
    final entities = _entitiesOf(union);
    if (entities == null) {
      return null;
    }

    return Map.unmodifiable({
      for (final MapEntry(:key, :value) in entities.first.properties.entries)
        if (_isSharedIdentity(entities: entities, name: ContractPropertyName(key), declaration: value)) key: value,
    });
  }

  /// The variants of [union], when it has some and every one is an entity; else null.
  List<TypeDeclarationEntity>? _entitiesOf(TypeDeclarationUnion union) {
    final entities = union.variants.values
        .map((name) => contract.types[name])
        .whereType<TypeDeclarationEntity>()
        .toList();
    if (entities.isEmpty) {
      return null;
    }

    return entities.length == union.variants.length ? entities : null;
  }

  /// Whether every one of [entities] has [name] in its identity, with the type of [declaration].
  static bool _isSharedIdentity({
    required List<TypeDeclarationEntity> entities,
    required ContractPropertyName name,
    required PropertyDeclaration declaration,
  }) => entities.every((entity) => entity.identity.contains(name) && entity.properties[name]?.type == declaration.type);

  /// The declaration a projection property resolved to: nullable when its path is.
  static PropertyDeclaration? _projected(ContractTypesPath? resolved) {
    if (resolved == null) {
      return null;
    }

    return resolved.nullable ? resolved.property.asNullable() : resolved.property;
  }

  /// The property [property] of the type or shape [owner], and whether reaching it crossed a list or a set. A shape
  /// gives that of its source. For a projection it resolves the path of that property only, not of every property: a
  /// path may pass through a type that refers back to the projection (`parent.id`, where `parent` is the projection
  /// itself), and only a property whose path leads back to that same property is a circle. A path that crosses a
  /// collection makes its property cross one too.
  ContractTypesPath? _propertyOf({
    required ContractTypeName owner,
    required ContractPropertyName property,
    required _Open open,
  }) {
    final type = contract.types[owner];
    if (type is TypeDeclarationProjection) {
      return _propertyOfProjection(owner: owner, projection: type, property: property, open: open);
    }

    final shape = _shape(owner);
    if (shape != null) {
      return _propertyOfShape(owner: owner, shape: shape, property: property, open: open);
    }

    return switch (_propertiesOf(owner, open)?[property]) {
      final declaration? => (property: declaration, crossesCollection: false, nullable: declaration.nullable),
      null => null,
    };
  }

  /// The property [property] of the shape [owner]: that of its source, when the shape selects it. A path may pass
  /// through a type that refers back to the shape, as for a projection: only a property that leads back to that same
  /// property is a circle.
  ContractTypesPath? _propertyOfShape({
    required ContractTypeName owner,
    required Shape shape,
    required ContractPropertyName property,
    required _Open open,
  }) {
    if (!shape.properties.containsKey(property)) {
      return null;
    }

    if (open.hasProperty(owner, property)) {
      return null;
    }

    return _propertyOf(
      owner: ContractTypeName(shape.source),
      property: property,
      open: open.withProperty(owner, property),
    );
  }

  /// The property [property] of the projection [owner]: the property its path ends in.
  ContractTypesPath? _propertyOfProjection({
    required ContractTypeName owner,
    required TypeDeclarationProjection projection,
    required ContractPropertyName property,
    required _Open open,
  }) {
    final path = projection.paths[property];
    if (path == null) {
      return null;
    }

    if (open.hasProperty(owner, property)) {
      return null;
    }

    return _resolve(
      root: ContractTypeName(projection.source),
      path: ContractPropertyPath(path),
      open: open.withProperty(owner, property),
    );
  }

  ContractTypesPath? _resolve({
    required ContractTypeName root,
    required ContractPropertyPath path,
    required _Open open,
  }) {
    final segments = path.segments;
    var owner = root;
    var crossesCollection = false;
    var nullable = false;

    for (final (index, segment) in segments.indexed) {
      final resolved = _propertyOf(owner: owner, property: segment, open: open);
      if (resolved == null) {
        return null;
      }

      final property = resolved.property;
      final (element, isCollection, nullableElements) = _elementOf(property.type);
      crossesCollection |= resolved.crossesCollection || isCollection;
      nullable |= resolved.nullable;

      if (index == segments.length - 1) {
        return (property: property, crossesCollection: crossesCollection, nullable: nullable);
      }

      // A path that goes on through a nullable element may meet null there.
      nullable |= nullableElements;

      // A scalar or a map has no properties a path can step into: a further segment does not resolve.
      if (element is! TypeExpressionNamed) {
        return null;
      }

      owner = ContractTypeName(element.name);
    }

    return null;
  }

  /// The element of a list or a set, true, and whether its elements may be null; else [type] itself, and false twice.
  static (TypeExpression, bool, bool) _elementOf(TypeExpression type) => switch (type) {
    TypeExpressionList(:final element, :final nullableElements) => (element, true, nullableElements),
    TypeExpressionSet(:final element, :final nullableElements) => (element, true, nullableElements),
    TypeExpressionScalar() || TypeExpressionNamed() || TypeExpressionMap() => (type, false, false),
  };
}

/// What is being looked up, so that a circle ends where it meets itself: a projection or shape by its name while its
/// source is followed, and a property of a projection or shape while its path is resolved.
final class _Open {
  final Set<ContractTypeName> _types;
  final Set<(ContractTypeName, ContractPropertyName)> _properties;

  const _Open.none() : _types = const {}, _properties = const {};

  const _Open._(
    this._types,
    this._properties,
  );

  bool hasType(ContractTypeName name) => _types.contains(name);

  bool hasProperty(ContractTypeName owner, ContractPropertyName property) => _properties.contains((owner, property));

  _Open withType(ContractTypeName name) => _Open._({..._types, name}, _properties);

  _Open withProperty(ContractTypeName owner, ContractPropertyName property) =>
      _Open._(_types, {..._properties, (owner, property)});
}
