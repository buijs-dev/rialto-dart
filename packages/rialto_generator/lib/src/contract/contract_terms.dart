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
extension type const ContractKey(String text) implements String {
  // The sections of a contract.
  static const auth = ContractKey('auth');
  static const errors = ContractKey('errors');
  static const events = ContractKey('events');
  static const info = ContractKey('info');
  static const mappings = ContractKey('mappings');
  static const navigation = ContractKey('navigation');
  static const operations = ContractKey('operations');
  static const rialto = ContractKey('rialto');
  static const shapes = ContractKey('shapes');
  static const sources = ContractKey('sources');
  static const storage = ContractKey('storage');
  static const streams = ContractKey('streams');
  static const subscriptions = ContractKey('subscriptions');
  static const types = ContractKey('types');
  static const views = ContractKey('views');

  // The keys of a declaration, or of an object in one.
  static const absentWhen = ContractKey('absentWhen');
  static const aggregateRoot = ContractKey('aggregateRoot');
  static const as = ContractKey('as');
  static const by = ContractKey('by');
  static const channel = ContractKey('channel');
  static const command = ContractKey('command');
  static const converter = ContractKey('converter');
  static const custom = ContractKey('custom');
  static const data = ContractKey('data');
  static const defaultValue = ContractKey('default');
  static const description = ContractKey('description');
  static const direction = ContractKey('direction');
  static const discriminator = ContractKey('discriminator');
  static const emits = ContractKey('emits');
  static const exclusiveMaximum = ContractKey('exclusiveMaximum');
  static const exclusiveMinimum = ContractKey('exclusiveMinimum');
  static const extensible = ContractKey('extensible');
  static const fallback = ContractKey('fallback');
  static const field = ContractKey('field');
  static const format = ContractKey('format');
  static const handler = ContractKey('handler');
  static const identity = ContractKey('identity');
  static const ignore = ContractKey('ignore');
  static const immutable = ContractKey('immutable');
  static const input = ContractKey('input');
  static const invariant = ContractKey('invariant');
  static const kind = ContractKey('kind');
  static const maxItems = ContractKey('maxItems');
  static const maxLength = ContractKey('maxLength');
  static const maxSize = ContractKey('maxSize');
  static const maximum = ContractKey('maximum');
  static const maximumOf = ContractKey('maximumOf');
  static const mediaTypes = ContractKey('mediaTypes');
  static const members = ContractKey('members');
  static const minItems = ContractKey('minItems');
  static const minLength = ContractKey('minLength');
  static const minimum = ContractKey('minimum');
  static const minimumOf = ContractKey('minimumOf');
  static const mode = ContractKey('mode');
  static const multipleOf = ContractKey('multipleOf');
  static const nullable = ContractKey('nullable');
  static const nulls = ContractKey('nulls');
  static const onDuplicate = ContractKey('onDuplicate');
  static const output = ContractKey('output');
  static const parameters = ContractKey('parameters');
  static const partial = ContractKey('partial');
  static const pattern = ContractKey('pattern');
  static const phase = ContractKey('phase');
  static const presence = ContractKey('presence');
  static const properties = ContractKey('properties');
  static const provider = ContractKey('provider');
  static const relation = ContractKey('relation');
  static const requiredWhen = ContractKey('requiredWhen');
  static const rest = ContractKey('rest');
  static const role = ContractKey('role');
  static const rules = ContractKey('rules');
  static const scope = ContractKey('scope');
  static const select = ContractKey('select');
  static const shape = ContractKey('shape');
  static const source = ContractKey('source');
  static const strategy = ContractKey('strategy');
  static const subject = ContractKey('subject');
  static const target = ContractKey('target');
  static const toSource = ContractKey('toSource');
  static const toTarget = ContractKey('toTarget');
  static const transition = ContractKey('transition');
  static const type = ContractKey('type');
  static const uniqueItems = ContractKey('uniqueItems');
  static const unknown = ContractKey('unknown');
  static const value = ContractKey('value');
  static const variants = ContractKey('variants');
  static const version = ContractKey('version');
  static const via = ContractKey('via');
  static const wraps = ContractKey('wraps');
}

/// The values of the contract that the model compares with.
extension type const ContractValue(String text) implements String {
  // The kinds of a type.
  static const entity = ContractValue('entity');
  static const value = ContractValue('value');
  static const enumeration = ContractValue('enum');
  static const projection = ContractValue('projection');
  static const union = ContractValue('union');

  /// The one form of `handler`.
  static const authored = ContractValue('authored');

  /// The one form of `by` of a subject, and a role of a property of a shape.
  static const actor = ContractValue('actor');

  // The roles of a property of a shape.
  static const caller = ContractValue('caller');
  static const application = ContractValue('application');
  static const storage = ContractValue('storage');
  static const derived = ContractValue('derived');

  // The forms in which a caller sends a property of a command shape, besides value.
  static const identity = ContractValue('identity');
  static const command = ContractValue('command');

  // The commands of a shape, and the strategies of an update.
  static const create = ContractValue('create');
  static const update = ContractValue('update');
  static const mergePatch = ContractValue('merge-patch');
  static const replace = ContractValue('replace');

  // The relations of a property.
  static const owned = ContractValue('owned');
  static const reference = ContractValue('reference');

  // The phases of a default, besides storage.
  static const decode = ContractValue('decode');
  static const business = ContractValue('business');

