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

import '../document/located_document.dart';
import 'reference.dart';

/// An external document that the contract refers to through its `sources`, once it is loaded.
sealed class LoadedSource {
  /// The name of the source in the contract's `sources`, as references use it, such as `api` in
  /// `api#/components/schemas/Shipment`.
  final String name;

  /// The path of the file the source was read from.
  final String file;

  const LoadedSource({
    required this.name,
    required this.file,
  });
}

/// An OpenAPI, AsyncAPI or JSON Schema source, whose elements a reference addresses by JSON Pointer.
///
/// Read the document with `readDocument`; its file becomes the [file] of the source.
final class LoadedSourceDocument extends LoadedSource {
  /// The document of the source.
  final LocatedDocument document;

  LoadedSourceDocument({
    required super.name,
    required this.document,
  }) : super(file: document.file);
}

/// The loaded sources of one contract, through which a reference such as `api#/components/schemas/Shipment` is
/// resolved.
final class Sources {
  /// Each loaded source, by its name in the contract's `sources`.
  final Map<String, LoadedSource> loaded;

  const Sources(this.loaded);

  /// The element that the reference `<source>#<pointer>` points at, or null when the reference does not resolve, for
  /// instance because its source is not loaded.
  Object? element(String reference) {
    final parsed = parseReference(reference);
    if (parsed == null) {
      return null;
    }

    return switch (loaded[parsed.source]) {
      LoadedSourceDocument(:final document) => document.at(parsed.location),
      null => null,
    };
  }
}
