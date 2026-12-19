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

import 'property_constraints.dart';
import '../contract/contract_fault.dart';
import '../contract/contract_terms.dart';
import '../contract/declaration_reader.dart';
import '../json/json_object.dart';
import '../json/json_pointer.dart';
import '../json/json_values.dart';

/// One entry in the contract's `shapes` section.
///
/// The reader returns a [Shape] or a [ShapeDeclarationMalformed]. It checks which keys can appear together
/// on a shape property and requires a strategy for update commands. The CLI checks that the source type
/// declares each selected property.
sealed class ShapeDeclaration {
  /// The original object, including untyped keys. If the reader received a non-object entry,
  /// this is an empty object and the malformed declaration reports the fault.
  final JsonObject json;

  const ShapeDeclaration({required this.json});

  /// Reads [value] as the shape called [name] in the contract's `shapes`.
  ///
  /// The name only serves to locate faults. `Contract.shapes` calls this for every entry, so a generator rarely needs
  /// to.
  factory ShapeDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: JsonPointer.root.child(ContractKey.shapes).child(name),
    value: value,
    read: Shape._read,
    malformed: (faults) => ShapeDeclarationMalformed(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// A selection of the properties of a type, its source, that a request or a response carries, with for each property
/// the role that says who supplies its value.
///
/// A shape describes data only; it does not perform an operation, and a shape is generated only when the contract
/// declares it (D4.1). One property can have a different role in each shape that selects it.
///
/// A shape repeats no property types. [properties] holds the shape's own entries (role, form, narrower constraints);
/// the type and the other declarations of each property are those of the source, which `ContractTypes.propertiesOf`
/// gives for a shape.
final class Shape extends ShapeDeclaration {
  /// The name of the type the shape selects its properties from.
  final String source;

  /// The shape's entry for each property of [source] it selects, by name: the role, and any constraint it narrows.
  final Map<String, ShapeProperty> properties;

  /// Whether each property may be absent, as in a partial update (D4.5); false when the contract does not say.
  ///
  /// A partial shape keeps absent, null and a value apart, and applies no creation defaults to an absent property.
  final bool partial;

  /// For a command shape, whether it creates or updates (lifecycle profile), or null for any other shape.
  final ShapeCommand? command;

  /// For `command: update`, how the update applies (lifecycle profile); null for any other shape.
  ///
  /// An update shape must declare it and no other shape may, so it is set exactly when [command] is
  /// [ShapeCommand.update].
  final ShapeUpdateStrategy? strategy;

  /// What the shape means, in CommonMark (K3), or null when it has no description.
  final String? description;

  const Shape({
    required super.json,
    required this.source,
    required this.properties,
    this.partial = false,
    this.command,
    this.strategy,
    this.description,
  });

  static Shape? _read(DeclarationReader shape) {
    final source = shape.string(ContractKey.source, ContractTextForm.typeName);
    final properties = shape.objects(
      key: ContractKey.properties,
      read: ShapeProperty._read,
      names: ContractTextForm.memberName,
    );
    final partial = shape.optional(ContractKey.partial, shape.boolean);
    final command = shape.optional(ContractKey.command, (key) => shape.choice(key, ShapeCommand._byText));
    final strategy = shape.optional(ContractKey.strategy, (key) => shape.choice(key, ShapeUpdateStrategy._byText));
    if (command == ShapeCommand.update) {
      shape.require(
        ContractKey.strategy,
        'has no ${ContractKey.strategy}, which ${ContractKey.command}: ${ContractValue.update} needs',
      );
    } else {
      shape.disallow(ContractKey.strategy, 'is only for ${ContractKey.command}: ${ContractValue.update}');
    }

    final description = shape.optional(ContractKey.description, shape.string);
    if (shape.hasFaults) {
      return null;
    }

    return Shape(
      json: shape.json,
      source: source!,
      properties: properties!,
      partial: partial ?? false,
      command: command,
      strategy: strategy,
      description: description,
    );
  }
}

/// A shape that does not have the form the specification gives it, with every fault found in it.
///
/// A shape is malformed as a whole as soon as one of its keys or properties is faulty. Report its [faults] and do not
/// generate from it.
final class ShapeDeclarationMalformed extends ShapeDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const ShapeDeclarationMalformed({
    required super.json,
    required this.faults,
  });
}

/// The entry of a shape for one property it selects: the role that says who supplies the value, and what that role
/// needs.
///
/// Which keys are allowed depends on the role, and reading checks that: `provider` belongs to `role: application`,
/// which needs one, `via` to `role: actor`, and `as` and `shape` to `role: caller`.
final class ShapeProperty {
  /// The entry exactly as written in the contract, including the keys this model does not read, such as `x-`
  /// extensions.
  final JsonObject json;

