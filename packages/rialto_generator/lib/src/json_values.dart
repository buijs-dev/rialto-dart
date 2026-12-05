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

import 'decimal_number.dart';

/// [value] as a JSON object, or an empty map when it is not a map.
///
/// A key that is not a string becomes its text, as `LocatedDocument` reads one, so that no read of the map fails on
/// the type of a key. Two keys with the same text, such as `1` and `'1'`, then become one; `keyTwiceFault` reports
/// that.
Map<String, Object?> asMap(Object? value) {
  if (value is Map<String, Object?>) {
    return value;
  }

  if (value is Map) {
    return {for (final MapEntry(:key, :value) in value.entries) '$key': value};
  }

  return const {};
}

/// [value] as a JSON array, or an empty list when it is not a list.
List<Object?> asList(Object? value) => value is List ? value : const [];

/// [value] as a string, or null when it is not a string.
String? asString(Object? value) => value is String ? value : null;

/// [value] as an exact number, or null when it is not a number or is a `double` that is NaN or infinite.
///
/// A `double`, which only a map made in Dart holds, becomes its shortest text.
DecimalNumber? asNumber(Object? value) {
  if (value is DecimalNumber) {
    return value;
  }

  if (value is int || value is BigInt) {
    return DecimalNumber('$value');
  }

  if (value is double && value.isFinite) {
    return DecimalNumber('$value');
  }

  return null;
}

/// Whether [a] and [b] are the same JSON value: lists by their elements in order, objects by their entries in any
/// order, and anything else by `==`.
bool jsonEquals(Object? a, Object? b) {
  if ((a, b) case (final List a, final List b)) {
    return a.length == b.length && a.indexed.every((item) => jsonEquals(item.$2, b[item.$1]));
  }

  if ((a, b) case (final Map a, final Map b)) {
    return a.length == b.length && a.entries.every((entry) => _hasEntry(b, entry));
  }

  return a == b;
}

/// Whether [map] holds [entry], with a value [jsonEquals] finds equal.
bool _hasEntry(Map<Object?, Object?> map, MapEntry<Object?, Object?> entry) =>
    map.containsKey(entry.key) && jsonEquals(entry.value, map[entry.key]);

/// The hash code of the JSON value [value], equal for values [jsonEquals] finds equal.
int jsonHash(Object? value) {
  if (value is List) {
    return Object.hashAll(value.map(jsonHash));
  }

  if (value is Map) {
    return Object.hashAllUnordered(value.entries.map((entry) => Object.hash(entry.key, jsonHash(entry.value))));
  }

  return value.hashCode;
}
