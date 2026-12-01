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
import 'shapes.dart';
import 'type_expression.dart';
import 'types.dart';

/// A resolved property path: the declaration of its final property, and whether it crossed or ends in a list or a set.
typedef ResolvedPath = ({PropertyDeclaration property, bool crossesCollection});

/// Looks up the properties of types and shapes, and resolves property paths.
///
/// Several kinds of type have no property list of their own: a projection takes its properties from its source, a
/// shape from the type it shapes, and a union only shares the identity of its variants.
final class ContractTypes {
  final Contract contract;

  const ContractTypes(this.contract);

  /// The properties of a type or shape, following a projection or a shape to its source; for a union the identity
  /// properties every variant has with the same type. Null for a name that has none, such as an enum, a value that
  /// wraps a scalar, a union of values, a malformed type or shape, or a projection or shape whose sources go round in
  /// a circle.
  Map<String, PropertyDeclaration>? propertiesOf(String name) => _propertiesOf(name, const _Open.none());

  /// The properties a type or shape carries, as declared in its source; for a shape only those it selects.
  ///
  /// The shape's own entry of a property, with its role and any constraint it tightens, is in [Shape.properties]:
  /// this gives the declaration that entry refines, such as its type.
  Map<String, PropertyDeclaration> carriedProperties(String name) {
    final properties = propertiesOf(name) ?? const {};
    final shape = _shape(name);
    if (shape == null) {
      return properties;
    }

    return Map.unmodifiable({for (final key in shape.properties.keys) key: ?properties[key]});
  }

  /// Resolves the dotted property [path] (`destination.city`) from the type or shape [root], stepping through named
  /// types and shapes and the elements of lists and sets; null when a segment is not a property of the one before it.
  ResolvedPath? resolvePath(String root, String path) => _resolve(root: root, path: path, open: const _Open.none());

  Map<String, PropertyDeclaration>? _propertiesOf(String name, _Open open) {
    if (open.hasType(name)) {
      return null;
    }

    return switch (contract.types[name]) {
      null => _propertiesOfShape(name, open),
      ValueType(wraps: _?) => null,
      EntityType(:final properties) || ValueType(:final properties) => properties,
      final UnionType union => _sharedIdentity(union),
      final ProjectionType projection => _propertiesOfProjection(name: name, projection: projection, open: open),
      EnumType() || MalformedType() => null,
    };
  }

  /// The properties of the type the shape [name] shapes; null when [name] is no shape, or a malformed one.
  Map<String, PropertyDeclaration>? _propertiesOfShape(String name, _Open open) {
    final shape = _shape(name);
    if (shape == null) {
      return null;
    }

    return _propertiesOf(shape.source, open.withType(name));
  }

  /// Each property of the projection [name] is the property its source path ends in; none when its source has none.
  Map<String, PropertyDeclaration>? _propertiesOfProjection({
    required String name,
    required ProjectionType projection,
    required _Open open,
  }) {
    if (!_hasProperties(projection.source, open.withType(name))) {
      return null;
    }

    return Map.unmodifiable({
      for (final property in projection.paths.keys)
        property: ?_propertyOf(owner: name, property: property, open: open)?.property,
    });
  }

  /// Whether the type or shape [name] has properties, following a projection or a shape to its source without
  /// resolving the paths of the projection.
  bool _hasProperties(String name, _Open open) {
    if (open.hasType(name)) {
      return false;
    }

    return switch (_sourceOf(name)) {
      final source? => _hasProperties(source, open.withType(name)),
      null => _propertiesOf(name, open) != null,
    };
  }

  /// The type or shape a projection or a shape [name] takes its properties from; null for any other name.
  String? _sourceOf(String name) {
    final type = contract.types[name];
    if (type is ProjectionType) {
      return type.source;
    }

    return _shape(name)?.source;
  }

