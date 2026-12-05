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

// Every key, value and word of the contract format that the code reads or compares with is a constant here, so that
// each is written once.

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
  static const absentWhen = 'absentWhen';
  static const aggregateRoot = 'aggregateRoot';
  static const as = 'as';
  static const by = 'by';
  static const channel = 'channel';
  static const command = 'command';
  static const converter = 'converter';
  static const custom = 'custom';
  static const data = 'data';
  static const defaultValue = 'default';
  static const description = 'description';
  static const direction = 'direction';
  static const discriminator = 'discriminator';
  static const emits = 'emits';
  static const exclusiveMaximum = 'exclusiveMaximum';
  static const exclusiveMinimum = 'exclusiveMinimum';
  static const extensible = 'extensible';
  static const fallback = 'fallback';
  static const field = 'field';
  static const format = 'format';
  static const handler = 'handler';
  static const identity = 'identity';
  static const ignore = 'ignore';
  static const immutable = 'immutable';
  static const input = 'input';
  static const invariant = 'invariant';
  static const kind = 'kind';
  static const maxItems = 'maxItems';
  static const maxLength = 'maxLength';
  static const maxSize = 'maxSize';
  static const maximum = 'maximum';
  static const maximumOf = 'maximumOf';
  static const mediaTypes = 'mediaTypes';
  static const members = 'members';
  static const minItems = 'minItems';
  static const minLength = 'minLength';
  static const minimum = 'minimum';
  static const minimumOf = 'minimumOf';
  static const mode = 'mode';
  static const multipleOf = 'multipleOf';
  static const nullAs = 'nullAs';
  static const nullable = 'nullable';
  static const nulls = 'nulls';
  static const onDuplicate = 'onDuplicate';
  static const output = 'output';
  static const parameters = 'parameters';
  static const partial = 'partial';
  static const pattern = 'pattern';
  static const phase = 'phase';
  static const presence = 'presence';
  static const properties = 'properties';
  static const provider = 'provider';
  static const relation = 'relation';
  static const requiredWhen = 'requiredWhen';
  static const rest = 'rest';
  static const role = 'role';
  static const rules = 'rules';
  static const scope = 'scope';
  static const select = 'select';
  static const shape = 'shape';
  static const source = 'source';
  static const strategy = 'strategy';
  static const subject = 'subject';
  static const target = 'target';
  static const toSource = 'toSource';
  static const toTarget = 'toTarget';
  static const transition = 'transition';
  static const type = 'type';
  static const uniqueItems = 'uniqueItems';
  static const unknown = 'unknown';
  static const value = 'value';
  static const variants = 'variants';
  static const version = 'version';
  static const via = 'via';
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

  // The forms in which a caller sends a property of a command shape, besides value.
  static const identity = 'identity';
  static const command = 'command';

  // The commands of a shape, and the strategies of an update.
  static const create = 'create';
  static const update = 'update';
  static const mergePatch = 'merge-patch';
  static const replace = 'replace';

  // The relations of a property.
  static const owned = 'owned';
  static const reference = 'reference';

  // The phases of a default, besides storage.
  static const decode = 'decode';
  static const business = 'business';

  // The directions of a mapping, which are also the directions of a converter.
  static const toTarget = 'toTarget';
  static const toSource = 'toSource';
  static const both = 'both';

  // The null policies and scopes of a converter.
  static const pass = 'pass';
  static const skip = 'skip';
  static const whole = 'whole';
  static const element = 'element';

  // The duplicate policies of a set or a map.
  static const reject = 'reject';
  static const keepFirst = 'keepFirst';

  /// The one form of `unknown`.
  static const keep = 'keep';

  /// The one form of `nullAs`.
  static const empty = 'empty';

  /// The one form of `version` of a property mapping.
  static const stored = 'stored';

  // The modes of an event.
  static const structured = 'structured';
  static const binary = 'binary';

  // The directions of a sort.
  static const asc = 'asc';
  static const desc = 'desc';
}

/// The scalars of a type expression (K2.12).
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

/// The collections of a type expression (K2.12).
abstract final class Collection {
  static const list = 'list';
  static const set = 'set';
  static const map = 'map';
}

/// A form that a string of the contract must have, as the JSON Schema of the contract format gives it, such as a
/// type name.
final class TextForm {
  /// Any text except the empty one (`minLength: 1`).
  static final text = TextForm._('text', RegExp('.', dotAll: true));

  /// The name of a type or shape, such as `Shipment`.
  static final typeName = TextForm._('type name', RegExp(r'^[A-Z][A-Za-z0-9]*$'));

  /// The name of a property or enum member, such as `deliveryNote`.
  static final memberName = TextForm._('member name', RegExp(r'^[a-z][A-Za-z0-9_]*$'));

  /// The name of a source, such as `api`.
  static final sourceName = TextForm._('source name', RegExp(r'^[a-z][A-Za-z0-9]*$'));

  /// The code of an error.
  static final codeName = TextForm._('error code', RegExp(r'^[a-z][A-Za-z0-9]*$'));

  /// A dotted path of member names, such as `destination.city`.
  static final propertyPath = TextForm._('property path', RegExp(r'^[a-z][A-Za-z0-9_]*(\.[a-z][A-Za-z0-9_]*)*$'));

  /// A key of the properties of a mapping: a member name, or a path of two into a child (M2.10).
  static final mappingKey = TextForm._(
    'property, nor a path of two properties',
    RegExp(r'^[a-z][A-Za-z0-9_]*(\.[a-z][A-Za-z0-9_]*)?$'),
  );

  /// A reference `<source>#<location>`, such as `api#/paths/~1things/get`.
  static final externalRef = TextForm._('reference <source>#<location>', RegExp(r'^[a-z][A-Za-z0-9]*#'));

  /// A type or shape by its name, or a schema of a source by its reference.
  static final typeRef = TextForm._('type name, nor a reference', RegExp(r'^([A-Z][A-Za-z0-9]*$|[a-z][A-Za-z0-9]*#)'));

  /// A media type, such as `application/pdf` or `image/*`.
  static final mediaType = TextForm._(
    'media type',
    RegExp(r'^[a-z0-9][a-z0-9!#$&^_.+-]*/(\*|[a-z0-9][a-z0-9!#$&^_.+-]*)$'),
  );

  /// The CloudEvents type of an event, such as `dev.buijs.shipment.created`.
  static final eventType = TextForm._('event type', RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$'));

  /// A rule of the lifecycle of a type, `<Type>.<rule>`, such as `Thing.close`.
  static final rule = TextForm._('<Type>.<rule>', RegExp(r'^[A-Z][A-Za-z0-9]*\.[a-z][A-Za-z0-9_]*$'));

  /// A JSON Pointer to a value in a request body, such as `/action`.
  static final pointer = TextForm._('JSON Pointer', RegExp(r'^(/[^/]*)+$'));

  /// What a text of this form is called in a fault, such as `type name`.
  final String name;
  final RegExp _pattern;

  TextForm._(
    this.name,
    this._pattern,
  );

  /// Whether [text] has this form.
  bool matches(String text) => _pattern.hasMatch(text);

  /// The message of the fault for [text], which does not have this form.
  String faultOf(String text) => 'is no $name: $text';
}
