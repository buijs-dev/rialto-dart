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

import 'dart:io';

import 'package:yaml/yaml.dart';

import 'decimal_number.dart';
import 'document_result.dart';
import 'json_object.dart';
import 'json_pointer.dart';
import 'located_document.dart';
import 'location.dart';

/// Reads the document [file]: from [text] when given, and then the file is not read and need not exist, else from the
/// file. [file] names the document in every [Location] it gives. JSON is read as YAML, of which it is a subset.
///
/// The text holds one document, which is a mapping, as every contract, fragment and source is; an empty text is an
/// empty mapping. A file that cannot be read, a text that is no YAML, a second document, a key used twice, and a list
/// or a single value at the top give [UnreadableDocument], with the line and column of the fault when the text has
/// one.
///
/// What `package:yaml` limits:
/// - an alias (`*name`) is located where its anchor (`&name`) is, as `package:yaml` keeps no position of its own for
///   it;
/// - some tagged numbers, such as `!!float 1` and `!!int 9223372036854775808`, give [UnreadableDocument] although they
///   are YAML; written without the tag they read exactly;
/// - two keys that `package:yaml` reads as the same number, such as `0xFFFFFFFFFFFFFFFF` and `-1`, give
///   [UnreadableDocument] as a key used twice.
///
/// This is the adapter of the library: the one place that touches the file system and `package:yaml`.
DocumentResult readDocument(String file, {String? text}) {
  final String source;
  try {
    source = text ?? File(file).readAsStringSync();
  } on FileSystemException catch (e) {
    return _fileFault(file, e);
  }

  final YamlNode node;
  try {
    node = loadYamlNode(source);
  } on YamlException catch (e) {
    return _yamlFault(file, e);
  } on Error catch (e) {
    // package:yaml fails on some tagged numbers, such as `!!float 1` and `!!int ""`, with an error of its own.
    return UnreadableDocument(Location(file: file), 'The text cannot be read as YAML: $e');
  }

  if (node is YamlMap) {
    return _mappingDocument(file, node);
  }

  if (node is YamlList) {
    return _notMapping(file: file, node: node, found: 'a list');
  }

  // An empty text: package:yaml gives a scalar without a style, whose value is null too, so before `null` below.
  if (node is YamlScalar && node.style == ScalarStyle.ANY) {
    return ReadDocument(LocatedDocument.bundled(file: file, root: const JsonObject({}), positions: const {}));
  }

  if (node.value == null) {
    return _notMapping(file: file, node: node, found: 'null');
  }

  return _notMapping(file: file, node: node, found: 'a single value');
}

/// The document of the mapping [node]; unreadable when it holds a key twice, as written, such as `200` and `"200"`.
DocumentResult _mappingDocument(String file, YamlMap node) {
  try {
    return ReadDocument(_Reader(file).document(node));
  } on _KeyUsedTwice catch (e) {
    final start = e.key.span.start;
    final location = Location(file: file, line: start.line + 1, column: start.column + 1);
    return UnreadableDocument(location, 'The key ${e.name} is used twice');
  }
}

UnreadableDocument _fileFault(String file, FileSystemException e) {
  final reason = e.osError?.message;
  final message = reason == null || reason.isEmpty ? e.message : '${e.message}: $reason';
  return UnreadableDocument(Location(file: file), message);
}

UnreadableDocument _yamlFault(String file, YamlException e) {
  final start = e.span?.start;
  final location = start == null
      ? Location(file: file)
      : Location(file: file, line: start.line + 1, column: start.column + 1);
  return UnreadableDocument(location, e.message);
}

UnreadableDocument _notMapping({required String file, required YamlNode node, required String found}) {
  final start = node.span.start;
  final location = Location(file: file, line: start.line + 1, column: start.column + 1);
  return UnreadableDocument(location, 'The document is not a mapping but $found');
}

/// Turns the nodes of one file into plain, unmodifiable Dart values, and keeps the position of every element by JSON
/// Pointer.
final class _Reader {
  /// The tag and the anchor before a YAML scalar, and a comment after either, up to the end of its line, which may end
  /// in `\r` alone; also at the end, as of an empty key such as `!!null : 1`.
  static final _properties = RegExp(r'^(?:(?:[!&]\S*|#[^\r\n]*)(?:\s+|$))+');

  /// A tag among the properties of a scalar, such as `!!str`.
  static final _tag = RegExp(r'(?:^|\s)!');

  /// A comment among the properties of a scalar: a `#` at the start or after a space, as one inside an anchor such
  /// as `&a#b` is part of its name.
  static final _comment = RegExp(r'(?:^|\s)#[^\r\n]*');

  /// A number in digits, so not `.inf` or `.nan`.
  static final _finite = RegExp(r'^[-+]?(\.\d+|\d+(\.\d*)?)([eE][-+]?\d+)?$');

  /// An integer in hexadecimal or octal, as YAML writes one: `0x1F` or `0o17`.
  static final _radix = RegExp(r'^0(?:x([0-9a-fA-F]+)|o([0-7]+))$');