  /// The shape [name]; null when it is no shape, a malformed one, or when a type has that name, as a type comes first.
  /// The shapes are read only when no type has the name.
  Shape? _shape(String name) {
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
  Map<String, PropertyDeclaration>? _sharedIdentity(UnionType union) {
    final entities = [
      for (final name in union.variants.values)
        if (contract.types[name] case final EntityType entity) entity,
    ];

    if (entities.isEmpty || entities.length != union.variants.length) {
      return null;
    }

    bool isSharedIdentity(String name, PropertyDeclaration declaration) =>
        entities.every((entity) => entity.identity.contains(name) && entity.properties[name]?.type == declaration.type);

    return Map.unmodifiable({
      for (final MapEntry(:key, :value) in entities.first.properties.entries)
        if (isSharedIdentity(key, value)) key: value,
    });
  }

  /// The property [property] of the type or shape [owner], and whether reaching it crossed a list or a set. A shape
  /// gives that of its source. For a projection it resolves the path of that property only, not of every property: a
  /// path may pass through a type that refers back to the projection (`parent.id`, where `parent` is the projection
  /// itself), and only a property whose path leads back to that same property is a circle. A path that crosses a
  /// collection makes its property cross one too.
  ResolvedPath? _propertyOf({required String owner, required String property, required _Open open}) {
    final type = contract.types[owner];
    if (type is ProjectionType) {
      return _propertyOfProjection(owner: owner, projection: type, property: property, open: open);
    }

    final shape = _shape(owner);
    if (shape != null) {
      return _propertyOfShape(owner: owner, shape: shape, property: property, open: open);
    }

    return switch (_propertiesOf(owner, open)?[property]) {
      final declaration? => (property: declaration, crossesCollection: false),
      null => null,
    };
  }

  /// The property [property] of the shape [owner]: that of its source. A path may pass through a type that refers
  /// back to the shape, as for a projection: only a property that leads back to that same property is a circle.
  ResolvedPath? _propertyOfShape({
    required String owner,
    required Shape shape,
    required String property,
    required _Open open,
  }) {
    if (open.hasProperty(owner, property)) {
      return null;
    }

    return _propertyOf(owner: shape.source, property: property, open: open.withProperty(owner, property));
  }

  /// The property [property] of the projection [owner]: the property its path ends in.
  ResolvedPath? _propertyOfProjection({
    required String owner,
    required ProjectionType projection,
    required String property,
    required _Open open,
  }) {
    final path = projection.paths[property];
    if (path == null) {
      return null;
    }

    if (open.hasProperty(owner, property)) {
      return null;
    }

    return _resolve(root: projection.source, path: path, open: open.withProperty(owner, property));
  }

  ResolvedPath? _resolve({required String root, required String path, required _Open open}) {
    final segments = path.split('.');
    var owner = root;
    var crossesCollection = false;

    for (final (index, segment) in segments.indexed) {
      final resolved = _propertyOf(owner: owner, property: segment, open: open);
      if (resolved == null) {
        return null;
      }

      final property = resolved.property;
      final (element, isCollection) = _elementOf(property.type);
      crossesCollection |= resolved.crossesCollection || isCollection;

      if (index == segments.length - 1) {
        return (property: property, crossesCollection: crossesCollection);
      }

      // A scalar has no properties: a further segment does not resolve.
      if (element is! NamedType) {
        return null;
      }

      owner = element.name;
    }

    return null;
  }

  /// The element of a list or a set, and true; else [type] itself, and false.
  static (TypeExpression, bool) _elementOf(TypeExpression type) {
    if (type is ListType) {
      return (type.element, true);
    }

    if (type is SetType) {
      return (type.element, true);
    }

    return (type, false);
  }
}

/// What is being looked up, so that a circle ends where it meets itself: a projection or shape by its name while its
/// source is followed, and a property of a projection or shape while its path is resolved.
final class _Open {
  final Set<String> _types;
  final Set<(String, String)> _properties;

  const _Open.none() : _types = const {}, _properties = const {};

  const _Open._(
    this._types,
    this._properties,
  );

  bool hasType(String name) => _types.contains(name);

  bool hasProperty(String owner, String property) => _properties.contains((owner, property));

  _Open withType(String name) => _Open._({..._types, name}, _properties);

  _Open withProperty(String owner, String property) => _Open._(_types, {..._properties, (owner, property)});
}
