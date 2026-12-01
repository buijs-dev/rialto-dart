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

import 'located_document.dart';
import 'reference.dart';

/// An external document the contract refers to, as the tooling gave it to the generator.
sealed class LoadedSource {
  /// The name of the source in the contract's `sources`.
  final String name;
  final String file;

  const LoadedSource({
    required this.name,
    required this.file,
  });
}

/// An OpenAPI or AsyncAPI document, addressed by JSON Pointer; its file is that of the document.
final class DocumentSource extends LoadedSource {
  final LocatedDocument document;

  DocumentSource({
    required super.name,
    required this.document,
  }) : super(file: document.file);
}

/// The sources of one contract, by name.
final class Sources {
  final Map<String, LoadedSource> loaded;

  const Sources(this.loaded);

  /// The element the reference `<source>#<pointer>` points at, or null.
  Object? element(String reference) {
    final parsed = parseReference(reference);
    if (parsed == null) {
      return null;
    }

    return switch (loaded[parsed.source]) {
      DocumentSource(:final document) => document.at(parsed.location),
      null => null,
    };
  }
}
