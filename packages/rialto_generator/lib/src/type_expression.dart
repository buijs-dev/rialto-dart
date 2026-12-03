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

import 'contract_terms.dart';

/// A parsed type expression of the contract format, such as `decimal(8,3)` or `list<string?>` (K2.1).
sealed class TypeExpression {
  static const _scalars = {
    Scalar.boolean,
    Scalar.int32,
    Scalar.int64,
    Scalar.decimal,
    Scalar.float64,
    Scalar.string,
    Scalar.uuid,
    Scalar.date,
    Scalar.time,
    Scalar.localDateTime,
    Scalar.instant,
    Scalar.offsetDateTime,
    Scalar.zonedDateTime,
    Scalar.duration,
    Scalar.period,
    Scalar.bytes,
    Scalar.json,
    Scalar.binary,
  };

  /// Scalars that can be the key of a map.
  static const _mapKeys = {Scalar.string, Scalar.uuid, Scalar.int32, Scalar.int64, Scalar.date};

  static final _decimal = RegExp('^${Scalar.decimal}\\((\\d+),(\\d+)\\)\$');
  static final _name = RegExp(r'^[A-Z][A-Za-z0-9]*$');
  static final _collection = RegExp('^(${Collection.list}|${Collection.set}|${Collection.map})<(.+)>\$');

  /// The largest precision or scale of a decimal: that of a 32-bit integer, as in the reference tooling.
  static const _maxDigits = 0x7fffffff;

  const TypeExpression();

  /// The named types this expression refers to.
  List<String> names() => switch (this) {
    ScalarType() => const [],
    NamedType(:final name) => [name],
    ListType(:final element) => element.names(),
    SetType(:final element) => element.names(),
    MapType(:final key, :final value) => [...key.names(), ...value.names()],
  };

  /// Parses [text], or returns null when it is not a valid type expression (K2.1). Collections do not nest: the
  /// element, key and value of a collection are a scalar or a named type. The text is taken as written: no space
  /// around it or inside, except the one space a map may have after its comma.
  static TypeExpression? parse(String text) {
    final collection = _collection.firstMatch(text);
    if (collection == null) {
      return _parseSingle(text);
    }

    final kind = collection.group(1)!;
    final arguments = collection.group(2)!;
    if (kind == Collection.map) {
      return _parseMap(arguments);
    }

    final element = _parseElement(arguments);
    if (element == null) {
      return null;
    }

    if (kind == Collection.list) {
      return ListType(element.$1, element.$2);
    }

    return SetType(element.$1, element.$2);
  }

  static TypeExpression? _parseMap(String arguments) {
    final comma = arguments.indexOf(',');
    if (comma < 0) {
      return null;
    }

    final key = _parseSingle(arguments.substring(0, comma));
    if (key == null) {
      return null;
    }

    if (key is ScalarType && !_mapKeys.contains(key.name)) {
      return null;
    }

    final rest = arguments.substring(comma + 1);
    final value = _parseElement(rest.startsWith(' ') ? rest.substring(1) : rest);
    if (value == null) {
      return null;
    }

    return MapType(key: key, value: value.$1, nullableValues: value.$2);
  }

  static (TypeExpression, bool)? _parseElement(String text) {
    final nullable = text.endsWith('?');
    final single = _parseSingle(nullable ? text.substring(0, text.length - 1) : text);
    return single == null ? null : (single, nullable);
  }

  static TypeExpression? _parseSingle(String text) {
    final decimal = _decimal.firstMatch(text);
    if (decimal != null) {
      return _parseDecimal(decimal);
    }

    if (_scalars.contains(text)) {
      return ScalarType(name: text);
    }

    if (_name.hasMatch(text)) {
      return NamedType(text);
    }

    return null;
  }

  /// `decimal(p,s)` from a match of [_decimal]. Null when the scale is larger than the precision, or when either has
  /// more digits than a 32-bit integer holds: the JSON Schema allows any number of digits there.
  static TypeExpression? _parseDecimal(RegExpMatch match) {
    final precision = int.tryParse(match.group(1)!);
    final scale = int.tryParse(match.group(2)!);
    if (precision == null || scale == null) {
      return null;
    }

    if (precision > _maxDigits || scale > precision) {
      return null;
    }

    return ScalarType(name: Scalar.decimal, precision: precision, scale: scale);
  }

  /// The expression as written in a contract, such as `decimal(8,3)` or `map<string, Thing?>`.
  @override
  String toString() => switch (this) {
    ScalarType(:final name, :final precision?, :final scale?) => '$name($precision,$scale)',
    ScalarType(:final name) => name,
    NamedType(:final name) => name,
    ListType(:final element, :final nullableElements) => '${Collection.list}<$element${nullableElements ? '?' : ''}>',
    SetType(:final element, :final nullableElements) => '${Collection.set}<$element${nullableElements ? '?' : ''}>',
    MapType(:final key, :final value, :final nullableValues) =>
      '${Collection.map}<$key, $value${nullableValues ? '?' : ''}>',
  };
}

final class ScalarType extends TypeExpression {
  final String name;
  final int? precision;
  final int? scale;

  const ScalarType({
    required this.name,
    this.precision,
    this.scale,
  });

  @override
  bool operator ==(Object other) =>
      other is ScalarType && (other.name, other.precision, other.scale) == (name, precision, scale);

  @override
  int get hashCode => Object.hash(name, precision, scale);
}

final class NamedType extends TypeExpression {
  final String name;

  const NamedType(this.name);

  @override
  bool operator ==(Object other) => other is NamedType && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

final class ListType extends TypeExpression {
  final TypeExpression element;
  final bool nullableElements;

  const ListType(
    this.element,
    this.nullableElements,
  );

  @override
  bool operator ==(Object other) =>
      other is ListType && (other.element, other.nullableElements) == (element, nullableElements);

  @override
  int get hashCode => Object.hash(Collection.list, element, nullableElements);
}

final class SetType extends TypeExpression {
  final TypeExpression element;
  final bool nullableElements;

  const SetType(
    this.element,
    this.nullableElements,
  );

  @override
  bool operator ==(Object other) =>
      other is SetType && (other.element, other.nullableElements) == (element, nullableElements);

  @override
  int get hashCode => Object.hash(Collection.set, element, nullableElements);
}

final class MapType extends TypeExpression {
  final TypeExpression key;
  final TypeExpression value;
  final bool nullableValues;

  const MapType({
    required this.key,
    required this.value,
    required this.nullableValues,
  });

  @override
  bool operator ==(Object other) =>
      other is MapType && (other.key, other.value, other.nullableValues) == (key, value, nullableValues);

  @override
  int get hashCode => Object.hash(Collection.map, key, value, nullableValues);
}
