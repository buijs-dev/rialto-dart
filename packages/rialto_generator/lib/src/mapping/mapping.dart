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

import '../contract/contract_fault.dart';
import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';

/// One entry in the contract's `mappings` section.
///
/// The reader returns a [Mapping] or a [MappingDeclarationMalformed]. It checks the structure of each
/// property mapping, including restrictions on `presence` (M3.11). The CLI checks that paths resolve and
/// that the mapping covers all required properties (M2.8).
sealed class MappingDeclaration {
  /// The original object, including untyped keys. If the reader received a non-object entry,
  /// this is an empty object and the malformed declaration reports the fault.
  final JsonObject json;

  const MappingDeclaration({required this.json});

  /// Reads [value] as the entry at [index] of the contract's `mappings`.
  ///
  /// The index only serves to locate faults. `Contract.mappings` calls this for every entry, so a generator rarely
  /// needs to.
  factory MappingDeclaration.read(int index, Object? value) => readDeclaration(
    pointer: JsonPointer.root.child(ContractKey.mappings).element(index),
    value: value,
    read: Mapping._read,
    malformed: (faults) => MappingDeclarationMalformed(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// How the values of two representations, a source and a target, correspond, in one direction or in both.
///
/// The names [source] and [target] fix the sides, not the flow of values: a key of [properties] names a property of
/// the target, and the [MappingProperty.source] of its entry a path on the source side, whatever the [direction]
/// (M2.8). With `colour: {source: hue}`, a [MappingDirection.toTarget] mapping copies `hue` to `colour`, a
/// [MappingDirection.toSource] mapping copies `colour` to `hue`, and a [MappingDirection.both] mapping does both.
///
/// The entry names each property of both sides, in [properties] or in [ignore] (M2.11). Equal names never make two
/// properties correspond, nor two enum members (M3.5). A discriminator of a variant, the properties of a union mapping,
/// and a property of a shape whose role is not `caller` need no name.
final class Mapping extends MappingDeclaration {
  /// The source side: a contract type or shape by its name, or a schema of an external source by its reference, such
  /// as `api#/components/schemas/Shipment`.
  final String source;

  /// The target side: a contract type or shape by its name, or a schema of an external source by its reference.
  final String target;

  /// Which way the values go; each direction resolves its own coverage (M2.4).
  final MappingDirection direction;

  /// The mapping of each property that is not ignored, by the name of the property; empty when the entry declares none.
  ///
  /// A key names a property of the [target], with two exceptions (M2.8): with `custom: true` in a `toSource` or `both`
  /// entry it may name a property that only the source has, and with `version: stored` it names a property of the
  /// external side. A key may also be a path `<p>.<q>` into a child of the target (M2.10). A dot can also be part of the
  /// name of a property of a schema: the longest name that the schema declares wins (M2.12).
  final Map<String, MappingProperty> properties;

  /// The properties to leave out, of either side; empty when the entry declares none.
  ///
  /// An ignored property supplies nothing, so ignoring a source property never covers a target property (M2.2).
  final List<String> ignore;

  /// For a union, the discriminator value of the [target] that each discriminator value of the [source] maps to
  /// (M3.10); empty when the entry declares none.
  final Map<String, String> variants;

  const Mapping({
    required super.json,
    required this.source,
    required this.target,
    required this.direction,
    this.properties = const {},
    this.ignore = const [],
    this.variants = const {},
  });

  static Mapping? _read(DeclarationReader mapping) {
    final source = mapping.string(ContractKey.source, ContractTextForm.typeRef);
    final target = mapping.string(ContractKey.target, ContractTextForm.typeRef);
    final direction = mapping.choice(ContractKey.direction, MappingDirection._byText);
    final properties = mapping.optional(ContractKey.properties, (_) => _properties(mapping));
    final ignore = mapping.optional(ContractKey.ignore, (key) => mapping.strings(key, ContractTextForm.text));
    // As in the JSON Schema of the contract format, only the target side must be non-empty: the source side is a value
    // of the source, which may be any text.
    final variants = mapping.optional(
      ContractKey.variants,
      (key) => mapping.stringMap(key: key, values: ContractTextForm.text),
    );
    if (mapping.hasFaults) {
      return null;
    }

    return Mapping(
      json: mapping.json,
      source: source!,
      target: target!,
      direction: direction!,
      properties: properties ?? const {},
      ignore: ignore ?? const [],
      variants: variants ?? const {},
    );
  }

  /// Reads the property mappings. A key is any text, as a schema may use any name for a property (M2.12): the validator
  /// checks whether it names one.
  static Map<String, MappingProperty>? _properties(DeclarationReader mapping) => mapping.each(
    key: ContractKey.properties,
    read: (entries, name) => entries.nested(name, (property) => MappingProperty._read(property, name)),
    names: ContractTextForm.text,
  );
}

/// An entry of `mappings` that does not have the form the specification gives it, with every fault found in it.
///
/// An entry is malformed as a whole as soon as one of its keys or property mappings is faulty. Report its [faults]
/// and do not generate from it.
final class MappingDeclarationMalformed extends MappingDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const MappingDeclarationMalformed({
    required super.json,
    required this.faults,
  });
}

/// Which way the values of a mapping go.
enum MappingDirection {
  /// From the source to the target.
  toTarget,

  /// From the target to the source.
  toSource,

  /// Both ways. Each direction resolves its own coverage, converters and ignored properties (M2.4): one direction
  /// never implies the other.
  both;

  /// Each direction by its text in the contract.
  static const _byText = {ContractValue.toTarget: toTarget, ContractValue.toSource: toSource, ContractValue.both: both};
}

/// How one property of a mapping gets its value: from a path on the source side, through a converter, from authored
/// code, or from one of the special forms `version: stored` and `presence`.
///
/// A key the entry does not declare reads as null, false or empty, except [onDuplicate], which is then
/// [MappingDuplicatePolicy.reject] (M4.5).
///
/// Reading checks which keys go together: an entry has one of `source`, `custom`, `version` and `presence`,
/// `custom` does not go with `source`, `version: stored` goes with none of `source`, `custom` and `converter`, and
/// `presence` goes with nothing else. The validator checks a path key, as only it knows the names of a schema (M2.12).
final class MappingProperty {
  /// The keys of which an entry has at least one, as they say where the value comes from (M2.11).
  static const _origins = [ContractKey.source, ContractKey.custom, ContractKey.version, ContractKey.presence];

  /// The keys that do not go with `version: stored`, as the JSON Schema of the contract format gives them. M2.8 says
  /// such an entry declares nothing else; the `rialto` command line checks the rest.
  static const _notWithVersion = [ContractKey.source, ContractKey.custom, ContractKey.converter];

  /// The keys that do not go with `presence` (M3.11).
  static const _notWithPresence = [
    ContractKey.source,
    ContractKey.custom,
    ContractKey.converter,
    ContractKey.members,
    ContractKey.fallback,
    ContractKey.unknown,
    ContractKey.onDuplicate,
    ContractKey.version,
  ];

  /// The entry exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
  final JsonObject json;

  /// A [MappingSourcePath] or a [MappingSourceForm] with separate paths for identity and command (M2.8).
  /// Null when the entry omits `source`.
  final MappingSource? source;

  /// The authored converters and their null and scope policies (M3.7, M3.9), or null when the entry declares none.
  final MappingConverter? converter;

  /// Whether authored code supplies the value (`custom: true`, M2.5, M2.6); false when the entry does not say.
  ///
  /// Generated code calls that code and has no fallback: a missing implementation must make generation or compilation
  /// fail.
  final bool custom;

  /// Whether the property carries the stored version of the entity on the other side (`version: stored`, M2.9);
  /// false when the entry does not say.
  ///
  /// The key then names a property of the external side. Toward the contract the value is only read as the
  /// precondition token, because the version is not a property of the type.
  final bool storedVersion;

  /// The source property whose presence in the input sets this boolean property (`presence: <property>`, M3.11), or
  /// null when the entry declares none.
  ///
  /// The flag is true when the property was in the input, with a value or null, and false when it was absent. It
  /// applies toward the target only.
  final String? presence;

  /// For an enum, the member of the target that each member of the source corresponds to (M3.5); empty when the entry
  /// declares none.
  final Map<String, String> members;

  /// For an enum, the member of the output that any other value of the input becomes (M3.5), or null when the entry
  /// declares none. In a `both` mapping it applies toward the target only.
  final String? fallback;

  /// For an enum, whether any other value is kept as it is (`unknown: keep`, M3.5); false when the entry does not say.
  final bool keepUnknown;

  /// For a set or a map, what a duplicate element or key does (M4.5); [MappingDuplicatePolicy.reject] when the entry does not
  /// say.
  final MappingDuplicatePolicy onDuplicate;

  const MappingProperty({
    required this.json,
    this.source,
    this.converter,
    this.custom = false,
    this.storedVersion = false,
    this.presence,
    this.members = const {},
    this.fallback,
    this.keepUnknown = false,
    this.onDuplicate = MappingDuplicatePolicy.reject,
  });

  /// Reads the mapping of the property [name], or of the path [name] into a child.
  static MappingProperty? _read(DeclarationReader property, String name) {
    final source = property.optional(ContractKey.source, (_) => MappingSource._read(property));
    final converter = property.optional(ContractKey.converter, (key) => property.nested(key, MappingConverter._read));
    final custom = property.optional(ContractKey.custom, property.flag);
    final storedVersion = property.optional(ContractKey.version, (key) => property.constant(key, ContractValue.stored));
    final presence = property.optional(
      ContractKey.presence,
      (key) => property.string(key, ContractTextForm.text),
    );
    // As with `variants` of a mapping, the source side is a member of the source, which may be any text.
    final members = property.optional(
      ContractKey.members,
      (key) => property.stringMap(key: key, values: ContractTextForm.text),
    );
    final fallback = property.optional(ContractKey.fallback, (key) => property.string(key, ContractTextForm.text));
    final keepUnknown = property.optional(ContractKey.unknown, (key) => property.constant(key, ContractValue.keep));
    final onDuplicate = property.optional(
      ContractKey.onDuplicate,
      (key) => property.choice(key, MappingDuplicatePolicy._byText),
    );
    _checkKeys(property);
    if (property.hasFaults) {
      return null;
    }

    return MappingProperty(
      json: property.json,
      source: source,
      converter: converter,
      custom: custom ?? false,
      storedVersion: storedVersion ?? false,
      presence: presence,
      members: members ?? const {},
      fallback: fallback,
      keepUnknown: keepUnknown ?? false,
      onDuplicate: onDuplicate ?? MappingDuplicatePolicy.reject,
    );
  }

  /// Records a fault for each key that does not go with the others, or that is missing.
  ///
  /// An entry has at least one of the keys that say where its value comes from (M2.11). `custom` supplies the value
  /// instead of a `source`, though it may still have a `converter`. `version: stored` goes with none of `source`,
  /// `custom` and `converter` (M2.8), and `presence` goes with nothing else (M3.11). The last two follow the JSON
  /// Schema of the contract format.
  static void _checkKeys(DeclarationReader property) {
    if (!_origins.any(property.has)) {
      property.fault(property.pointer, 'has none of ${_origins.join(', ')}');
    }

    if (property.has(ContractKey.custom)) {
      property.disallow(ContractKey.source, 'is not with ${ContractKey.custom}');
    }

    if (property.has(ContractKey.version)) {
      for (final key in _notWithVersion) {
        property.disallow(key, 'is not with ${ContractKey.version}');
      }
    }

    if (property.has(ContractKey.presence)) {
      for (final key in _notWithPresence) {
        property.disallow(key, 'is not with ${ContractKey.presence}');
      }
    }
  }
}

/// The `source` of a property mapping: one path on the source side, or, for a property the caller may send in two
/// forms, a path per form.
sealed class MappingSource {
  const MappingSource();

  static MappingSource? _read(DeclarationReader property) {
    final source = property.json[ContractKey.source];
    if (source is String) {
      return switch (property.string(ContractKey.source, ContractTextForm.text)) {
        final path? => MappingSourcePath(path),
        null => null,
      };
    }

    if (source is Map) {
      return property.nested(ContractKey.source, MappingSourceForm._read);
    }

    return property.fault(
      property.at(ContractKey.source),
      'is no path, nor {${ContractKey.identity}, ${ContractKey.command}}',
    );
  }
}

/// One path on the source side, such as `deliveryNote` or `destination.city`.
final class MappingSourcePath extends MappingSource {
  /// The dotted path, which starts with a property of the source.
  final String path;

  const MappingSourcePath(this.path);

  @override
  bool operator ==(Object other) => other is MappingSourcePath && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => path;
}

/// The source of a property that the caller may send either as an existing entity or as a new one
/// (`as: [identity, command]`, L1.7), written `source: {identity: <path>, command: <path>}`.
final class MappingSourceForm extends MappingSource {
  /// The path of the form that sends the identity of an existing entity.
  final String identity;

  /// The path of the form that sends a command that creates a new entity.
  final String command;

  const MappingSourceForm(
    this.identity,
    this.command,
  );

  static MappingSourceForm? _read(DeclarationReader source) {
    final identity = source.string(ContractKey.identity, ContractTextForm.text);
    final command = source.string(ContractKey.command, ContractTextForm.text);
    if (source.hasFaults) {
      return null;
    }

    return MappingSourceForm(identity!, command!);
  }

  @override
  bool operator ==(Object other) =>
      other is MappingSourceForm && (other.identity, other.command) == (identity, command);

  @override
  int get hashCode => Object.hash(identity, command);

  @override
  String toString() => '{identity: $identity, command: $command}';
}

/// The authored converters of a property mapping, `converter: {toTarget, toSource, nulls, scope}`, and the policies
/// the mapper applies around them (M3.7, M3.9).
///
/// A converter is authored code that the contract names; the mapper calls it, enforces the target's constraints on
/// its result, and passes on its failure without retrying it. A converter declares at least one of [toTarget] and
/// [toSource].
final class MappingConverter {
  /// The name of the converter toward the target, or null when it declares none.
  final String? toTarget;

  /// The name of the converter toward the source, or null when it declares none.
  final String? toSource;

  /// What the mapper does with null (M3.9); [MappingConverterNulls.skip] when the converter does not say.
  final MappingConverterNulls nulls;

  /// Whether the converter takes a collection as a whole or element by element (M3.9), or null when the converter
  /// does not say.
  ///
  /// When null, the generator resolves the default from the mapped type. Lists, sets and maps use
  /// [MappingConverterScope.element]. All other values use [MappingConverterScope.whole].
  final MappingConverterScope? scope;

  const MappingConverter({
    this.toTarget,
    this.toSource,
    this.nulls = MappingConverterNulls.skip,
    this.scope,
  });

  static MappingConverter? _read(DeclarationReader converter) {
    final toTarget = converter.optional(ContractKey.toTarget, (key) => converter.string(key, ContractTextForm.text));
    final toSource = converter.optional(ContractKey.toSource, (key) => converter.string(key, ContractTextForm.text));
    final nulls = converter.optional(ContractKey.nulls, (key) => converter.choice(key, MappingConverterNulls._byText));
    final scope = converter.optional(ContractKey.scope, (key) => converter.choice(key, MappingConverterScope._byText));
    if (!converter.has(ContractKey.toTarget) && !converter.has(ContractKey.toSource)) {
      converter.fault(converter.pointer, 'has neither ${ContractKey.toTarget} nor ${ContractKey.toSource}');
    }

    if (converter.hasFaults) {
      return null;
    }

    return MappingConverter(
      toTarget: toTarget,
      toSource: toSource,
      nulls: nulls ?? MappingConverterNulls.skip,
      scope: scope,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MappingConverter &&
      (other.toTarget, other.toSource, other.nulls, other.scope) == (toTarget, toSource, nulls, scope);

  @override
  int get hashCode => Object.hash(toTarget, toSource, nulls, scope);

  @override
  String toString() => '{toTarget: $toTarget, toSource: $toSource, nulls: ${nulls.name}, scope: ${scope?.name}}';
}

/// What the mapper does with null around a converter (M3.9).
enum MappingConverterNulls {
  /// `pass`: the mapper calls the converter with null too.
  pass,

  /// `skip`: null passes on as null, without a call to the converter; the default.
  skip;

  /// Each policy by its text in the contract.
  static const _byText = {ContractValue.pass: pass, ContractValue.skip: skip};
}

/// Whether a converter takes a collection as a whole or element by element (M3.9).
enum MappingConverterScope {
  /// `whole`: the mapper calls the converter once, with the whole value.
  whole,

  /// `element`: the mapper calls the converter for each element of a list or a set, and for each value of a map.
  element;

  /// Each scope by its text in the contract.
  static const _byText = {ContractValue.whole: whole, ContractValue.element: element};
}

/// What mapping to a set or a map does with a duplicate element or key (M4.5).
///
/// Building the target collection must never drop a duplicate or overwrite a key silently; this policy decides.
enum MappingDuplicatePolicy {
  /// `reject`: the mapping fails; the default.
  reject,

  /// `keepFirst`: the first element or entry is kept and later duplicates are dropped.
  keepFirst;

  /// Each policy by its text in the contract.
  static const _byText = {ContractValue.reject: reject, ContractValue.keepFirst: keepFirst};
}
