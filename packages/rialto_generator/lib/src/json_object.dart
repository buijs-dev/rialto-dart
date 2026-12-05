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

import 'json_values.dart';

/// A JSON object of a contract or a source document, such as a section or a declaration as written.
///
/// It is a `Map<String, Object?>`, so every map operation works on it. [string], [object] and [list] add reads that
/// never throw: they give the value under a key in the form they name, or null or empty when it is in another form.
///
/// The objects of a document that `readDocument` read are unmodifiable; an object made in Dart stays as it was made.
extension type const JsonObject(Map<String, Object?> _json) implements Map<String, Object?> {
  /// The string under [key], or null when there is no string under it.
  String? string(String key) => asString(_json[key]);

  /// The object under [key], or an empty object when there is no object under it.
  JsonObject object(String key) => JsonObject(asMap(_json[key]));

  /// The list under [key], or an empty list when there is no list under it.
  List<Object?> list(String key) => asList(_json[key]);
}
