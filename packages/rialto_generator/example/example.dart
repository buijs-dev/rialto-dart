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

import 'package:rialto_generator/rialto_generator.dart';

void main() {
  // These excerpts keep the example self-contained. Omit text to read each file from disk.
  final read = readDocument(
    'shipment.bundled.yaml',
    text: '''
types:
  Shipment:
    kind: entity
    identity: [id]
    properties:
      id: {type: string}
operations:
  getShipment:
    output: Shipment
mappings:
  - source: api#/components/schemas/Shipment
    target: Shipment
    direction: both
    properties:
      id: {source: id}
''',
  );
  final readApi = readDocument(
    'openapi.yaml',
    text: '''
components:
  schemas:
    Shipment:
      type: object
      properties:
        id: {type: string}
''',
  );

  if (read is! DocumentResultRead || readApi is! DocumentResultRead) {
    [read, readApi].whereType<DocumentResultUnreadable>().forEach(print);
    return;
  }

  final document = read.document;
  final contract = Contract(document.root);
  if (contract.faults.isNotEmpty) {
    printFaults(contract, document);
    return;
  }

  printOperations(contract, document);
  printMappings(contract, Sources({'api': LoadedSourceDocument(name: 'api', document: readApi.document)}));
}

/// Prints each fault of [contract] at its line and column in [document].
void printFaults(Contract contract, LocatedDocument document) {
  for (final ContractFault(:pointer, :message) in contract.faults) {
    print('${document.locate(pointer)}: $message');
  }
}

/// Prints what each operation of [contract] returns, at its line and column in [document].
void printOperations(Contract contract, LocatedDocument document) {
  for (final MapEntry(key: name, :value) in contract.operations.entries) {
    if (value case Operation(:final output)) {
      final location = document.locate('/operations/${LocatedDocument.segment(name)}');
      print('$name returns ${output ?? 'nothing'} at $location');
    }
  }
}

/// Prints the schema in [sources] that each mapping of [contract] maps its target to.
void printMappings(Contract contract, Sources sources) {
  for (final mapping in contract.mappings.whereType<Mapping>()) {
    final schema = sources.element(mapping.source);
    print('${mapping.target} maps to $schema');
  }
}