  // The directions of a mapping, which are also the directions of a converter.
  static const toTarget = ContractValue('toTarget');
  static const toSource = ContractValue('toSource');
  static const both = ContractValue('both');

  // The null policies and scopes of a converter.
  static const pass = ContractValue('pass');
  static const skip = ContractValue('skip');
  static const whole = ContractValue('whole');
  static const element = ContractValue('element');

  // The duplicate policies of a set or a map.
  static const reject = ContractValue('reject');
  static const keepFirst = ContractValue('keepFirst');

  /// The one form of `unknown`.
  static const keep = ContractValue('keep');

  /// The one form of `version` of a property mapping.
  static const stored = ContractValue('stored');

  // The modes of an event.
  static const structured = ContractValue('structured');
  static const binary = ContractValue('binary');

  // The directions of a sort.
  static const asc = ContractValue('asc');
  static const desc = ContractValue('desc');
}

/// The scalars of a type expression (K2.12).
extension type const ContractScalar(String text) implements String {
  static const boolean = ContractScalar('boolean');
  static const int32 = ContractScalar('int32');
  static const int64 = ContractScalar('int64');
  static const decimal = ContractScalar('decimal');
  static const float64 = ContractScalar('float64');
  static const string = ContractScalar('string');
  static const uuid = ContractScalar('uuid');
  static const date = ContractScalar('date');
  static const localTime = ContractScalar('localTime');
  static const localDateTime = ContractScalar('localDateTime');
  static const instant = ContractScalar('instant');
  static const offsetDateTime = ContractScalar('offsetDateTime');
  static const zonedDateTime = ContractScalar('zonedDateTime');
  static const duration = ContractScalar('duration');
  static const period = ContractScalar('period');
  static const bytes = ContractScalar('bytes');
  static const json = ContractScalar('json');
  static const binary = ContractScalar('binary');
}

/// The collections of a type expression (K2.12).
extension type const ContractCollection(String text) implements String {
  static const list = ContractCollection('list');
  static const set = ContractCollection('set');
  static const map = ContractCollection('map');
}

/// A form that a string of the contract must have, as the JSON Schema of the contract format gives it, such as a
/// type name.
final class ContractTextForm {
  /// Any text except the empty one (`minLength: 1`).
  static final text = ContractTextForm._('text', RegExp('.', dotAll: true));

  /// The name of a type or shape, such as `Shipment`.
  static final typeName = ContractTextForm._('type name', RegExp(r'^[A-Z][A-Za-z0-9]*$'));

  /// The name of a property or enum member, such as `deliveryNote`.
  static final memberName = ContractTextForm._('member name', RegExp(r'^[a-z][A-Za-z0-9_]*$'));

  /// The name of a source, such as `api`.
  static final sourceName = ContractTextForm._('source name', RegExp(r'^[a-z][A-Za-z0-9]*$'));

  /// The code of an error.
  static final codeName = ContractTextForm._('error code', RegExp(r'^[a-z][A-Za-z0-9]*$'));

  /// A dotted path of member names, such as `destination.city`.
  static final propertyPath = ContractTextForm._(
    'property path',
    RegExp(r'^[a-z][A-Za-z0-9_]*(\.[a-z][A-Za-z0-9_]*)*$'),
  );

  /// A key of the properties of a mapping: a member name, or a path of two into a child (M2.10).
  static final mappingKey = ContractTextForm._(
    'property, nor a path of two properties',
    RegExp(r'^[a-z][A-Za-z0-9_]*(\.[a-z][A-Za-z0-9_]*)?$'),
  );

  /// A reference `<source>#<location>`, such as `api#/paths/~1things/get`.
  static final externalRef = ContractTextForm._('reference <source>#<location>', RegExp(r'^[a-z][A-Za-z0-9]*#'));

  /// A type or shape by its name, or a schema of a source by its reference.
  static final typeRef = ContractTextForm._(
    'type name, nor a reference',
    RegExp(r'^([A-Z][A-Za-z0-9]*$|[a-z][A-Za-z0-9]*#)'),
  );

  /// A media type, such as `application/pdf` or `image/*`.
  static final mediaType = ContractTextForm._(
    'media type',
    RegExp(r'^[a-z0-9][a-z0-9!#$&^_.+-]*/(\*|[a-z0-9][a-z0-9!#$&^_.+-]*)$'),
  );

  /// The CloudEvents type of an event, such as `dev.buijs.shipment.created`.
  static final eventType = ContractTextForm._('event type', RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$'));

  /// A rule of the lifecycle of a type, `<Type>.<rule>`, such as `Thing.close`.
  static final rule = ContractTextForm._('<Type>.<rule>', RegExp(r'^[A-Z][A-Za-z0-9]*\.[a-z][A-Za-z0-9_]*$'));

  /// A JSON Pointer to a value in a request body, such as `/action`.
  static final pointer = ContractTextForm._('JSON Pointer', RegExp(r'^(/[^/]*)+$'));

  /// What a text of this form is called in a fault, such as `type name`.
  final String name;
  final RegExp _pattern;

  ContractTextForm._(
    this.name,
    this._pattern,
  );

  /// Whether [text] has this form.
  bool matches(String text) => _pattern.hasMatch(text);

  /// The message of the fault for [text], which does not have this form.
  String faultOf(String text) => 'is no $name: $text';
}