  final String file;
  final Map<String, Position> positions = {};

  _Reader(this.file);

  LocatedDocument document(YamlMap node) {
    final root = _plain(node, '') as Map<String, Object?>;
    return LocatedDocument.bundled(file: file, root: JsonObject(root), positions: positions);
  }

  Object? _plain(YamlNode node, String pointer) {
    positions.putIfAbsent(pointer, () => _position(node));
    if (node is YamlMap) {
      return _mapping(node, pointer);
    }

    if (node is YamlList) {
      return List<Object?>.unmodifiable([for (final (i, child) in node.nodes.indexed) _plain(child, '$pointer/$i')]);
    }

    return _number(node as YamlScalar) ?? node.value;
  }

  Map<String, Object?> _mapping(YamlMap node, String pointer) {
    final result = <String, Object?>{};
    for (final MapEntry(:key, :value) in node.nodes.entries) {
      final name = _name(key as YamlNode);
      if (result.containsKey(name)) {
        throw _KeyUsedTwice(key, name);
      }

      final child = '$pointer/${pointerSegment(name)}';
      positions[child] = _position(key);
      result[name] = _plain(value, child);
    }

    return Map.unmodifiable(result);
  }

  /// The text of the key [node]: a string as it is, any other scalar as written, without its tag, anchor and quotes,
  /// so that `1e3` stays `1e3`, `0x1F` stays `0x1F` and `!!float "12.50"` is `12.50`.
  static String _name(YamlNode node) {
    final value = node.value;
    if (value is String) {
      return value;
    }

    if (node is! YamlScalar) {
      return value.toString();
    }

    return _unquoted(node) ?? value.toString();
  }

  Position _position(YamlNode node) => (file, node.span.start.line + 1, node.span.start.column + 1);

  /// A number of [node] as written, where `package:yaml` does not read it exactly; null for anything else.
  static Object? _number(YamlScalar node) {
    final value = node.value;
    if (value is double) {
      return _decimal(_unquoted(node));
    }

    if (value is int) {
      return _radixInteger(_unquoted(node));
    }

    // A hexadecimal or octal integer beyond 64 bits, which package:yaml leaves a string; not one tagged or quoted as a
    // string.
    if (value is String && _isUntaggedPlain(node)) {
      return _radixInteger(_unquoted(node));
    }

    return null;
  }

  /// Whether [node] is plain and has no tag; an anchor it may have.
  static bool _isUntaggedPlain(YamlScalar node) => node.style == ScalarStyle.PLAIN && !_isTagged(node);

  static bool _isTagged(YamlScalar node) {
    final properties = _properties.stringMatch(node.span.text) ?? '';
    return _tag.hasMatch(properties.replaceAll(_comment, ''));
  }

  /// The scalar [node] as written, without its tag, anchor, quotes, escapes and the space around it; null when that
  /// text cannot be read on its own.
  ///
  /// The span starts at a tag or an anchor (`!!float "12.50"`, K1.11), and holds the quotes and escapes. A block scalar
  /// (`!!float |`) ends in a line break.
  static String? _unquoted(YamlScalar node) {
    final written = node.span.text.replaceFirst(_properties, '');
    if (node.style == ScalarStyle.PLAIN) {
      return written.trim();
    }

    try {
      final unquoted = loadYaml(written);
      return unquoted is String ? unquoted.trim() : null;
    } on YamlException {
      return null;
    }
  }

  /// A number that `package:yaml` read as a double, as [text] writes it: an `int` or, when it does not fit one, a
  /// `BigInt` for an integer (`!!float 12`), a [DecimalNumber] for the others (K2.1). Null for `.inf` and `.nan`, which
  /// are no JSON.
  static Object? _decimal(String? text) {
    if (text == null) {
      return null;
    }

    if (!_finite.hasMatch(text)) {
      return null;
    }

    return int.tryParse(text) ?? BigInt.tryParse(text) ?? DecimalNumber(text);
  }

  /// The hexadecimal or octal integer [text], exactly: package:yaml wraps one beyond 63 bits round to a negative
  /// `int`, such as `0xFFFFFFFFFFFFFFFF` to -1. An `int` when it fits one, else a `BigInt`; null for anything else.
  static Object? _radixInteger(String? text) {
    if (text == null) {
      return null;
    }

    final match = _radix.firstMatch(text);
    if (match == null) {
      return null;
    }

    final hexadecimal = match.group(1);
    final value = hexadecimal != null ? BigInt.parse(hexadecimal, radix: 16) : BigInt.parse(match.group(2)!, radix: 8);
    return value.isValidInt ? value.toInt() : value;
  }
}

/// A key that a mapping holds twice, by its text; [readDocument] makes it an [UnreadableDocument].
final class _KeyUsedTwice implements Exception {
  final YamlNode key;
  final String name;

  const _KeyUsedTwice(this.key, this.name);
}
