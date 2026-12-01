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

// Reads a bundled contract and the OpenAPI document of its source. Prints every fault of the contract with its file,
// line and column; or, when it has none, the output of each operation.
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final read = readDocument('build/shipment.bundled.yaml');
  final readApi = readDocument('openapi.yaml');
  if (read is! ReadDocument || readApi is! ReadDocument) {
    [read, readApi].whereType<UnreadableDocument>().forEach(print);
    return;
  }

  final document = read.document;
  final contract = Contract(document.root);
  if (contract.faults.isNotEmpty) {
    for (final ContractFault(:pointer, :message) in contract.faults) {
      print('${document.locate(pointer)}: $message');
    }
    return;
  }

  for (final MapEntry(key: name, :value) in contract.operations.entries) {
    if (value case Operation(:final output)) {
      final location = document.locate('/operations/${LocatedDocument.segment(name)}');
      print('$name returns ${output ?? 'nothing'} at $location');
    }
  }

  final sources = Sources({'api': DocumentSource(name: 'api', document: readApi.document)});
  print(sources.element('api#/components/schemas/Shipment'));
}
