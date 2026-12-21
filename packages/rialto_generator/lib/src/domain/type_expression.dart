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

/// A parsed type expression of the contract format, such as `decimal(8,3)`, `Address` or `list<string?>` (K2.12).
///
/// Switch over the subclasses to handle each form: [TypeExpressionScalar] for a built-in scalar, [TypeExpressionNamed] for a type or
/// shape of the contract, and [TypeExpressionList], [TypeExpressionSet] and [TypeExpressionMap] for a collection. Whether an element or a value
/// may be null is a flag of the collection, such as [TypeExpressionList.nullableElements].
sealed class TypeExpression {
  static const _scalars = {
    ContractScalar.boolean,
    ContractScalar.int32,
    ContractScalar.int64,
    ContractScalar.decimal,
    ContractScalar.float64,
    ContractScalar.string,
    ContractScalar.uuid,
    ContractScalar.date,
    ContractScalar.localTime,
    ContractScalar.localDateTime,
    ContractScalar.instant,
    ContractScalar.offsetDateTime,
    ContractScalar.zonedDateTime,
    ContractScalar.duration,
    ContractScalar.period,
    ContractScalar.bytes,
    ContractScalar.json,
    ContractScalar.binary,
  };

  /// The scalars that may be the key of a map.
  static const _mapKeys = {
    ContractScalar.string,
    ContractScalar.uuid,
    ContractScalar.int32,
    ContractScalar.int64,
    ContractScalar.date,
  };

  /// `decimal(p,s)`, with each of `p` and `s` written as `0` or without leading zeros (K2.12).
  static final _decimal = RegExp('^${ContractScalar.decimal}\\((0|[1-9]\\d*),(0|[1-9]\\d*)\\)\$');
  static final _collection = RegExp(
    '^(${ContractCollection.list}|${ContractCollection.set}|${ContractCollection.map})<(.+)>\$',
  );

  /// The largest precision of a decimal (K2.12).
  static const _maxPrecision = 38;

  const TypeExpression();

  /// The names of the contract types this expression refers to, such as `[Colour, Line]` for `map<Colour, Line>`.
  List<String> names() => switch (this) {
    TypeExpressionScalar() => const [],
    TypeExpressionNamed(:final name) => [name],
    TypeExpressionList(:final element) => element.names(),
    TypeExpressionSet(:final element) => element.names(),
    TypeExpressionMap(:final key, :final value) => [...key.names(), ...value.names()],
  };

  /// Parses [text] as a type expression, or returns null when it is not a valid one (K2.12).
  ///
  /// Collections do not nest: the element, key and value of a collection are a scalar or a named type. The text is
  /// taken exactly as written, so it may have no space around it or inside it, except the one space a map may have
  /// after its comma.
  ///
  /// Some expressions parse although the contract format forbids them, because ruling them out needs the rest of the
  /// contract or a rule the `rialto` command line checks. A map key that is a named type parses, though it must be
  /// an enum (K2.12), and `binary` parses as an element or map value, though K2.11 forbids it there.
  static TypeExpression? parse(String text) {
    final collection = _collection.firstMatch(text);
    if (collection == null) {
      return _parseSingle(text);
    }

    final kind = collection.group(1)!;
    final arguments = collection.group(2)!;
    if (kind == ContractCollection.map) {
      return _parseMap(arguments);
    }

    final element = _parseElement(arguments);
    if (element == null) {
      return null;
    }

    if (kind == ContractCollection.list) {
      return TypeExpressionList(element.$1, element.$2);
    }

    return TypeExpressionSet(element.$1, element.$2);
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

    if (key is TypeExpressionScalar && !_mapKeys.contains(key.name)) {
      return null;
    }

    final rest = arguments.substring(comma + 1);
    final value = _parseElement(rest.startsWith(' ') ? rest.substring(1) : rest);
    if (value == null) {
      return null;
    }

    return TypeExpressionMap(key: key, value: value.$1, nullableValues: value.$2);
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
      return TypeExpressionScalar(name: text);
    }

    if (ContractTextForm.typeName.matches(text)) {
      return TypeExpressionNamed(text);
    }

