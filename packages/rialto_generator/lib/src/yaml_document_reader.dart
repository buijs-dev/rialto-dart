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

/// Reads the YAML or JSON document [file] into a [ReadDocument], or gives an [UnreadableDocument] that says where and
/// why it could not be read; it never throws.
///
/// When [text] is given, that text is read and the file is not touched, so it need not exist; [file] then only names
/// the document in every [Location]. JSON is read as YAML, of which it is a subset.
///
/// The text must hold one document, and that document must be a mapping, as every contract, fragment and OpenAPI,
/// AsyncAPI or JSON Schema source is; an empty text reads as an empty mapping. A file that cannot be read, a text that
/// is not YAML, a second document, a key used twice, and a list or a single value at the top all give an
/// [UnreadableDocument], with the line and column of the fault when it is in the text.
///
/// Some limits come from `package:yaml`:
/// - an alias (`*name`) is located where its anchor (`&name`) is, because `package:yaml` keeps no position of its own
///   for it;
/// - some tagged numbers, such as `!!float 1` and `!!int 9223372036854775808`, give an [UnreadableDocument] although
///   they are valid YAML; written without the tag, they read exactly;
/// - two keys that `package:yaml` reads as the same number, such as `0xFFFFFFFFFFFFFFFF` and `-1`, give an
///   [UnreadableDocument] as a key used twice.
///
/// This is the adapter of the library: the one place that touches the file system and `package:yaml`.
DocumentResult readDocument(String file, {String? text}) {
  final source = _Source(file);
  final YamlNode node;
  try {
    node = loadYamlNode(text ?? File(file).readAsStringSync());
  } on FileSystemException catch (e) {
    return _fileFault(source, e);
  } on YamlException catch (e) {
    return _yamlFault(source, e);
  } on Error catch (e) {
    // package:yaml fails on some tagged numbers, such as `!!float 1` and `!!int ""`, with an error of its own.
    return UnreadableDocument(source.whole, 'The text cannot be read as YAML: $e');
  }

  return _documentOf(source, node);
}

/// The document of [node], the one document of [source]: a mapping, or an empty text, which reads as an empty
/// mapping; anything else is unreadable.
DocumentResult _documentOf(_Source source, YamlNode node) {
  if (node is YamlMap) {
    return _mappingDocument(source, node);
  }

  if (node is YamlList) {
    return _notMapping(source: source, node: node, found: 'a list');
  }

  // An empty text: package:yaml gives a scalar without a style, whose value is null too, so before `null` below.
  if (node is YamlScalar && node.style == ScalarStyle.ANY) {
    return ReadDocument(LocatedDocument.bundled(file: source.file, root: const JsonObject({}), positions: const {}));
  }

  if (node.value == null) {
    return _notMapping(source: source, node: node, found: 'null');
  }

  return _notMapping(source: source, node: node, found: 'a single value');
}

/// The document of the mapping [node], or an unreadable one when a mapping holds the same key twice by its text, such
/// as `200` and `"200"`.
DocumentResult _mappingDocument(_Source source, YamlMap node) {
  try {
    return ReadDocument(_Reader(source).document(node));
  } on _KeyUsedTwice catch (e) {
    return UnreadableDocument(source.at(e.key), 'The key ${e.name} is used twice');
  }
}

UnreadableDocument _fileFault(_Source source, FileSystemException e) {
  final reason = e.osError?.message;
  final message = reason == null || reason.isEmpty ? e.message : '${e.message}: $reason';
  return UnreadableDocument(source.whole, message);
}

UnreadableDocument _yamlFault(_Source source, YamlException e) {
  final start = e.span?.start;
  // package:yaml gives every YamlException a span; the type allows none.
  // coverage:ignore-start
  if (start == null) {
    return UnreadableDocument(source.whole, e.message);
  }
  // coverage:ignore-end

  return UnreadableDocument(
    Location(file: source.file, line: start.line + 1, column: start.column + 1),
    e.message,
  );
}

UnreadableDocument _notMapping({required _Source source, required YamlNode node, required String found}) =>
    UnreadableDocument(source.at(node), 'The document is not a mapping but $found');

/// The file a document is read from, which names it in every [Location].
extension type const _Source(String file) {
  /// The location of the whole document.
  Location get whole => Location(file: file);

  /// The location of [node] in the document.
  Location at(YamlNode node) => Location(file: file, line: _lineOf(node), column: _columnOf(node));

  /// The position of [node] in the document.
  Position positionOf(YamlNode node) => (file, _lineOf(node), _columnOf(node));

  /// The line of [node], counted from one, where `package:yaml` counts from zero.
  static int _lineOf(YamlNode node) => node.span.start.line + 1;

  /// The column of [node], counted from one.
  static int _columnOf(YamlNode node) => node.span.start.column + 1;
}

/// Turns the nodes of one file into plain, unmodifiable Dart values, and records the position of every element by its
/// JSON Pointer.
final class _Reader {
  /// The tag and the anchor before a YAML scalar, and a comment after either, up to the end of its line, which may end
  /// in `\r` alone; also at the end, as of an empty key such as `!!null : 1`.
  static final _properties = RegExp(r'^(?:(?:[!&]\S*|#[^\r\n]*)(?:\s+|$))+');

