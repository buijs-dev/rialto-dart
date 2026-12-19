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

import '../json/json_object.dart';
import '../json/json_pointer.dart';
import 'location.dart';

/// Where an element was read: its file, line and column. The file may differ per element in a document put together
/// from the fragments of a contract over several files (K5.5).
typedef Position = (String file, int line, int column);

/// A YAML or JSON document as plain, unmodifiable Dart values, with the line and column of every element;
/// `readDocument` reads one.
///
/// Numbers stay exact, so that no value passes through binary floating point (K2.1). An integer is an `int`, or a
/// `BigInt` when it does not fit one, and a number with a fraction or an exponent is a `DecimalNumber`. Only `.inf`
/// and `.nan`, which are not JSON, stay a `double`.
///
/// Every key is a string. A key that YAML reads as something else, such as `200` under `responses` in an OpenAPI
/// document, becomes its text as written.
final class LocatedDocument {
  /// The path of the file, as it was given to `readDocument`.
  final String file;

  /// The whole document: a mapping of maps, lists, strings, numbers, booleans and null.
  final JsonObject root;

  /// The position of every element, by JSON Pointer; read through [locate].
  final Map<String, Position> _positions;

  /// A document with the given [positions], which may span several files; [file] is the file of the root.
  ///
  /// Internal: `readDocument` makes a document, and later the tooling will hand over a bundled contract with the
  /// positions of its fragments. A generator does not make one itself. A document that `readDocument` read has
  /// positions in its own file only, so a bundled contract read from disk locates every element in the bundled file.
  @internal
  LocatedDocument.bundled({
    required this.file,
    required this.root,
    required Map<String, (String file, int line, int column)> positions,
  }) : _positions = positions;

  /// Escapes [name] for use as one segment of a JSON Pointer (RFC 6901), such as the name in `/operations/<name>`.
  ///
  /// A name may hold `/` or `~`, as an OpenAPI path does, so build a pointer from names with this.
  static String segment(String name) => pointerSegment(name);

  /// The location of the element at [pointer], for a diagnostic.
  ///
  /// The position of an entry of a mapping is where its key is written. For a pointer to an element that does not
  /// exist, such as a key that is missing, it gives the position of the nearest ancestor that does, and still
  /// reports [pointer] itself. An alias is located where its anchor is (see `readDocument`).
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

  /// The element at [pointer], or null when there is none or [pointer] is not a valid JSON Pointer.
  Object? at(String pointer) => elementAt(root, pointer);
}
