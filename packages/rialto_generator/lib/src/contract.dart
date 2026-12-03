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
import 'events.dart';
import 'json_object.dart';
import 'json_values.dart';
import 'operations.dart';
import 'shapes.dart';
import 'types.dart';

/// A validated Rialto contract, as plain JSON values with typed access to its sections.
///
/// No access throws: a value that is absent, or not in the form the specification gives it, reads as null or empty;
/// a type, shape, operation or event not in its form reads as [Malformed], such as a [MalformedType], with every
/// fault.
///
/// It reads [json] as it is on the first access of each section and of [faults], and keeps what it read: the JSON a
/// contract is made from is not changed afterwards, as that of a document `readDocument` read cannot be.
final class Contract {
  final JsonObject json;

  /// The types by name, each read once, on the first access: in the form its kind gives it, or a [MalformedType]
  /// with every fault.
  late final Map<String, TypeDeclaration> types = _read(Key.types, TypeDeclaration.read);

  /// The shapes by name, each read once, on the first access: a [Shape], or a [MalformedShape] with every fault.
  late final Map<String, ShapeDeclaration> shapes = _read(Key.shapes, ShapeDeclaration.read);

  /// The operations by name, each read once, on the first access: an [Operation], or a [MalformedOperation] with
  /// every fault.
  late final Map<String, OperationDeclaration> operations = _read(Key.operations, OperationDeclaration.read);

  /// The events by name, each read once, on the first access: an [Event], or a [MalformedEvent] with every fault.
  late final Map<String, EventDeclaration> events = _read(Key.events, EventDeclaration.read);

  /// Every fault of the types, shapes, operations and events, read once, on the first access: empty when none is
  /// malformed. A section that is there but is no object is a fault, and so is one that holds a name twice by its
  /// text, such as `1` and `'1'` in a map made in Dart: one declaration hides the other, whose faults are given too.
  late final List<ContractFault> faults = List.unmodifiable([
    ..._sectionFaults(name: Key.types, declarations: types, read: TypeDeclaration.read),
    ..._sectionFaults(name: Key.shapes, declarations: shapes, read: ShapeDeclaration.read),
    ..._sectionFaults(name: Key.operations, declarations: operations, read: OperationDeclaration.read),
    ..._sectionFaults(name: Key.events, declarations: events, read: EventDeclaration.read),
  ]);

  Contract(this.json);

  /// The version of the contract format, such as `1.0.0`; null when the contract has none.
  String? get rialto => json.string(Key.rialto);

  /// `info.version`, the version of the contract itself; null when the contract has none.
  String? get version => info.string(Key.version);

  JsonObject get info => json.object(Key.info);
  JsonObject get sources => json.object(Key.sources);
  JsonObject get streams => json.object(Key.streams);
  JsonObject get subscriptions => json.object(Key.subscriptions);
  JsonObject get storage => json.object(Key.storage);
  JsonObject get views => json.object(Key.views);
  JsonObject get navigation => json.object(Key.navigation);
  JsonObject get errors => json.object(Key.errors);
  JsonObject get auth => json.object(Key.auth);
  List<Object?> get mappings => json.list(Key.mappings);

  /// The faults of the section [name]: those of its [declarations], as read once. Only when a name hides another of
  /// the same text are its entries read again, each as [read] reads it, as the hidden one is not among them.
  List<ContractFault> _sectionFaults({
    required String name,
    required Map<String, Object> declarations,
    required Object Function(String name, Object? value) read,
  }) {
    final section = json[name];
    if (section is! Map) {
      return _notObjectFaults(name);
    }

    if (asMap(section).length == section.length) {
      return _faultsOf(declarations.values);
    }

    return [
      ContractFault('/$name', 'has a key twice by its text'),
      ..._faultsOf([for (final MapEntry(:key, :value) in section.entries) read('$key', value)]),
    ];
  }

  /// The fault of the section [name] that is no object: none when the contract does not have it.
  List<ContractFault> _notObjectFaults(String name) {
    if (!json.containsKey(name)) {
      return const [];
    }

    return [ContractFault('/$name', 'is no object')];
  }

  /// The faults of each malformed one of [declarations].
  static List<ContractFault> _faultsOf(Iterable<Object> declarations) => [
    for (final declaration in declarations)
      if (declaration case Malformed(:final faults)) ...faults,
  ];

  /// Each declaration of the section [name], as [read] reads it.
  Map<String, T> _read<T>(String name, T Function(String name, Object? value) read) => Map.unmodifiable({
    for (final MapEntry(:key, :value) in asMap(json[name]).entries) key: read(key, value),
  });
}