  /// A tag among the properties of a scalar, such as `!!str`.
  static final _tag = RegExp(r'(?:^|\s)!');

  /// A comment among the properties of a scalar: a `#` at the start or after a space, as one inside an anchor such
  /// as `&a#b` is part of its name.
  static final _comment = RegExp(r'(?:^|\s)#[^\r\n]*');

  /// A number written in digits, so not `.inf` or `.nan`.
  static final _finite = RegExp(r'^[-+]?(\.\d+|\d+(\.\d*)?)([eE][-+]?\d+)?$');

  /// An integer in hexadecimal or octal, as YAML writes one: `0x1F` or `0o17`.
  static final _radix = RegExp(r'^0(?:x([0-9a-fA-F]+)|o([0-7]+))$');

  final _Source source;
  final Map<String, Position> positions = {};

  _Reader(this.source);

  LocatedDocument document(YamlMap node) {
    final root = _plain(node, JsonPointer.root) as Map<String, Object?>;
    return LocatedDocument.bundled(file: source.file, root: JsonObject(root), positions: positions);
  }

  Object? _plain(YamlNode node, JsonPointer pointer) {
    positions.putIfAbsent(pointer, () => source.positionOf(node));
    if (node is YamlMap) {
      return _mapping(node, pointer);
    }

    if (node is YamlList) {
      return List<Object?>.unmodifiable([
        for (final (i, child) in node.nodes.indexed) _plain(child, pointer.element(i)),
      ]);
    }

    return _number(node as YamlScalar) ?? node.value;
  }

  Map<String, Object?> _mapping(YamlMap node, JsonPointer pointer) {
    final result = <String, Object?>{};
    for (final MapEntry(:key, :value) in node.nodes.entries) {
      final name = _name(key as YamlNode);
      if (result.containsKey(name)) {
        throw _KeyUsedTwice(key, name);
      }

      final child = pointer.child(name);
      positions[child] = source.positionOf(key);
      result[name] = _plain(value, child);
    }

    return Map.unmodifiable(result);
  }

  /// The text of the key [node]: a string as it is, and any other scalar as written, without its tag, anchor and
  /// quotes, so that `1e3` stays `1e3`, `0x1F` stays `0x1F` and `!!float "12.50"` becomes `12.50`.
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

  /// The exact number of [node] where `package:yaml` does not read it exactly, or null for anything else.
  static Object? _number(YamlScalar node) {
    final value = node.value;
    if (value is double) {
      return _decimal(node);
    }

    if (value is int) {
      return _radixInteger(node);
    }

    // A hexadecimal or octal integer beyond 64 bits, which package:yaml leaves a string; not one tagged or quoted as a
    // string.
    if (value is String && _isUntaggedPlain(node)) {
      return _radixInteger(node);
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
      // A quoted or block scalar that was read in its document reads on its own too.
      // coverage:ignore-start
    } on YamlException {
      return null;
    }
    // coverage:ignore-end
  }

  /// The exact value of [node], a number that `package:yaml` read as a double, from its text: an `int`, or a `BigInt`
  /// when it does not fit one, for an integer such as `!!float 12`, and a [DecimalNumber] for any other (K2.1). Null
  /// for `.inf` and `.nan`, which are not JSON.
  static Object? _decimal(YamlScalar node) {
    final text = _unquoted(node);
    // Null only when _unquoted cannot read a scalar on its own, which does not occur.
    // coverage:ignore-start
    if (text == null) {
      return null;
    }
    // coverage:ignore-end

    if (!_finite.hasMatch(text)) {
      return null;
    }

    return int.tryParse(text) ?? BigInt.tryParse(text) ?? DecimalNumber(text);
  }

  /// The exact value of [node] when it is written as a hexadecimal or octal integer: an `int` when it fits one, else a
  /// `BigInt`, and null for any other text. This is needed because `package:yaml` wraps such an integer beyond 63 bits
  /// round to a negative `int`, such as `0xFFFFFFFFFFFFFFFF` to -1.
  static Object? _radixInteger(YamlScalar node) {
    final text = _unquoted(node);
    // Null only when _unquoted cannot read a scalar on its own, which does not occur.
    // coverage:ignore-start
    if (text == null) {
      return null;
    }
    // coverage:ignore-end

    final match = _radix.firstMatch(text);
    if (match == null) {
      return null;
    }

    final hexadecimal = match.group(1);
    final value = hexadecimal != null ? BigInt.parse(hexadecimal, radix: 16) : BigInt.parse(match.group(2)!, radix: 8);
    return value.isValidInt ? value.toInt() : value;
  }
}

/// A key that a mapping holds twice by its text; [readDocument] turns it into an [UnreadableDocument].
final class _KeyUsedTwice implements Exception {
  final YamlNode key;
  final String name;

  const _KeyUsedTwice(this.key, this.name);
}
