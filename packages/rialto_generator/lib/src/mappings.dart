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

import 'contract_fault.dart';
import 'contract_terms.dart';
import 'declaration_reader.dart';
import 'json_object.dart';
import 'json_pointer.dart';
import 'json_values.dart';

/// One entry of the contract's `mappings`, read as a [Mapping], or as a [MalformedMapping] when the entry does not
/// have the form the specification gives it.
///
/// Reading checks the form of every key it reads, and which keys of a property mapping go together, such as
/// `presence`, which goes with nothing else (M3.11). It does not check what needs the rest of the contract or the
/// sources, such as whether each key, `source` and `ignore` names a property of its side, or whether the entry covers
/// every required property (M2.8): the `rialto` command line has validated that before a generator runs.
sealed class MappingDeclaration {
  /// The entry exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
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
    malformed: (faults) => MalformedMapping(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// How the values of two representations, a source and a target, correspond, in one direction or in both.
///
/// The names [source] and [target] fix the sides, not the flow of values: a key of [properties] names a property of
/// the target, and the [PropertyMapping.source] of its entry a path on the source side, whatever the [direction]
/// (M2.8). With `colour: {source: hue}`, a [MappingDirection.toTarget] mapping copies `hue` to `colour`, a
/// [MappingDirection.toSource] mapping copies `colour` to `hue`, and a [MappingDirection.both] mapping does both.
///
/// Within one entry, a property of the input that is not ignored corresponds to the property with the same name on
/// the other side without an entry of its own (M2.8). Names never match across entries, and equal names never make
/// two enum members correspond (M3.5).
final class Mapping extends MappingDeclaration {
  /// The source side: a contract type or shape by its name, or a schema of an external source by its reference, such
  /// as `api#/components/schemas/Shipment`.
  final String source;

  /// The target side: a contract type or shape by its name, or a schema of an external source by its reference.
  final String target;

  /// Which way the values go; each direction resolves its own coverage (M2.4).
  final MappingDirection direction;

  /// The mapping of each property that needs more than a match by name, by the name of the property; empty when the
  /// entry declares none.
  ///
  /// A key names a property of the [target], with two exceptions (M2.8): with `custom: true` in a `toSource` or `both`
  /// entry it may name a property that only the source has, and with `version: stored` it names a property of the
  /// external side. A key may also be a path `<p>.<q>` into a child of the target (M2.10).
  final Map<String, PropertyMapping> properties;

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
    final source = mapping.string(ContractKey.source, TextForm.typeRef);
    final target = mapping.string(ContractKey.target, TextForm.typeRef);
    final direction = mapping.choice(ContractKey.direction, MappingDirection._byText);
    final properties = mapping.optional(ContractKey.properties, (_) => _properties(mapping));
    final ignore = mapping.optional(ContractKey.ignore, (key) => mapping.strings(key, TextForm.propertyPath));
    final variants = mapping.optional(
      ContractKey.variants,
      (key) => mapping.stringMap(key: key, values: TextForm.text),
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

  /// Reads the property mappings, each by a property name or by a path of two names into a child (M2.10).
  static Map<String, PropertyMapping>? _properties(DeclarationReader mapping) => mapping.each(
    key: ContractKey.properties,
    read: (entries, name) => entries.nested(name, (property) => PropertyMapping._read(property, name)),
    names: TextForm.mappingKey,
  );
}

/// An entry of `mappings` that does not have the form the specification gives it, with every fault found in it.
///
/// An entry is malformed as a whole as soon as one of its keys or property mappings is faulty. Report its [faults]
/// and do not generate from it.
final class MalformedMapping extends MappingDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedMapping({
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
/// [DuplicatePolicy.reject] (M4.5).
///
/// Reading checks which keys go together: a path key needs a `source`, `custom` does not go with `source`,
/// `version: stored` goes with none of `source`, `custom` and `converter`, and `presence` goes with nothing else.
final class PropertyMapping {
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
    ContractKey.nullAs,
    ContractKey.onDuplicate,
    ContractKey.version,
  ];

  /// The entry exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
  final JsonObject json;

  /// The path on the source side that corresponds to the property, whatever the direction (M2.8), or null when the
  /// entry declares none.
  final MappingSource? source;

  /// The authored converters and their null and scope policies (M3.7, M3.9), or null when the entry declares none.
  final Converter? converter;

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

  /// For a collection, whether null becomes an empty collection (`nullAs: empty`, M4.3); false when the entry does not
  /// say, and null and empty then stay distinct.
  final bool nullAsEmpty;

  /// For a set or a map, what a duplicate element or key does (M4.5); [DuplicatePolicy.reject] when the entry does not
  /// say.
  final DuplicatePolicy onDuplicate;

  const PropertyMapping({
    required this.json,
    this.source,
    this.converter,
    this.custom = false,
    this.storedVersion = false,
    this.presence,
    this.members = const {},
    this.fallback,
    this.keepUnknown = false,
    this.nullAsEmpty = false,
    this.onDuplicate = DuplicatePolicy.reject,
  });

  /// Reads the mapping of the property [name], or of the path [name] into a child.
  static PropertyMapping? _read(DeclarationReader property, String name) {
    final source = property.optional(ContractKey.source, (_) => MappingSource._read(property));
    final converter = property.optional(ContractKey.converter, (key) => property.nested(key, Converter._read));
    final custom = property.optional(ContractKey.custom, property.flag);
    final storedVersion = property.optional(ContractKey.version, (key) => property.constant(key, ContractValue.stored));
    final presence = property.optional(ContractKey.presence, (key) => property.string(key, TextForm.memberName));
    final members = property.optional(
      ContractKey.members,
      (key) => property.stringMap(key: key, values: TextForm.text),
    );
    final fallback = property.optional(ContractKey.fallback, (key) => property.string(key, TextForm.text));
    final keepUnknown = property.optional(ContractKey.unknown, (key) => property.constant(key, ContractValue.keep));
    final nullAsEmpty = property.optional(ContractKey.nullAs, (key) => property.constant(key, ContractValue.empty));
    final onDuplicate = property.optional(
      ContractKey.onDuplicate,
      (key) => property.choice(key, DuplicatePolicy._byText),
    );
    _checkKeys(property, name);
    if (property.hasFaults) {
      return null;
    }

    return PropertyMapping(
      json: property.json,
      source: source,
      converter: converter,
      custom: custom ?? false,
      storedVersion: storedVersion ?? false,
      presence: presence,
      members: members ?? const {},
      fallback: fallback,
      keepUnknown: keepUnknown ?? false,
      nullAsEmpty: nullAsEmpty ?? false,
      onDuplicate: onDuplicate ?? DuplicatePolicy.reject,
    );
  }

  /// Records a fault for each key that does not go with the others.
  ///
  /// A path key needs a `source` (M2.10). `custom` supplies the value instead of a `source`, though it may still have a
  /// `converter`. `version: stored` goes with none of `source`, `custom` and `converter` (M2.8), and `presence` goes
  /// with nothing else (M3.11). The last two follow the JSON Schema of the contract format.
  static void _checkKeys(DeclarationReader property, String name) {
    if (name.contains('.')) {
      property.require(ContractKey.source, 'has no ${ContractKey.source}, which a path needs');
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
      return switch (property.string(ContractKey.source, TextForm.propertyPath)) {
        final path? => PathSource(path),
        null => null,
      };
    }

    if (source is Map) {
      return property.nested(ContractKey.source, FormSource._read);
    }

    return property.fault(
      property.at(ContractKey.source),
      'is no path, nor {${ContractKey.identity}, ${ContractKey.command}}',
    );
  }
}

/// One path on the source side, such as `deliveryNote` or `destination.city`.
final class PathSource extends MappingSource {
  /// The dotted path, which starts with a property of the source.
  final String path;

  const PathSource(this.path);

  @override
  bool operator ==(Object other) => other is PathSource && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => path;
}

/// The source of a property that the caller may send either as an existing entity or as a new one
/// (`as: [identity, command]`, L1.7), written `source: {identity: <path>, command: <path>}`.
final class FormSource extends MappingSource {
  /// The path of the form that sends the identity of an existing entity.
  final String identity;

  /// The path of the form that sends a command that creates a new entity.
  final String command;

  const FormSource(
    this.identity,
    this.command,
  );

  static FormSource? _read(DeclarationReader source) {
    final identity = source.string(ContractKey.identity, TextForm.propertyPath);
    final command = source.string(ContractKey.command, TextForm.propertyPath);
    if (source.hasFaults) {
      return null;
    }

    return FormSource(identity!, command!);
  }

  @override
  bool operator ==(Object other) => other is FormSource && (other.identity, other.command) == (identity, command);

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
final class Converter {
  /// The name of the converter toward the target, or null when it declares none.
  final String? toTarget;

  /// The name of the converter toward the source, or null when it declares none.
  final String? toSource;

  /// What the mapper does with null (M3.9); [ConverterNulls.skip] when the converter does not say.
  final ConverterNulls nulls;

  /// Whether the converter takes a collection as a whole or element by element (M3.9), or null when the converter
  /// does not say.
  ///
  /// Null does not mean [ConverterScope.whole]. The default depends on the type that is mapped:
  /// [ConverterScope.element] for a list, a set or a map, and [ConverterScope.whole] for any other value. That type
  /// may belong to an external schema, which this library does not read, so the generator resolves the default.
  final ConverterScope? scope;

  const Converter({
    this.toTarget,
    this.toSource,
    this.nulls = ConverterNulls.skip,
    this.scope,
  });

  static Converter? _read(DeclarationReader converter) {
    final toTarget = converter.optional(ContractKey.toTarget, (key) => converter.string(key, TextForm.text));
    final toSource = converter.optional(ContractKey.toSource, (key) => converter.string(key, TextForm.text));
    final nulls = converter.optional(ContractKey.nulls, (key) => converter.choice(key, ConverterNulls._byText));
    final scope = converter.optional(ContractKey.scope, (key) => converter.choice(key, ConverterScope._byText));
    if (!converter.has(ContractKey.toTarget) && !converter.has(ContractKey.toSource)) {
      converter.fault(converter.pointer, 'has neither ${ContractKey.toTarget} nor ${ContractKey.toSource}');
    }

    if (converter.hasFaults) {
      return null;
    }

    return Converter(toTarget: toTarget, toSource: toSource, nulls: nulls ?? ConverterNulls.skip, scope: scope);
  }

  @override
  bool operator ==(Object other) =>
      other is Converter &&
      (other.toTarget, other.toSource, other.nulls, other.scope) == (toTarget, toSource, nulls, scope);

  @override
  int get hashCode => Object.hash(toTarget, toSource, nulls, scope);

  @override
  String toString() => '{toTarget: $toTarget, toSource: $toSource, nulls: ${nulls.name}, scope: ${scope?.name}}';
}

/// What the mapper does with null around a converter (M3.9).
enum ConverterNulls {
  /// `pass`: the mapper calls the converter with null too.
  pass,

  /// `skip`: null passes on as null, without a call to the converter; the default.
  skip;

  /// Each policy by its text in the contract.
  static const _byText = {ContractValue.pass: pass, ContractValue.skip: skip};
}

/// Whether a converter takes a collection as a whole or element by element (M3.9).
enum ConverterScope {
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
enum DuplicatePolicy {
  /// `reject`: the mapping fails; the default.
  reject,

  /// `keepFirst`: the first element or entry is kept and later duplicates are dropped.
  keepFirst;

  /// Each policy by its text in the contract.
  static const _byText = {ContractValue.reject: reject, ContractValue.keepFirst: keepFirst};
}
