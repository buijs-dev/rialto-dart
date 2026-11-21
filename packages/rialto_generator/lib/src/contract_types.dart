import 'contract.dart';
import 'located_document.dart';
import 'type_expression.dart';

/// Looks up the properties of types and shapes.
class ContractTypes {
  const ContractTypes(this.contract);

  final Contract contract;

  /// The properties of a type or shape, following a projection or a shape to its source; null for a name that has
  /// none, such as an enum, a union of values, or a projection or shape that is its own source.
  Map<String, Object?>? propertiesOf(String name) => _propertiesOf(name, const {});

  /// [open] holds what is being looked up, so that a circle ends where it meets itself: a projection or shape by its
  /// name while its source is followed, and a projection property as `Type.property` while its path is resolved.
  Map<String, Object?>? _propertiesOf(String name, Set<String> open) {
    if (open.contains(name)) {
      return null;
    }
    final type = contract.types[name];
    if (type != null) {
      final declaration = asMap(type);
      switch (declaration['kind']) {
        case 'entity' || 'value':
          return asMap(declaration['properties']);
        case 'union':
          final variants = asMap(
            declaration['variants'],
          ).values.map((name) => asMap(contract.types[name])).where((variant) => variant['kind'] == 'entity').toList();
          if (variants.isEmpty) {
            return null;
          }
          final first = variants.first;
          return Map.fromEntries(
            asMap(first['properties']).entries.where(
              (entry) =>
                  asList(first['identity']).contains(entry.key) &&
                  variants.every(
                    (variant) =>
                        asList(variant['identity']).contains(entry.key) &&
                        asMap(asMap(variant['properties'])[entry.key])['type'] == asMap(entry.value)['type'],
                  ),
            ),
          );
        case 'projection':
          // Each projection property is the property its source path ends in.
          if (_propertiesOf(declaration['source'] as String, {...open, name}) == null) {
            return null;
          }
          return {
            for (final property in projectionPaths(declaration).keys) property: ?_propertyOf(name, property, open),
          };
        default:
          return null;
      }
    }
    final shape = contract.shapes[name];
    return shape == null ? null : _propertiesOf(asMap(shape)['source'] as String, {...open, name});
  }

  /// Per projection property its source path: `[id, state]` names them after their source,
  /// `{id: id, city: destination.city}` maps them.
  Map<String, String> projectionPaths(Map<String, Object?> projection) {
    final properties = projection['properties'];
    if (properties is List) {
      return {for (final name in properties.whereType<String>()) name: name};
    }
    return asMap(properties).map((name, path) => MapEntry(name, path as String));
  }

  /// The property [property] of the type [owner]. For a projection it resolves the path of that property only, not
  /// of every property: a path may pass through a type that refers back to the projection (`parent.id`, where
  /// `parent` is the projection itself), and only a property whose path leads back to that same property is a circle.
  Map<String, Object?>? _propertyOf(String owner, String property, Set<String> open) {
    final declaration = asMap(contract.types[owner]);
    if (declaration['kind'] != 'projection') {
      final found = _propertiesOf(owner, open)?[property];
      return found == null ? null : asMap(found);
    }
    final path = projectionPaths(declaration)[property];
    final key = '$owner.$property';
    if (path == null || open.contains(key)) {
      return null;
    }
    return _propertyAt(declaration['source'] as String, path, {...open, key});
  }

  /// The property the path [path] from the type [root] ends in, such as `destination.city` from `Shipment`, through
  /// a list or set to its elements; null when a segment does not resolve.
  Map<String, Object?>? _propertyAt(String root, String path, Set<String> open) {
    var owner = root;
    Map<String, Object?>? property;
    for (final segment in path.split('.')) {
      property = _propertyOf(owner, segment, open);
      if (property == null) {
        return null;
      }
      final expression = TypeExpression.parse(property['type'] as String);
      if (expression == null) {
        return null;
      }
      final element = switch (expression) {
        ListType(:final element) || SetType(:final element) => element,
        _ => expression,
      };
      // A scalar has no properties: a further segment does not resolve.
      owner = element is NamedType ? element.name : '';
    }
    return property;
  }

  /// The properties a type or shape carries, a shape only those it selects.
  Map<String, Object?> carriedProperties(String name) {
    final shape = contract.shapes[name];
    if (shape == null) {
      return propertiesOf(name) ?? const {};
    }
    final source = propertiesOf(asString(asMap(shape)['source']) ?? '') ?? const {};
    return {
      for (final key in asMap(asMap(shape)['properties']).keys)
        if (source.containsKey(key)) key: source[key],
    };
  }
}
