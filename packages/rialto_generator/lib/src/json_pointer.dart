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

/// An array index of a JSON Pointer: `0`, or digits without a leading zero (RFC 6901).
final _index = RegExp(r'^(0|[1-9][0-9]*)$');

/// A `~` that does not start an escape: only `~0` and `~1` are one (RFC 6901).
final _invalidEscape = RegExp(r'~(?![01])');

/// A JSON Pointer (RFC 6901), such as `/types/Order`: where an element is in a document.
extension type const JsonPointer(String text) implements String {
  /// The pointer of the whole document.
  static const root = JsonPointer('');

  /// The pointer of [key] in the object at this pointer.
  JsonPointer child(String key) => JsonPointer('$text/${pointerSegment(key)}');

  /// The pointer of the element at [index] in the list at this pointer.
  JsonPointer element(int index) => JsonPointer('$text/$index');
}

/// Escapes one JSON Pointer segment (RFC 6901).
String pointerSegment(String name) => name.replaceAll('~', '~0').replaceAll('/', '~1');

/// The element of [root] at [pointer] (RFC 6901), or null when there is none or when [pointer] is not a valid JSON
/// Pointer.
Object? elementAt(Object? root, String pointer) {
  if (pointer.isEmpty) {
    return root;
  }

  if (!pointer.startsWith('/')) {
    return null;
  }

  Object? current = root;
  for (final raw in pointer.substring(1).split('/')) {
    if (_invalidEscape.hasMatch(raw)) {
      return null;
    }

    current = _child(current, raw.replaceAll('~1', '/').replaceAll('~0', '~'));
  }

  return current;
}

/// The child [key] of [parent], by a key of a map or an index of a list, or null when it has no such child.
///
/// A child that holds null has no children either, so the two cases need not be told apart.
Object? _child(Object? parent, String key) {
  if (parent is Map) {
    return parent[key];
  }

  if (parent is List) {
    final index = _index.hasMatch(key) ? int.tryParse(key) : null;
    return index != null && index < parent.length ? parent[index] : null;
  }

  return null;
}
