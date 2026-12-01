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

/// A shape of the contract's `shapes`, read in the form the specification gives it; a [MalformedShape] when it is
/// not in that form.
///
/// Reading checks that each required key is there, that each key holds the JSON type the specification gives it,
/// and that each value is one the specification names; the `rialto` command line validates the rest.
sealed class ShapeDeclaration {
  /// The shape as written, with the keys the model does not read.
  final JsonObject json;

  const ShapeDeclaration({required this.json});

  /// The shape [name] of a contract's `shapes`, as [value] holds it.
  factory ShapeDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: '/${Key.shapes}/${pointerSegment(name)}',
    value: value,
    read: Shape._read,
    malformed: (faults) => MalformedShape(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// The properties of a type, its source, that a request or a response carries, each with its role.
final class Shape extends ShapeDeclaration {
  /// The type it takes its properties from.
  final String source;

  /// Per property of [source] it selects, its role and any constraint it tightens.
  final Map<String, ShapeProperty> properties;

  /// Whether every property is optional, as in a patch.
  final bool partial;

  const Shape({
    required super.json,
    required this.source,
    required this.properties,
    this.partial = false,
  });

  static Shape? _read(DeclarationReader shape) {
    final source = shape.string(Key.source);
    final properties = shape.objects(Key.properties, ShapeProperty._read);
    final partial = shape.optional(Key.partial, shape.boolean);
    if (shape.hasFaults) {
      return null;
    }

    return Shape(json: shape.json, source: source!, properties: properties!, partial: partial ?? false);
  }
}

/// A shape that is not in the form the specification gives it: every fault, with where it is and why.
final class MalformedShape extends ShapeDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedShape({
    required super.json,
    required this.faults,
  });
}

/// A property a shape selects, with the role that says who gives its value.
final class ShapeProperty {
  /// The entry as written, with the keys the model does not read, such as `provider` or a constraint.
  final JsonObject json;
  final ShapeRole role;

  const ShapeProperty(
    this.json,
    this.role,
  );

  static ShapeProperty? _read(DeclarationReader property) => switch (property.choice(Key.role, ShapeRole._byText)) {
    null => null,
    final role => ShapeProperty(property.json, role),
  };
}

/// Who gives the value of a property of a shape.
enum ShapeRole {
  caller,
  application,
  storage,
  derived,
  actor;

  /// Each role by its text in the contract.
  static const _byText = {
    Value.caller: caller,
    Value.application: application,
    Value.storage: storage,
    Value.derived: derived,
    Value.actor: actor,
  };
}
