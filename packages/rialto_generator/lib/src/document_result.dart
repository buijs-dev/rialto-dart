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
import 'location.dart';

/// What reading a document gave: the document, or why it could not be read. `readDocument` gives it, so that a
/// generator reports a document it cannot read instead of throwing.
sealed class DocumentResult {
  const DocumentResult();
}

/// The document was read.
final class ReadDocument extends DocumentResult {
  final LocatedDocument document;

  const ReadDocument(this.document);
}

/// The document could not be read: the file is missing or not UTF-8, the text is no YAML, holds a key twice or a
/// second document, or is not a mapping.
final class UnreadableDocument extends DocumentResult {
  /// The file, and the line and column of the fault when the text has one.
  final Location location;
  final String message;

  const UnreadableDocument(
    this.location,
    this.message,
  );

  @override
  String toString() => '$location: $message';
}
