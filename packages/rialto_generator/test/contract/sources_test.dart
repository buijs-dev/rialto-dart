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
import 'package:test/test.dart';

import '../documents.dart';

/// The sources of a contract: each by its name, and the element a reference `<source>#<pointer>` points at.
void main() {
  group('given the sources of a contract', () {
    final document = readText('{"components": {"schemas": {"Thing": {}}}}', 'api.json');
    final sources = Sources({'api': LoadedSourceDocument(name: 'api', document: document)});

    test('when a source is looked up by its name, then it has that name, the file and the document', () {
      // When
      final api = sources.loaded['api']! as LoadedSourceDocument;

      // Then
      expect((api.name, api.file), ('api', 'api.json'));
      expect(api.document, same(document));
    });

    test('when a reference has a pointer into a source, then it gives the element the pointer names', () {
      // When
      final thing = sources.element('api#/components/schemas/Thing');
      final root = sources.element('api#');

      // Then
      expect(thing, isEmpty);
      expect(root, document.root);
    });

    test('when a reference has no pointer, names a missing element or a missing source, then it gives nothing', () {
      for (final reference in ['api', 'api#/components/schemas/Nope', 'db#thing']) {
        // When
        final element = sources.element(reference);

        // Then
        expect(element, isNull, reason: reference);
      }
    });
  });
}