    return null;
  }

  /// `decimal(p,s)` from a match of [_decimal]: null unless 1 ≤ p ≤ 38 and 0 ≤ s ≤ p (K2.12).
  static TypeExpression? _parseDecimal(RegExpMatch match) {
    final precision = int.tryParse(match.group(1)!);
    final scale = int.tryParse(match.group(2)!);
    if (precision == null || scale == null) {
      return null;
    }

    final withinPrecision = precision >= 1 && precision <= _maxPrecision;
    if (!withinPrecision || scale > precision) {
      return null;
    }

    return TypeExpressionScalar(name: ContractScalar.decimal, precision: precision, scale: scale);
  }

  /// The expression in its canonical form, such as `decimal(8,3)` or `map<string, Thing?>`: like the contract writes
  /// it, but always with one space after the comma of a map.
  @override
  String toString() => switch (this) {
    TypeExpressionScalar(:final name, :final precision?, :final scale?) => '$name($precision,$scale)',
    TypeExpressionScalar(:final name) => name,
    TypeExpressionNamed(:final name) => name,
    TypeExpressionList(:final element, :final nullableElements) =>
      '${ContractCollection.list}<$element${nullableElements ? '?' : ''}>',
    TypeExpressionSet(:final element, :final nullableElements) =>
      '${ContractCollection.set}<$element${nullableElements ? '?' : ''}>',
    TypeExpressionMap(:final key, :final value, :final nullableValues) =>
      '${ContractCollection.map}<$key, $value${nullableValues ? '?' : ''}>',
  };
}

/// A built-in scalar, such as `string`, `instant` or `decimal(8,3)`.
final class TypeExpressionScalar extends TypeExpression {
  /// The name of the scalar, such as `string` or `decimal`, without precision and scale.
  final String name;

  /// For a `decimal`, the total number of digits, from 1 to 38; null for any other scalar.
  final int? precision;

  /// For a `decimal`, the number of digits after the decimal point, at most [precision]; null for any other scalar.
  final int? scale;

  const TypeExpressionScalar({
    required this.name,
    this.precision,
    this.scale,
  });

  @override
  bool operator ==(Object other) =>
      other is TypeExpressionScalar && (other.name, other.precision, other.scale) == (name, precision, scale);

  @override
  int get hashCode => Object.hash(name, precision, scale);
}

/// A type or shape of the contract, by its name, such as `Address`.
///
/// The name is not resolved: look it up in `Contract.types` or `Contract.shapes`.
final class TypeExpressionNamed extends TypeExpression {
  /// The name of the type or shape.
  final String name;

  const TypeExpressionNamed(this.name);

  @override
  bool operator ==(Object other) => other is TypeExpressionNamed && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

/// An ordered collection, `list<T>`, or `list<T?>` when its elements may be null.
final class TypeExpressionList extends TypeExpression {
  /// The type of each element: a scalar or a named type.
  final TypeExpression element;

  /// Whether an element may be null, as in `list<T?>`.
  final bool nullableElements;

  const TypeExpressionList(
    this.element,
    this.nullableElements,
  );

  @override
  bool operator ==(Object other) =>
      other is TypeExpressionList && (other.element, other.nullableElements) == (element, nullableElements);

  @override
  int get hashCode => Object.hash(ContractCollection.list, element, nullableElements);
}

/// A collection without duplicates, `set<T>`, or `set<T?>` when its elements may be null.
final class TypeExpressionSet extends TypeExpression {
  /// The type of each element: a scalar or a named type.
  final TypeExpression element;

  /// Whether an element may be null, as in `set<T?>`.
  final bool nullableElements;

  const TypeExpressionSet(
    this.element,
    this.nullableElements,
  );

  @override
  bool operator ==(Object other) =>
      other is TypeExpressionSet && (other.element, other.nullableElements) == (element, nullableElements);

  @override
  int get hashCode => Object.hash(ContractCollection.set, element, nullableElements);
}

/// A map, `map<K, V>`, or `map<K, V?>` when its values may be null.
final class TypeExpressionMap extends TypeExpression {
  /// The type of each key: `string`, `uuid`, `int32`, `int64`, `date`, or an enum by its name.
  final TypeExpression key;

  /// The type of each value: a scalar or a named type.
  final TypeExpression value;

  /// Whether a value may be null, as in `map<K, V?>`.
  final bool nullableValues;

  const TypeExpressionMap({
    required this.key,
    required this.value,
    required this.nullableValues,
  });

  @override
  bool operator ==(Object other) =>
      other is TypeExpressionMap && (other.key, other.value, other.nullableValues) == (key, value, nullableValues);

  @override
  int get hashCode => Object.hash(ContractCollection.map, key, value, nullableValues);
}
