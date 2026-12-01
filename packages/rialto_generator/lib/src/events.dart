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
import 'json_object.dart';
import 'json_pointer.dart';
import 'json_values.dart';

/// An event of the contract's `events`, read in the form the specification gives it; a [MalformedEvent] when it is
/// not in that form.
///
/// Reading checks that each required key is there, that each key holds the JSON type the specification gives it,
/// and that each value is one the specification names; the `rialto` command line validates the rest.
sealed class EventDeclaration {
  /// The event as written, with the keys the model does not read, such as `description`.
  final JsonObject json;

  const EventDeclaration({required this.json});

  /// The event [name] of a contract's `events`, as [value] holds it.
  factory EventDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: '/${Key.events}/${pointerSegment(name)}',
    value: value,
    read: Event._read,
    malformed: (faults) => MalformedEvent(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// A CloudEvent the application publishes: its attributes, the type of its data, and the channel it goes to.
final class Event extends EventDeclaration {
  /// The CloudEvents `type`, such as `dev.buijs.shipment.created`.
  final String type;

  /// The CloudEvents `source`.
  final String source;

  /// The property path of the data that is the CloudEvents `subject`.
  final String subject;

  /// The type of its data.
  final String data;

  /// The channel it goes to, as a reference such as `events#/channels/shipments`.
  final String channel;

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
    final type = event.string(Key.type);
    final source = event.string(Key.source);
    final subject = event.string(Key.subject);
    final data = event.string(Key.data);
    final channel = event.reference(Key.channel);
    final mode = event.choice(Key.mode, EventMode._byText);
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

/// How an event is written on its channel: with its attributes in the message (`structured`), or in its headers
/// (`binary`).
enum EventMode {
  structured,
  binary;

  /// Each mode by its text in the contract.
  static const _byText = {Value.structured: structured, Value.binary: binary};
}

/// An event that is not in the form the specification gives it: every fault, with where it is and why.
final class MalformedEvent extends EventDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedEvent({
    required super.json,
    required this.faults,
  });
}
