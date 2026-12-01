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

import 'contract_fault.dart';
import 'decimal_number.dart';
import 'json_object.dart';
import 'json_pointer.dart';
import 'json_values.dart';
import 'reference.dart';

/// Reads [value], the declaration at [pointer]: what [read] reads of it, when it is an object and reads without a
/// fault; else [malformed], with every fault.
///
/// Each declaration of a section reads this way, so that faulty input always gives a malformed declaration: it is
/// never ignored, nor read as null. A read that records a fault gives null, and so does [read] when one of the values
/// it needs is null; this function is the one place that checks for faults.
T readDeclaration<T extends Object>({
  required String pointer,
  required Object? value,
  required T? Function(DeclarationReader declaration) read,
  required T Function(List<ContractFault> faults) malformed,
}) {
  if (value is! Map) {
    return malformed(List.unmodifiable([ContractFault(pointer, 'is no object')]));
  }

  final faults = <ContractFault>[];
  final result = read(DeclarationReader._of(pointer: pointer, value: value, faults: faults));
  return result != null && faults.isEmpty ? result : malformed(List.unmodifiable(faults));
}

/// Reads the keys of one object of a declaration. A read gives null when the key is not in its form, and records
/// that fault for the whole declaration: the reader of a nested object records in the same list.
///
/// It checks what the model gives typed: that a required key is there, that a key holds the JSON type the
/// specification gives it, that a value is one the specification names, and that a reference has the form
/// `<source>#<location>`. It does not check a name against its pattern, a count, or whether a name or a reference
/// refers to something that exists: the `rialto` command line validates those.
final class DeclarationReader {
  /// 2^63: a double from here up, or below its negative, does not fit an `int`.
  static const _intLimit = 9223372036854775808.0;

  /// The JSON Pointer of the object in the contract.
  final String pointer;
  final JsonObject json;

  /// The faults of the whole declaration.
  final List<ContractFault> _faults;

  DeclarationReader._({
    required this.pointer,
    required this.json,
    required List<ContractFault> faults,
  }) : _faults = faults;

  /// The reader of the object [value] at [pointer]. A key that is not a string is read as its text, and two keys
  /// with the same text, such as `1` and `'1'` in a map made in Dart, are a fault: one would hide the other.
  factory DeclarationReader._of({
    required String pointer,
    required Map<Object?, Object?> value,
    required List<ContractFault> faults,
  }) {
    final json = asMap(value);
    if (json.length != value.length) {
      faults.add(ContractFault(pointer, 'has a key twice by its text'));
    }

    return DeclarationReader._(pointer: pointer, json: JsonObject(json), faults: faults);
  }

  /// The JSON Pointer of [key] of this object.
  String at(String key) => '$pointer/${pointerSegment(key)}';

  bool has(String key) => json.containsKey(key);

  /// Whether a fault is recorded for the declaration, by this reader or by another reader of it. A read gives null
  /// only when it records a fault, so without one, every read that is not [optional] holds a value: a `_read` checks
  /// this once after its reads, and may then assert that each holds one.
  bool get hasFaults => _faults.isNotEmpty;

  /// Records the fault [message] at [pointer]. Null, so that a read can end in it.
  Null fault(String pointer, String message) {
    _faults.add(ContractFault(pointer, message));
    return null;
  }

  /// What [read] reads of [key] when this object has it, such as `optional('input', string)`; else null.
  T? optional<T>(String key, T? Function(String key) read) => has(key) ? read(key) : null;

  String? string(String key) {
    final value = json[key];
    if (value is String) {
      return value;
    }

    return _wrong(key, 'is no string');
  }

  bool? boolean(String key) {
    final value = json[key];
    if (value is bool) {
      return value;
    }

    return _wrong(key, 'is no boolean');
  }

  /// The whole number under [key], also when written as `50.0` or `5e1`; a fraction, or a number beyond an `int`,
  /// is not one.
  int? integer(String key) => switch (_whole(json[key])) {
    final whole? => whole,
    null => _wrong(key, 'is no whole number that fits an int'),
  };

