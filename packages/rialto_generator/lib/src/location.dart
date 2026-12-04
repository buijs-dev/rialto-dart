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

import 'package:path/path.dart' as p;

/// Where an element of a contract or a source document is: the file, the line and column when known, and the JSON
/// Pointer of the element.
final class Location {
  /// The path of the file, as it was given to `readDocument`.
  final String file;

  /// The line, counted from 1, or null when it is not known.
  final int? line;

  /// The column, counted from 1, or null when it is not known.
  final int? column;

  /// The JSON Pointer of the element, or empty for the whole document.
  final String pointer;

  const Location({
    required this.file,
    this.line,
    this.column,
    this.pointer = '',
  });

  @override
  bool operator ==(Object other) =>
      other is Location && (other.file, other.line, other.column, other.pointer) == (file, line, column, pointer);

  @override
  int get hashCode => Object.hash(file, line, column, pointer);

  /// The location as one line for a diagnostic, such as `shipment.rialto.yaml:12:7 #/types/Order`.
  ///
  /// It gives the file name without its directory, then the line and column as far as they are known, then the
  /// pointer when there is one.
  @override
  String toString() {
    final path = pointer.isNotEmpty ? ' #$pointer' : '';
    return '${p.basename(file)}${_position()}$path';
  }

  /// `:line:column`, `:line` when only the line is known, or nothing.
  String _position() {
    if (line == null) {
      return '';
    }

    if (column == null) {
      return ':$line';
    }

    return ':$line:$column';
  }
}