  /// Who supplies the value of the property in this shape.
  final ShapeRole role;

  /// For `role: application`, the name of the authored value provider that supplies the value (D4.6); null for any
  /// other role.
  final String? provider;

  /// For `role: actor`, the name of the authored code that turns the verified principal into the value (auth profile,
  /// S4.6), or null when it declares none.
  final String? via;

  /// The forms in which the caller may send the property (`as`): [ShapeCallerForm.value] alone when the entry does not
  /// declare `as`.
  ///
  /// It only means something for `role: caller`, since only the caller's value is part of the request; a property
  /// with any other role also reads as `[value]` here, so check [role] first. It holds either one form, or both
  /// [ShapeCallerForm.identity] and [ShapeCallerForm.command] when the caller may send either an existing entity or a new one.
  final List<ShapeCallerForm> sentAs;

  /// The command shape of the owned child, for a property the caller may send as a command; null otherwise.
  ///
  /// It is required with `as: command`, optional when [sentAs] holds both identity and command, and not allowed with
  /// any other form.
  final String? shape;

  /// The constraints this shape adds for the property (D3.5); [PropertyConstraints.none] when it adds none.
  ///
  /// They hold on top of those of the source property, which are not repeated here.
  final PropertyConstraints constraints;

  const ShapeProperty({
    required this.json,
    required this.role,
    this.provider,
    this.via,
    this.sentAs = const [ShapeCallerForm.value],
    this.shape,
    this.constraints = PropertyConstraints.none,
  });

  static ShapeProperty? _read(DeclarationReader property) {
    final role = property.choice(ContractKey.role, ShapeRole._byText);
    final provider = property.optional(ContractKey.provider, (key) => property.string(key, ContractTextForm.text));
    final via = property.optional(ContractKey.via, (key) => property.string(key, ContractTextForm.text));
    final sentAs = property.optional(ContractKey.as, (_) => _sentAs(property));
    final shape = property.optional(ContractKey.shape, (key) => property.string(key, ContractTextForm.typeName));
    final constraints = readConstraints(property);
    if (role != null) {
      _checkRole(property, role);
    }

    // Without `as`, a caller sends the property as its value.
    final forms = property.has(ContractKey.as) ? sentAs : const [ShapeCallerForm.value];
    if (role == ShapeRole.caller && forms != null) {
      _checkShape(property, forms);
    }

    if (property.hasFaults) {
      return null;
    }

    return ShapeProperty(
      json: property.json,
      role: role!,
      provider: provider,
      via: via,
      sentAs: sentAs ?? const [ShapeCallerForm.value],
      shape: shape,
      constraints: constraints,
    );
  }

  /// Reads `as` in either of its forms: one form, or a list of both [ShapeCallerForm.identity] and [ShapeCallerForm.command].
  static List<ShapeCallerForm>? _sentAs(DeclarationReader property) {
    final forms = property.json[ContractKey.as];
    if (forms is String) {
      return switch (property.choice(ContractKey.as, ShapeCallerForm._byText)) {
        final form? => List.unmodifiable([form]),
        null => null,
      };
    }

    // A list holds both forms: since no form may appear twice, it must hold two.
    // A list with fewer is a fault of its own, and is not read as the one form it holds.
    if (forms is List) {
      property.atLeast(ContractKey.as, 2);
      final read = property.choices(ContractKey.as, ShapeCallerForm._listedByText);
      return forms.length < 2 ? null : read;
    }

    return property.fault(property.at(ContractKey.as), 'is no form, nor a list of forms');
  }

