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

/// Where an element of a contract or a source document is: a file, a position in it when known, and a JSON Pointer.
final class Location {
  final String file;
  final int? line;
  final int? column;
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

  /// The file name, the line and column when known and the pointer, such as `shipment.rialto.yaml:12:7 #/types/Order`.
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
