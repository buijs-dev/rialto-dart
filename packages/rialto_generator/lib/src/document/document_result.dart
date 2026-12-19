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

/// The result of `readDocument`. A [DocumentResultRead] contains the document. A [DocumentResultUnreadable]
/// describes a file or parsing error.
sealed class DocumentResult {
  const DocumentResult();
}

/// A document that was read.
final class DocumentResultRead extends DocumentResult {
  /// The document, with the location of every element.
  final LocatedDocument document;

  const DocumentResultRead(this.document);
}

/// A document that could not be read, with where and why.
///
/// That happens when the file is missing or not UTF-8, when the text is not YAML, holds a key twice, holds a second
/// document or is not a mapping, and when it holds YAML that `package:yaml` cannot read, such as some tagged numbers
/// (see `readDocument`).
final class DocumentResultUnreadable extends DocumentResult {
  /// The file, with the line and column of the fault when available.
  final Location location;

  /// Why the document could not be read.
  final String message;

  const DocumentResultUnreadable(
    this.location,
    this.message,
  );

  @override
  String toString() => '$location: $message';
}
