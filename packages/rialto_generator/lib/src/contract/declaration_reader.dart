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
import 'contract_terms.dart';
import '../json/decimal_number.dart';
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';

/// Reads [value], the declaration at [pointer], with [read], or gives [malformed] with every fault when [value] is not
/// an object or reading it records a fault.
///
/// Every declaration of a section is read this way, so that faulty input always gives a malformed declaration and is
/// never ignored or read as null. A single read gives null when it records a fault, and [read] gives null when a
/// value it needs is null; this function is the one place that turns recorded faults into a malformed declaration.
T readDeclaration<T extends Object>({
  required JsonPointer pointer,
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

/// The fault of the object [value] at [pointer] when it holds two keys with the same text, such as `1` and `'1'` in a
/// map made in Dart, because one would hide the other; null when it does not. [json] is [value] as `asMap` reads it.
ContractFault? keyTwiceFault({
  required JsonPointer pointer,
  required Map<Object?, Object?> value,
  required Map<String, Object?> json,
}) => json.length == value.length ? null : ContractFault(pointer, 'has a key twice by its text');

/// Reads the keys of one object in a declaration, and records a fault for each key that is not in its form.
///
/// A read gives null when its key is not in its form, and records the fault for the whole declaration: the reader of
/// a nested object records in the same list, so one fault anywhere makes the whole declaration malformed.
///
/// It checks the form that the JSON Schema of the contract format gives each key it reads: that a required key is
/// there, that a key holds the JSON type the schema gives it, that a value is one the schema names, that a text has
/// its form ([ContractTextForm]), such as a type name or a property path, that a number is in its range, that a list holds
/// no element twice and has as many as it needs, and that a key is only there with the keys it goes with.
///
/// It leaves to the `rialto` command line what needs more than the object itself, and two checks of the schema
/// besides: that a name or a reference refers to something that exists and is of the right kind, that a rule between
/// declarations holds, such as that a projection path ends at a property, that a `pattern` is an ECMA-262 regular
/// expression, and that an object has no key the schema does not give it.
final class DeclarationReader {
  /// 2^63: a double from here up, or below its negative, does not fit an `int`.
  static const _intLimit = 9223372036854775808.0;

  /// The largest whole number the contract format allows for a length, count or size: the largest `int32`.
  static const _int32Max = 2147483647;

  /// The JSON Pointer of the object in the contract.
  final JsonPointer pointer;

  /// The object as written.
  final JsonObject json;

  /// The faults of the whole declaration.
  final List<ContractFault> _faults;

  DeclarationReader._({
    required this.pointer,
    required this.json,
    required List<ContractFault> faults,
  }) : _faults = faults;

  /// The reader of the object [value] at [pointer].
  ///
  /// A key that is not a string is read as its text, and two keys with the same text, such as `1` and `'1'` in a map
  /// made in Dart, are a fault, because one would hide the other.
  factory DeclarationReader._of({
    required JsonPointer pointer,
    required Map<Object?, Object?> value,
    required List<ContractFault> faults,
  }) {
    final json = asMap(value);
    if (keyTwiceFault(pointer: pointer, value: value, json: json) case final fault?) {
      faults.add(fault);
    }

    return DeclarationReader._(pointer: pointer, json: JsonObject(json), faults: faults);
  }

  /// The JSON Pointer of [key] in this object.
  JsonPointer at(ContractKey key) => pointer.child(key);

  /// Whether this object has [key].
  bool has(ContractKey key) => json.containsKey(key);

  /// Whether a fault has been recorded for the declaration, by this reader or by another reader of it.
  ///
  /// A read gives null only when it records a fault. So when there is none, every read that is not [optional] holds a
  /// value: a `_read` checks this once after its reads, and may then assert that each one holds a value.
  bool get hasFaults => _faults.isNotEmpty;

  /// Records the fault [message] at [pointer], and gives null, so that a read can end with it.
  Null fault(JsonPointer pointer, String message) {
    _faults.add(ContractFault(pointer, message));
    return null;
  }

  /// What [read] reads of [key] when this object has it, such as `optional('input', string)`, or null when it does
  /// not.
  T? optional<T>(ContractKey key, T? Function(ContractKey key) read) => has(key) ? read(key) : null;

  /// Records the fault [message] when this object does not have [key], which another key it has needs.
  void require(ContractKey key, String message) {
    if (!has(key)) {
      fault(pointer, message);
    }
  }

  /// Records the fault [message] at [key] when this object has it, though the other keys it has do not allow it.
  void disallow(ContractKey key, String message) {
    if (has(key)) {
      fault(at(key), message);
    }
  }

  /// Records a fault when the list or object under [key] holds fewer than [count] elements or entries.
  ///
  /// A value that is neither a list nor an object is left to the read of [key], which reports it.
  void atLeast(ContractKey key, int count) {
    if (_lengthOf(json[key]) case final length? when length < count) {
      fault(at(key), 'has fewer than $count');
    }
  }

  /// The string under [key]; with [form], only a string in that form.
  String? string(ContractKey key, [ContractTextForm? form]) {
    if (!has(key)) {
      return fault(pointer, 'has no $key');
    }

    return _text(at(key), json[key], form);
  }

  /// The boolean under [key].
  bool? boolean(ContractKey key) {
    final value = json[key];
    if (value is bool) {
      return value;
    }

    return _wrong(key, 'is no boolean');
  }

  /// The whole number under [key], from [minimum] up to the largest `int32`.
  ///
  /// A number written as `50.0` or `5e1` counts as the whole number 50; a number with a fraction is a fault.
  int? integer(ContractKey key, [int minimum = 0]) {
    final whole = _whole(json[key]);
    if (whole == null) {
      return _wrong(key, _rangeFault(minimum));
    }

    if (whole < minimum || whole > _int32Max) {
      return fault(at(key), _rangeFault(minimum));
    }

    return whole;
  }

  /// The number under [key], exactly: an integer, also one beyond an `int`, or a number with a fraction or an
  /// exponent. A `double` from a map made in Dart is read as its shortest text; NaN and the infinities are a fault.
  DecimalNumber? number(ContractKey key) => switch (asNumber(json[key])) {
    final number? => number,
    null => _wrong(key, 'is no number'),
  };

  /// The number under [key], which must be greater than zero.
  DecimalNumber? positiveNumber(ContractKey key) {
    final number = this.number(key);
    if (number == null) {
      return null;
    }

    if (_isPositive(number)) {
      return number;
    }

    return fault(at(key), 'is not above zero: $number');
  }

  /// True when [key] holds `true`, the only value the key may hold, such as `uniqueItems: true`.
  bool? flag(ContractKey key) {
    final held = boolean(key);
    if (held == null) {
      return null;
    }

    if (!held) {
      return fault(at(key), 'is not true: $held');
    }

    return true;
  }

  /// True when [key] holds [value], the only text the key may hold, such as `handler: authored`.
  bool? constant(ContractKey key, ContractValue value) {
    final held = string(key);
    if (held == null) {
      return null;
    }

    if (held != value) {
      return fault(at(key), 'is not $value: $held');
    }

    return true;
  }

  /// The value that the string under [key] names, looked up in [byText].
  T? choice<T extends Object>(ContractKey key, Map<String, T> byText) {
    final text = string(key);
    if (text == null) {
      return null;
    }

    return _named(at(key), text, byText);
  }

  /// The list of strings under [key], with no string twice; with [form], each in that form.
  List<String>? strings(ContractKey key, [ContractTextForm? form]) {
    final texts = _items(key, (pointer, item) => _text(pointer, item, form));
    _unique(key);
    return texts;
  }

  /// The values that the list of strings under [key] names, looked up in [byText], with no string twice.
  List<T>? choices<T extends Object>(ContractKey key, Map<String, T> byText) {
    final values = _items(
      key,
      (pointer, item) => switch (_text(pointer, item, null)) {
        final text? => _named(pointer, text, byText),
        null => null,
      },
    );

    _unique(key);
    return values;
  }

  /// Records a fault at each place in the value under [key] that is not a JSON value: null, a boolean, a finite
  /// number, a string, or an array or object of those.
  void checkJsonValue(ContractKey key) => _checkJson(at(key), json[key]);

  /// The object under [key].
  DeclarationReader? object(ContractKey key) {
    final value = json[key];
    if (value is! Map) {
      return _wrong(key, 'is no object');
    }

    return DeclarationReader._of(pointer: at(key), value: value, faults: _faults);
  }

  /// What [read] reads of the object under [key].
  T? nested<T>(ContractKey key, T? Function(DeclarationReader object) read) {
    final object = this.object(key);
    if (object == null) {
      return null;
    }

    return read(object);
  }

  /// What [read] reads of each entry of the object under [key], by the name of the entry; with [names], each name
  /// must have that form.
  ///
  /// Every entry is read, also one that another entry with the same text hides, so that its faults are recorded too.
  Map<String, T>? each<T extends Object>({
    required ContractKey key,
    required T? Function(DeclarationReader entries, ContractKey name) read,
    ContractTextForm? names,
  }) {
    final entries = object(key);
    if (entries == null) {
      return null;
    }

    final value = json[key] as Map;
    final values = <String, T?>{
      for (final MapEntry(key: name, value: entry) in value.entries)
        '$name': entries._inForm(
          name: ContractKey('$name'),
          form: names,
          value: entries._entry(name: ContractKey('$name'), entry: entry, read: read),
        ),
    };

    // A name that hides another with the same text leaves fewer values than entries, so the whole is not read.
    if (values.length != value.length) {
      return null;
    }

    return _completeMap(values);
  }

  /// The string of each entry of the object under [key], by the name of the entry; with [names] each name, and with
  /// [values] each string, must have that form.
  Map<String, String>? stringMap({
    required ContractKey key,
    ContractTextForm? names,
    ContractTextForm? values,
  }) => each(key: key, read: (entries, name) => entries.string(name, values), names: names);

  /// What [read] reads of the object of each entry under [key], by the name of the entry; with [names], each name
  /// must have that form.
  Map<String, T>? objects<T extends Object>({
    required ContractKey key,
    required T? Function(DeclarationReader entry) read,
    ContractTextForm? names,
  }) => each(key: key, read: (entries, name) => entries.nested(name, read), names: names);

  /// What [read] reads of [entry] under [name], in a reader of this object that holds only that entry.
  T? _entry<T extends Object>({
    required ContractKey name,
    required Object? entry,
    required T? Function(DeclarationReader entries, ContractKey name) read,
  }) => read(DeclarationReader._(pointer: pointer, json: JsonObject({name: entry}), faults: _faults), name);

  /// [value], the entry under [name], when [name] has [form]; else it records the fault, and gives null.
  T? _inForm<T extends Object>({
    required ContractKey name,
    required ContractTextForm? form,
    required T? value,
  }) {
    if (form == null || form.matches(name)) {
      return value;
    }

    return fault(at(name), form.faultOf(name));
  }

  /// The string [item] at [pointer]; with [form], only a string in that form.
  String? _text(JsonPointer pointer, Object? item, ContractTextForm? form) {
    if (item is! String) {
      return fault(pointer, 'is no string');
    }

    if (form == null || form.matches(item)) {
      return item;
    }

    return fault(pointer, form.faultOf(item));
  }

  /// The value [byText] gives [text] at [pointer].
  T? _named<T extends Object>(JsonPointer pointer, String text, Map<String, T> byText) =>
      byText[text] ?? fault(pointer, 'is none of ${byText.keys.join(', ')}: $text');

  /// Each element of the list under [key], as [read] reads it at its pointer, or null unless every element reads.
  List<T>? _items<T extends Object>(ContractKey key, T? Function(JsonPointer pointer, Object? item) read) {
    final items = json[key];
    if (items is! List) {
      return _wrong(key, 'is no list');
    }

    return _complete([for (final (index, item) in items.indexed) read(at(key).element(index), item)]);
  }

  /// Records a fault at each element of the list under [key] that an element before it equals.
  void _unique(ContractKey key) {
    final items = json[key];
    if (items is! List) {
      return;
    }

    for (final (index, item) in items.indexed) {
      if (items.take(index).any((earlier) => jsonEquals(earlier, item))) {
        fault(at(key).element(index), 'is in the list twice: $item');
      }
    }
  }

  /// Records a fault at each place in [value], at [pointer], that is not a JSON value.
  void _checkJson(JsonPointer pointer, Object? value) {
    if (value is Map) {
      if (keyTwiceFault(pointer: pointer, value: value, json: asMap(value)) case final fault?) {
        _faults.add(fault);
      }
    }

    final children = _childrenOf(pointer, value);
    if (children == null) {
      _checkJsonScalar(pointer, value);
      return;
    }

    _checkJsonChildren(children);
  }

  /// Records a fault at each place in each of [children], at its pointer, that is not a JSON value.
  void _checkJsonChildren(Iterable<(JsonPointer, Object?)> children) {
    for (final (child, item) in children) {
      _checkJson(child, item);
    }
  }

  /// Records a fault at [pointer] when [value], which is neither a list nor an object, is not a JSON value.
  void _checkJsonScalar(JsonPointer pointer, Object? value) {
    if (!_isJsonScalar(value)) {
      fault(pointer, 'is no JSON value: $value');
    }
  }

  /// The elements or entries of [value], at [pointer], each with its pointer; null when it is neither a list nor an
  /// object.
  static Iterable<(JsonPointer, Object?)>? _childrenOf(JsonPointer pointer, Object? value) {
    if (value is List) {
      return value.indexed.map((element) => (pointer.element(element.$1), element.$2));
    }

    if (value is Map) {
      return value.entries.map((entry) => (pointer.child('${entry.key}'), entry.value));
    }

    return null;
  }

  /// Whether [value] is null, a boolean, a string or a finite number.
  static bool _isJsonScalar(Object? value) {
    if (value == null) {
      return true;
    }

    if (value is bool || value is String) {
      return true;
    }

    return asNumber(value) != null;
  }

  /// The number of elements or entries of [value], or null when it is neither a list nor an object.
  static int? _lengthOf(Object? value) {
    if (value is List) {
      return value.length;
    }

    if (value is Map) {
      return value.length;
    }

    return null;
  }

  /// The message of the fault for a whole number out of its range.
  static String _rangeFault(int minimum) => 'is no whole number from $minimum to $_int32Max';

  /// The `int` that [value] equals, or null when it has a fraction, does not fit an `int`, or is not a number.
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

  /// Whether [number] is greater than zero: neither negative nor zero.
  static bool _isPositive(DecimalNumber number) => !number.text.startsWith('-') && number.toInt() != 0;

  /// Whether [number] is whole, and within the range of an `int`.
  static bool _isWholeInt(double number) => number == number.truncateToDouble() && _isIntRange(number);

  static bool _isIntRange(double number) => number >= -_intLimit && number < _intLimit;

  /// Records the fault of [key]: that this object does not have it, or else [message], that it is not in its form.
  Null _wrong(ContractKey key, String message) => has(key) ? fault(at(key), message) : fault(pointer, 'has no $key');

  /// [items] when every item was read, else null.
  static List<T>? _complete<T extends Object>(List<T?> items) =>
      items.contains(null) ? null : List.unmodifiable(items.nonNulls);

  /// [entries] when every value was read, else null.
  static Map<String, T>? _completeMap<T extends Object>(Map<String, T?> entries) => entries.values.contains(null)
      ? null
      : Map.unmodifiable({for (final MapEntry(:key, :value) in entries.entries) key: ?value});
}
