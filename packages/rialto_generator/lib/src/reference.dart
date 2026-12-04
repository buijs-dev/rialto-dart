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

/// Splits a reference `<source>#<location>`, such as `api#/paths/~1things/get`, into the name of the source and the
/// location in it.
///
/// It returns null only when [text] has no `#` after a non-empty source name; it does not check the form of the name
/// or the location.
({String source, String location})? parseReference(String text) {
  final hash = text.indexOf('#');
  if (hash <= 0) {
    return null;
  }

  return (source: text.substring(0, hash), location: text.substring(hash + 1));
}
