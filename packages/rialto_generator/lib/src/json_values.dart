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

/// [value] as a JSON object, or an empty map when it is not a map. A key that is not a string is read as its text,
/// as `LocatedDocument` reads one, so that no read of the map fails on its type.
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