  /// The value that the string under [key] names, by its text in the contract, as [byText] gives each.
  T? choice<T extends Object>(String key, Map<String, T> byText) {
    final text = string(key);
    if (text == null) {
      return null;
    }

    return byText[text] ?? fault(at(key), 'is none of ${byText.keys.join(', ')}: $text');
  }

  /// The reference `<source>#<location>` under [key], such as `api#/paths/~1things/get`.
  String? reference(String key) {
    final text = string(key);
    if (text == null) {
      return null;
    }

    if (parseReference(text) == null) {
      return fault(at(key), 'is no reference <source>#<location>: $text');
    }

    return text;
  }

  /// The list of strings under [key].
  List<String>? strings(String key) {
    final items = json[key];
    if (items is! List) {
      return _wrong(key, 'is no list');
    }

    return _complete([
      for (final (index, item) in items.indexed) item is String ? item : fault('${at(key)}/$index', 'is no string'),
    ]);
  }

  /// The object under [key].
  DeclarationReader? object(String key) {
    final value = json[key];
    if (value is! Map) {
      return _wrong(key, 'is no object');
    }

    return DeclarationReader._of(pointer: at(key), value: value, faults: _faults);
  }

  /// What [read] reads of the object under [key].
  T? nested<T>(String key, T? Function(DeclarationReader object) read) {
    final object = this.object(key);
    if (object == null) {
      return null;
    }

    return read(object);
  }

  /// Per key of the object under [key], what [read] reads of that key in it. Each entry is read, also one that
  /// another with the same text hides, so that its faults are recorded too.
  Map<String, T>? each<T extends Object>(String key, T? Function(DeclarationReader entries, String name) read) {
    final entries = object(key);
    if (entries == null) {
      return null;
    }

    final value = json[key] as Map;
    final values = <String, T?>{
      for (final MapEntry(key: name, value: entry) in value.entries)
        '$name': read(entries._entry('$name', entry), '$name'),
    };

    // A name that hides another of the same text leaves fewer values than entries: the whole is not read.
    if (values.length != value.length) {
      return null;
    }

    return _completeMap(values);
  }

  /// A reader of this object that holds only [entry] under [name], with the faults of the whole declaration.
  DeclarationReader _entry(String name, Object? entry) =>
      DeclarationReader._(pointer: pointer, json: JsonObject({name: entry}), faults: _faults);

  /// Per key of the object under [key], the string it holds.
  Map<String, String>? stringMap(String key) => each(key, (entries, name) => entries.string(name));

  /// Per key of the object under [key], what [read] reads of the object it holds.
  Map<String, T>? objects<T extends Object>(String key, T? Function(DeclarationReader entry) read) =>
      each(key, (entries, name) => entries.nested(name, read));

  /// The `int` [value] equals: null when it has a fraction, does not fit an `int`, or is no number.
  static int? _whole(Object? value) {
    if (value is int) {
      return value;
    }

    if (value is BigInt && value.isValidInt) {
      return value.toInt();
    }

    if (value is DecimalNumber) {
      return value.toInt();
    }

    if (value is double && _isWholeInt(value)) {
      return value.toInt();
    }

    return null;
  }

  /// Whether [number] is whole, and within the range of an `int`.
  static bool _isWholeInt(double number) => number == number.truncateToDouble() && _isIntRange(number);

  static bool _isIntRange(double number) => number >= -_intLimit && number < _intLimit;

  /// The fault of [key]: that this object does not have it, or that it is not in its form.
  Null _wrong(String key, String message) => has(key) ? fault(at(key), message) : fault(pointer, 'has no $key');

  /// [items], when each is read; else null.
  static List<T>? _complete<T extends Object>(List<T?> items) =>
      items.contains(null) ? null : List.unmodifiable(items.nonNulls);

  /// [entries], when each value is read; else null.
  static Map<String, T>? _completeMap<T extends Object>(Map<String, T?> entries) => entries.values.contains(null)
      ? null
      : Map.unmodifiable({for (final MapEntry(:key, :value) in entries.entries) key: ?value});
}
