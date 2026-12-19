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
import 'json_object.dart';
import 'json_values.dart';

/// Any JSON value of the contract, such as the value of a default: null, a boolean, a number, a string, an array or
/// an object.
///
/// Each getter gives the value in one form, or null when it is in another, so none throws. Because null is also a
/// valid JSON value, use [isNull] to tell a JSON null apart from a value of another form.
extension type const JsonValue(Object? value) {
  /// Whether the value is the JSON null.
  bool get isNull => value == null;

  /// The value as a boolean, or null when it is not one.
  bool? get boolean {
    final flag = value;
    return flag is bool ? flag : null;
  }

  /// The value as an exact number, or null when it is not one.
  DecimalNumber? get number => asNumber(value);

  /// The value as a string, or null when it is not one.
  String? get string => asString(value);

  /// The elements of the array, each as a [JsonValue], or null when the value is not an array.
  List<JsonValue>? get list {
    final items = value;
    if (items is! List) {
      return null;
    }

    return List.unmodifiable([for (final item in items) JsonValue(item)]);
  }

  /// The value as an object, or null when it is not one.
  JsonObject? get object {
    final entries = value;
    if (entries is! Map) {
      return null;
    }

    return JsonObject(asMap(entries));
  }
}
