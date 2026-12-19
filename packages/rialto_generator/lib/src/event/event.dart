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

import '../contract/contract_fault.dart';
import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';

/// One entry in the contract's `events` section.
///
/// The reader returns an [Event] or an [EventDeclarationMalformed]. The CLI checks that the subject path
/// resolves in the event data and that the channel exists in the AsyncAPI source.
sealed class EventDeclaration {
  /// The original object, including untyped keys. If the reader received a non-object entry,
  /// this is an empty object and the malformed declaration reports the fault.
  final JsonObject json;

  const EventDeclaration({required this.json});

  /// Reads [value] as the event called [name] in the contract's `events`.
  ///
  /// The name only serves to locate faults. `Contract.events` calls this for every entry, so a generator rarely needs
  /// to.
  factory EventDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: JsonPointer.root.child(ContractKey.events).child(name),
    value: value,
    read: Event._read,
    malformed: (faults) => EventDeclarationMalformed(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// A CloudEvent that the application publishes: its attributes, the type of its data, and the channel it goes to.
///
/// Every key is required, so each field always holds a value.
final class Event extends EventDeclaration {
  /// The CloudEvents `type`, such as `dev.buijs.shipment.created`.
  final String type;

  /// The CloudEvents `source`, which identifies the context in which the event happened.
  final String source;

  /// The property path in the data whose value becomes the CloudEvents `subject`, such as `id`.
  final String subject;

  /// The name of the type of the event's data.
  final String data;

  /// The channel the event is published on, as a reference into an `asyncapi` source, such as
  /// `events#/channels/shipments`.
  final String channel;

  /// How the event is written on its channel.
  final EventMode mode;

  const Event({
    required super.json,
    required this.type,
    required this.source,
    required this.subject,
    required this.data,
    required this.channel,
    required this.mode,
  });

  static Event? _read(DeclarationReader event) {
    final type = event.string(ContractKey.type, ContractTextForm.eventType);
    final source = event.string(ContractKey.source, ContractTextForm.text);
    final subject = event.string(ContractKey.subject, ContractTextForm.propertyPath);
    final data = event.string(ContractKey.data, ContractTextForm.typeName);
    final channel = event.string(ContractKey.channel, ContractTextForm.externalRef);
    final mode = event.choice(ContractKey.mode, EventMode._byText);
    if (event.hasFaults) {
      return null;
    }

    return Event(
      json: event.json,
      type: type!,
      source: source!,
      subject: subject!,
      data: data!,
      channel: channel!,
      mode: mode!,
    );
  }
}

/// How an event is written on its channel, as the CloudEvents content modes define it.
enum EventMode {
  /// `structured`: the attributes and the data are encoded together in the message body.
  structured,

  /// `binary`: the attributes go in the message headers, and the data alone is the body.
  binary;

  /// Each mode by its text in the contract.
  static const _byText = {ContractValue.structured: structured, ContractValue.binary: binary};
}

/// An event that does not have the form the specification gives it, with every fault found in it.
///
/// An event is malformed as a whole as soon as one of its keys is faulty. Report its [faults] and do not generate
/// from it.
final class EventDeclarationMalformed extends EventDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const EventDeclarationMalformed({
    required super.json,
    required this.faults,
  });
}