  /// Records a fault for each key that does not go with [role], and for a missing `provider`.
  ///
  /// A `provider` belongs to `role: application`, which needs one (D4.6), and a `via` to `role: actor` (S4.6). `as`
  /// and `shape` belong to `role: caller`, because only the caller's value is part of the request (L1.2).
  static void _checkRole(DeclarationReader property, ShapeRole role) {
    if (role == ShapeRole.application) {
      property.require(
        ContractKey.provider,
        'has no ${ContractKey.provider}, which ${ContractKey.role}: ${ContractValue.application} needs',
      );
    } else {
      property.disallow(ContractKey.provider, 'is only for ${ContractKey.role}: ${ContractValue.application}');
    }

    if (role != ShapeRole.actor) {
      property.disallow(ContractKey.via, 'is only for ${ContractKey.role}: ${ContractValue.actor}');
    }

    if (role != ShapeRole.caller) {
      property.disallow(ContractKey.as, 'is only for ${ContractKey.role}: ${ContractValue.caller}');
      property.disallow(ContractKey.shape, 'is only for ${ContractKey.role}: ${ContractValue.caller}');
    }
  }

  /// Records a fault when `shape` does not go with the forms [sentAs]: `as: command` needs it, a list of both forms
  /// may have it, and any other form may not.
  static void _checkShape(DeclarationReader property, List<ShapeCallerForm> sentAs) {
    if (sentAs.length != 1) {
      return;
    }

    if (sentAs.single == ShapeCallerForm.command) {
      property.require(
        ContractKey.shape,
        'has no ${ContractKey.shape}, which ${ContractKey.as}: ${ContractValue.command} needs',
      );
    } else {
      property.disallow(ContractKey.shape, 'is only for ${ContractKey.as}: ${ContractValue.command}');
    }
  }
}

/// Who supplies the value of a property in a shape.
enum ShapeRole {
  /// The caller sends the value in the request.
  caller,

  /// An authored value provider supplies the value (D4.6).
  application,

  /// Storage generates the value, such as a database sequence.
  storage,

  /// The application sets the value, never the caller, even when the request holds it (D4.8).
  derived,

  /// The value comes from the authenticated principal (auth profile).
  actor;

  /// Each role by its text in the contract.
  static const _byText = {
    ContractValue.caller: caller,
    ContractValue.application: application,
    ContractValue.storage: storage,
    ContractValue.derived: derived,
    ContractValue.actor: actor,
  };
}

/// What a command shape does (lifecycle profile).
enum ShapeCommand {
  /// `create`: the shape creates a new value; it must cover each required property of its source (D4.2).
  create,

  /// `update`: the shape changes an existing value, as its [ShapeUpdateStrategy] says.
  update;

  /// Each command by its text in the contract.
  static const _byText = {ContractValue.create: create, ContractValue.update: update};
}

/// How an update applies its shape to the stored value (lifecycle profile).
enum ShapeUpdateStrategy {
  /// `merge-patch`: a property the request leaves out keeps its stored value.
  mergePatch,

  /// `replace`: the request replaces the whole value.
  replace;

  /// Each strategy by its text in the contract.
  static const _byText = {ContractValue.mergePatch: mergePatch, ContractValue.replace: replace};
}

/// A form in which the caller sends a property of a command shape (lifecycle profile, L1.2).
enum ShapeCallerForm {
  /// `value`: the value itself; the form when the shape declares none.
  value,

  /// `identity`: the identity of an existing entity.
  identity,

  /// `command`: a command that creates a new owned child, in the form of the property's [ShapeProperty.shape].
  command;

  /// Each form by its text in the contract.
  static const _byText = {ContractValue.value: value, ContractValue.identity: identity, ContractValue.command: command};

  /// The forms a list of forms may hold, by their text in the contract: `value` is never part of a list.
  static const _listedByText = {ContractValue.identity: identity, ContractValue.command: command};
}
