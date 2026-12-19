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
import 'declaration_reader.dart';
import '../event/event.dart';
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';
import '../mapping/mapping.dart';
import '../operation/operation.dart';
import '../domain/shape.dart';
import '../domain/type_declaration.dart';

/// A Rialto contract that the `rialto` command line has validated and bundled, with typed access to its sections.
///
/// Start with [faults]: when it is empty, every declaration in [types], [shapes], [operations], [events] and
/// [mappings] is in its typed form, and a generator can switch over them without meeting a malformed one. The other
/// sections, such as [sources] or [storage], are still plain JSON objects.
///
/// Missing sections read as empty collections. If a typed section has the wrong structure, it also reads as
/// empty and [faults] reports the problem. A malformed entry in a typed section implements [DeclarationMalformed]
/// and carries the faults found while reading it. Untyped sections do not contribute to [faults].
///
/// Each typed section is read once, on its first access, and then kept. So do not change [json] after creating the
/// contract; the JSON of a document that `readDocument` read is unmodifiable anyway.
final class Contract {
  /// The whole contract as plain JSON values.
  final JsonObject json;

  /// The types, by name: each in the class of its kind, or a [TypeDeclarationMalformed] with every fault.
  late final Map<String, TypeDeclaration> types = _read(ContractKey.types, TypeDeclaration.read);

  /// The shapes, by name: each a [Shape], or a [ShapeDeclarationMalformed] with every fault.
  late final Map<String, ShapeDeclaration> shapes = _read(ContractKey.shapes, ShapeDeclaration.read);

  /// The operations, by name: each an [Operation], or an [OperationDeclarationMalformed] with every fault.
  late final Map<String, OperationDeclaration> operations = _read(ContractKey.operations, OperationDeclaration.read);

  /// The events, by name: each an [Event], or an [EventDeclarationMalformed] with every fault.
  late final Map<String, EventDeclaration> events = _read(ContractKey.events, EventDeclaration.read);

  /// The entries of `mappings`, in order: each a [Mapping], or a [MappingDeclarationMalformed] with every fault.
  ///
  /// It is empty when the contract has no mappings, and also when `mappings` is not a list, which [faults] then
  /// reports.
  late final List<MappingDeclaration> mappings = List.unmodifiable([
    for (final (index, value) in asList(json[ContractKey.mappings]).indexed) MappingDeclaration.read(index, value),
  ]);

  /// Every fault in the types, shapes, operations, events and mappings; empty when the contract has none.
  ///
  /// Besides the faults of each malformed declaration, it reports a section that is present but has the wrong form:
  /// not an object, or for `mappings` not a list. It also reports a section that holds the same name twice, which can
  /// only happen in a map made in Dart, such as one with the keys `1` and `'1'`. The section maps can hold only one
  /// of the two, so the faults of the hidden declaration are given here too.
  ///
  /// It does not cover what this model does not type yet, such as the sections held as plain JSON or the `list` of an
  /// operation; a tiebreaker, which a generator reads with `TiebreakerDeclaration.read`, reports its own faults.
  late final List<ContractFault> faults = List.unmodifiable([
    ..._sectionFaults(name: ContractKey.types, declarations: types, read: TypeDeclaration.read),
    ..._sectionFaults(name: ContractKey.shapes, declarations: shapes, read: ShapeDeclaration.read),
    ..._sectionFaults(name: ContractKey.operations, declarations: operations, read: OperationDeclaration.read),
    ..._sectionFaults(name: ContractKey.events, declarations: events, read: EventDeclaration.read),
    ..._mappingFaults(),
  ]);

  /// Wraps the root object of a bundled contract.
  Contract(this.json);

  /// The version of the contract format (`rialto`), such as `1.0.0`, or null when the contract has none.
  String? get rialto => json.string(ContractKey.rialto);

  /// The version of the contract itself (`info.version`), or null when the contract has none.
  String? get version => info.string(ContractKey.version);

  /// The `info` section, or an empty object if absent or not an object.
  JsonObject get info => json.object(ContractKey.info);

  /// The `sources` section, or an empty object if absent or not an object.
  JsonObject get sources => json.object(ContractKey.sources);

  /// The `streams` section, or an empty object if absent or not an object.
  JsonObject get streams => json.object(ContractKey.streams);

  /// The `subscriptions` section, or an empty object if absent or not an object.
  JsonObject get subscriptions => json.object(ContractKey.subscriptions);

  /// The `storage` section, or an empty object if absent or not an object.
  JsonObject get storage => json.object(ContractKey.storage);

  /// The `views` section, or an empty object if absent or not an object.
  JsonObject get views => json.object(ContractKey.views);

  /// The `navigation` section, or an empty object if absent or not an object.
  JsonObject get navigation => json.object(ContractKey.navigation);

  /// The `errors` section, or an empty object if absent or not an object.
  JsonObject get errors => json.object(ContractKey.errors);

  /// The `auth` section, or an empty object if absent or not an object.
  JsonObject get auth => json.object(ContractKey.auth);

  /// The faults of the section [name]: those of its [declarations], which are already read. Only when one name
  /// hides another with the same text are the entries read again with [read], because [declarations] lacks the
  /// hidden one.
  List<ContractFault> _sectionFaults({
    required String name,
    required Map<String, Object> declarations,
    required Object Function(String name, Object? value) read,
  }) {
    final section = json[name];
    if (section is! Map) {
      return _notObjectFaults(name);
    }

    final keyTwice = keyTwiceFault(pointer: JsonPointer.root.child(name), value: section, json: asMap(section));
    if (keyTwice == null) {
      return _faultsOf(declarations.values);
    }

    return [
      keyTwice,
      ..._faultsOf([for (final MapEntry(:key, :value) in section.entries) read('$key', value)]),
    ];
  }

  /// The fault of the section [name] when it is not an object; none when the contract does not have the section.
  List<ContractFault> _notObjectFaults(String name) {
    if (!json.containsKey(name)) {
      return const [];
    }

    return [ContractFault('/$name', 'is no object')];
  }

  /// The faults of the mappings: that `mappings` is not a list, or else those of each malformed entry.
  List<ContractFault> _mappingFaults() {
    if (json.containsKey(ContractKey.mappings) && json[ContractKey.mappings] is! List) {
      return [ContractFault('/${ContractKey.mappings}', 'is no list')];
    }

    return _faultsOf(mappings);
  }

  /// The faults of each malformed declaration among [declarations].
  static List<ContractFault> _faultsOf(Iterable<Object> declarations) => [
    for (final declaration in declarations)
      if (declaration case DeclarationMalformed(:final faults)) ...faults,
  ];

  /// Reads each declaration of the section [name] with [read].
  Map<String, T> _read<T>(String name, T Function(String name, Object? value) read) => Map.unmodifiable({
    for (final MapEntry(:key, :value) in asMap(json[name]).entries) key: read(key, value),
  });
}
