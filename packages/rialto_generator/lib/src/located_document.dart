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

import 'package:meta/meta.dart';

import 'json_object.dart';
import 'json_pointer.dart';
import 'location.dart';

/// Where an element was read: its file, which differs per fragment of a contract over several files (K5.5), line and
/// column.
typedef Position = (String file, int line, int column);

/// A YAML or JSON document as plain Dart values, with the line and column of every element; `readDocument` reads one.
///
/// A number is an `int`, a `BigInt` when it does not fit one, or a `DecimalNumber` when it has a fraction or an
/// exponent, so that no value passes through binary floating point (K2.1); only `.inf` and `.nan`, which are no JSON,
/// stay a `double`. A key that is not a string, such as `200` under `responses` of an OpenAPI document, is read as
/// its text. Its maps and lists are unmodifiable.
final class LocatedDocument {
  final String file;

  /// The document, a mapping of maps, lists, strings, numbers, booleans and null.
  final JsonObject root;

  /// The position of every element, by JSON Pointer; read through [locate].
  final Map<String, Position> _positions;

  /// A document whose positions may span files, as those of a bundled contract do; [file] is the root.
  ///
  /// Internal: the tooling, not a generator, puts a document together from its fragments.
  @internal
  LocatedDocument.bundled({
    required this.file,
    required this.root,
    required Map<String, (String file, int line, int column)> positions,
  }) : _positions = positions;

  /// Escapes one JSON Pointer segment (RFC 6901), such as a name in `/operations/<name>`.
  static String segment(String name) => pointerSegment(name);

  /// The location of [pointer], or of its nearest ancestor with a known position. The position of a key of a mapping
  /// is where the key is written.
  Location locate(String pointer) {
    var current = pointer;
    while (true) {
      final position = _positions[current];
      if (position != null) {
        return Location(file: position.$1, line: position.$2, column: position.$3, pointer: pointer);
      }

      if (current.isEmpty) {
        return Location(file: file, pointer: pointer);
      }

      final slash = current.lastIndexOf('/');
      current = slash <= 0 ? '' : current.substring(0, slash);
    }
  }

  /// The element at [pointer], or null when there is none.
  Object? at(String pointer) => elementAt(root, pointer);
}
