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

// Every key, value and word of the contract format that the code reads by or compares with is a constant here, so
// that each is written once.

/// The keys of the contract that the model reads.
abstract final class Key {
  // The sections of a contract.
  static const auth = 'auth';
  static const errors = 'errors';
  static const events = 'events';
  static const info = 'info';
  static const mappings = 'mappings';
  static const navigation = 'navigation';
  static const operations = 'operations';
  static const rialto = 'rialto';
  static const shapes = 'shapes';
  static const sources = 'sources';
  static const storage = 'storage';
  static const streams = 'streams';
  static const subscriptions = 'subscriptions';
  static const types = 'types';
  static const views = 'views';

  // The keys of a declaration, or of an object in one.
  static const by = 'by';
  static const channel = 'channel';
  static const data = 'data';
  static const direction = 'direction';
  static const discriminator = 'discriminator';
  static const emits = 'emits';
  static const field = 'field';
  static const handler = 'handler';
  static const identity = 'identity';
  static const input = 'input';
  static const kind = 'kind';
  static const maxItems = 'maxItems';
  static const members = 'members';
  static const mode = 'mode';
  static const output = 'output';
  static const parameters = 'parameters';
  static const partial = 'partial';
  static const properties = 'properties';
  static const rest = 'rest';
  static const role = 'role';
  static const rules = 'rules';
  static const select = 'select';
  static const source = 'source';
  static const subject = 'subject';
  static const transition = 'transition';
  static const type = 'type';
  static const variants = 'variants';
  static const version = 'version';
  static const wraps = 'wraps';
}

/// The values of the contract that the model compares with.
abstract final class Value {
  // The kinds of a type.
  static const entity = 'entity';
  static const value = 'value';
  static const enumeration = 'enum';
  static const projection = 'projection';
  static const union = 'union';

  /// The one form of `handler`.
  static const authored = 'authored';

  /// The one form of `by` of a subject, and a role of a property of a shape.
  static const actor = 'actor';

  // The roles of a property of a shape.
  static const caller = 'caller';
  static const application = 'application';
  static const storage = 'storage';
  static const derived = 'derived';

  // The modes of an event.
  static const structured = 'structured';
  static const binary = 'binary';

  // The directions of a sort.
  static const asc = 'asc';
  static const desc = 'desc';
}

/// The scalars of a type expression (K2.1).
abstract final class Scalar {
  static const boolean = 'boolean';
  static const int32 = 'int32';
  static const int64 = 'int64';
  static const decimal = 'decimal';
  static const float64 = 'float64';
  static const string = 'string';
  static const uuid = 'uuid';
  static const date = 'date';
  static const time = 'time';
  static const localDateTime = 'localDateTime';
  static const instant = 'instant';
  static const offsetDateTime = 'offsetDateTime';
  static const zonedDateTime = 'zonedDateTime';
  static const duration = 'duration';
  static const period = 'period';
  static const bytes = 'bytes';
  static const json = 'json';
  static const binary = 'binary';
}

/// The collections of a type expression (K2.1).
abstract final class Collection {
  static const list = 'list';
  static const set = 'set';
  static const map = 'map';
}
