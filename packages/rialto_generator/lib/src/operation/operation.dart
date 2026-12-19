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
import '../contract/reference.dart';
import '../domain/type_expression.dart';

/// One entry in the contract's `operations` section.
///
/// The reader returns an [Operation] or an [OperationDeclarationMalformed]. It reads `rest`, `input`,
/// `output` with `maxItems`, `parameters`, `subject`, `transition`, `errors`, `emits` and `handler`. Other keys
/// such as `lifecycle` and `list` remain available in [json]. The CLI checks that references resolve and
/// parameters bind to input properties.
sealed class OperationDeclaration {
  /// The original object, including untyped keys. If the reader received a non-object entry,
  /// this is an empty object and the malformed declaration reports the fault.
  final JsonObject json;

  const OperationDeclaration({required this.json});

  /// Reads [value] as the operation called [name] in the contract's `operations`.
  ///
  /// The name only serves to locate faults. `Contract.operations` calls this for every entry, so a generator rarely
  /// needs to.
  factory OperationDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: JsonPointer.root.child(ContractKey.operations).child(name),
    value: value,
    read: Operation._read,
    malformed: (faults) => OperationDeclarationMalformed(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// An operation: what it takes and gives, the entity it addresses, and the transition it performs.
///
/// Every key is optional, so each reads as null, empty or false when the operation does not declare it.
final class Operation extends OperationDeclaration {
  /// The element of each source that the operation is, by the name of the source, such as
  /// `{api: api#/paths/~1things/get}`; empty when it declares none.
  ///
  /// The contract may write a single reference instead of a map; it then reads as a map with the one source that the
  /// reference names.
  final Map<String, String> rest;

  /// The name of the type or shape of the request body, or null when the operation takes none.
  final String? input;

  /// What the response holds, or null when the operation gives nothing.
  final OperationOutput? output;

  /// The property path of the input that each parameter binds to, by the name of the parameter; empty when it
  /// declares none.
  final Map<String, String> parameters;

  /// The entity the operation addresses (R1.7, R1.8), or null when it declares none.
  final OperationSubject? subject;

  /// The lifecycle transition the operation performs (L5.6), or null when it performs none.
  final OperationTransition? transition;

  /// The codes of the errors the operation can respond with; empty when it declares none.
  final List<String> errors;

  /// The names of the events the operation can emit; empty when it declares none.
  final List<String> emits;

  /// Whether the handler is authored (`handler: authored`) rather than generated; false when the operation does not
  /// say.
  final bool authoredHandler;

  const Operation({
    required super.json,
    this.rest = const {},
    this.input,
    this.output,
    this.parameters = const {},
    this.subject,
    this.transition,
    this.errors = const [],
    this.emits = const [],
    this.authoredHandler = false,
  });

  /// Reads every key the model knows. Each is optional, so this never needs to give null itself: a faulty key records
  /// its fault, and [readDeclaration] then gives the operation as malformed.
  static Operation _read(DeclarationReader operation) => Operation(
    json: operation.json,
    rest: operation.optional(ContractKey.rest, (_) => _rest(operation)) ?? const {},
    input: operation.optional(ContractKey.input, (key) => operation.string(key, ContractTextForm.typeName)),
    output: OperationOutput._read(operation),
    parameters: operation.optional(ContractKey.parameters, (_) => _parameters(operation)) ?? const {},
    subject: operation.optional(ContractKey.subject, (_) => OperationSubject._read(operation)),
    transition: operation.optional(ContractKey.transition, (_) => OperationTransition._read(operation)),
    errors:
        operation.optional(ContractKey.errors, (key) => operation.strings(key, ContractTextForm.codeName)) ?? const [],
    emits: operation.optional(ContractKey.emits, (_) => _emits(operation)) ?? const [],
    authoredHandler:
        operation.optional(ContractKey.handler, (key) => operation.constant(key, ContractValue.authored)) ?? false,
  );

  /// Reads `rest` as one reference per source; a single reference becomes the reference of the source it names.
  static Map<String, String>? _rest(DeclarationReader operation) {
    final rest = operation.json[ContractKey.rest];
    if (rest is String) {
      return _single(operation.string(ContractKey.rest, ContractTextForm.externalRef));
    }

    if (rest is Map) {
      operation.atLeast(ContractKey.rest, 1);
      return operation.stringMap(
        key: ContractKey.rest,
        names: ContractTextForm.sourceName,
        values: ContractTextForm.externalRef,
      );
    }

    return operation.fault(operation.at(ContractKey.rest), 'is no reference, nor one per source');
  }

  /// The single [reference] as a map with the source it names.
  static Map<String, String>? _single(String? reference) {
    if (reference == null) {
      return null;
    }

    // A reference that has its form always parses.
    return Map.unmodifiable({parseReference(reference)!.source: reference});
  }

  /// Reads the property path each parameter binds to; there must be at least one parameter.
  static Map<String, String>? _parameters(DeclarationReader operation) {
    operation.atLeast(ContractKey.parameters, 1);
    return operation.stringMap(
      key: ContractKey.parameters,
      names: ContractTextForm.text,
      values: ContractTextForm.propertyPath,
    );
  }

  /// Reads the events the operation can emit; there must be at least one.
  static List<String>? _emits(DeclarationReader operation) {
    operation.atLeast(ContractKey.emits, 1);
    return operation.strings(ContractKey.emits, ContractTextForm.typeName);
  }
}

/// An operation that does not have the form the specification gives it, with every fault found in it.
///
/// An operation is malformed as a whole as soon as one of its keys is faulty. Report its [faults] and do not
/// generate from it.
final class OperationDeclarationMalformed extends OperationDeclaration with DeclarationMalformed {
  @override
  final List<ContractFault> faults;

  const OperationDeclarationMalformed({
    required super.json,
    required this.faults,
  });
}

/// What the response of an operation holds: one type or shape ([OperationOutputType]), or a bare, unpaged list of them
/// ([OperationOutputList], R2.7).
sealed class OperationOutput {
  const OperationOutput();

  /// Reads the output of [operation], or gives null when it has none.
  ///
  /// `maxItems` belongs to an output `list<T>`: it is a fault with any other output and without one. Its own form is
  /// checked whatever the output is, so both faults are reported.
  static OperationOutput? _read(DeclarationReader operation) {
    final text = operation.optional(ContractKey.output, operation.string);
    final type = text == null ? null : TypeExpression.parse(text);
    final output = text == null ? null : _output(operation: operation, text: text, type: type);
    final maxItems = operation.optional(ContractKey.maxItems, (key) => operation.integer(key, 1));
    // A list that is not a valid output, such as `list<string>`, is a fault of the output only, not of maxItems.
    if (operation.has(ContractKey.maxItems) && type is! TypeExpressionList) {
      operation.fault(operation.at(ContractKey.maxItems), 'is only for an output list<T>');
    }

    if (output is OperationOutputList) {
      return OperationOutputList(output.element, maxItems: maxItems);
    }

    return output;
  }

  /// The output [text] of [operation], already parsed as [type].
  static OperationOutput? _output({
    required DeclarationReader operation,
    required String text,
    required TypeExpression? type,
  }) {
    if (type is TypeExpressionNamed) {
      return OperationOutputType(type.name);
    }

    if (type case TypeExpressionList(element: TypeExpressionNamed(:final name), nullableElements: false)) {
      return OperationOutputList(name);
    }

    return operation.fault(operation.at(ContractKey.output), 'is no type, shape or list<T>: $text');
  }
}

/// A response that holds one value of a type or shape.
final class OperationOutputType extends OperationOutput {
  /// The name of the type or shape.
  final String type;

  const OperationOutputType(this.type);

  @override
  bool operator ==(Object other) => other is OperationOutputType && other.type == type;

  @override
  int get hashCode => type.hashCode;

  @override
  String toString() => type;
}

/// A response that is a bare, unpaged array of values of one type or shape, `output: list<T>` (R2.7).
///
/// The element is never nullable: `list<T?>` is not a valid output.
final class OperationOutputList extends OperationOutput {
  /// The name of the type or shape of each element.
  final String element;

  /// The most elements the response holds, or null when the operation declares none.
  ///
  /// The `rialto` command line requires it for an output `list<T>`, so in a validated contract it is always set.
  final int? maxItems;

  const OperationOutputList(
    this.element, {
    this.maxItems,
  });

  @override
  bool operator ==(Object other) =>
      other is OperationOutputList && (other.element, other.maxItems) == (element, maxItems);

  @override
  int get hashCode => Object.hash(element, maxItems);

  @override
  String toString() => '${ContractCollection.list}<$element>';
}

/// The entity an operation addresses: written as the name of its type (R1.7), or as `{type, by: actor}` for the
/// entity of the verified principal (R1.8).
final class OperationSubject {
  /// The name of the entity type.
  final String type;

  /// Whether the identity of the subject comes from the verified principal (`by: actor`) rather than from the
  /// request.
  final bool byActor;

  const OperationSubject(
    this.type, {
    this.byActor = false,
  });

  static OperationSubject? _read(DeclarationReader operation) {
    final subject = operation.json[ContractKey.subject];
    if (subject is String) {
      return switch (operation.string(ContractKey.subject, ContractTextForm.typeName)) {
        final type? => OperationSubject(type),
        null => null,
      };
    }

    if (subject is Map) {
      return operation.nested(ContractKey.subject, _byActor);
    }

    return operation.fault(
      operation.at(ContractKey.subject),
      'is no type, nor {${ContractKey.type}, ${ContractKey.by}}',
    );
  }

  static OperationSubject? _byActor(DeclarationReader subject) {
    final type = subject.string(ContractKey.type, ContractTextForm.typeName);
    subject.constant(ContractKey.by, ContractValue.actor);
    if (subject.hasFaults) {
      return null;
    }

    return OperationSubject(type!, byActor: true);
  }

  @override
  bool operator ==(Object other) => other is OperationSubject && (other.type, other.byActor) == (type, byActor);

  @override
  int get hashCode => Object.hash(type, byActor);

  @override
  String toString() => byActor ? '$type by actor' : type;
}

/// The lifecycle transition an operation performs (L5.6): one rule ([OperationTransitionRule]), or the rule that a value in the
/// request body selects ([OperationTransitionSelect]).
sealed class OperationTransition {
  const OperationTransition();

  static OperationTransition? _read(DeclarationReader operation) {
    final transition = operation.json[ContractKey.transition];
    if (transition is String) {
      return OperationTransitionRule._read(operation, ContractKey.transition);
    }

    if (transition is Map) {
      return operation.nested(ContractKey.transition, OperationTransitionSelect._read);
    }

    return operation.fault(
      operation.at(ContractKey.transition),
      'is no <Type>.<rule>, nor {${ContractKey.select}, ${ContractKey.rules}}',
    );
  }
}

/// One rule of the lifecycle of a type, written as `<Type>.<rule>`, such as `Thing.close`.
final class OperationTransitionRule extends OperationTransition {
  /// The name of the type whose lifecycle declares the rule, such as `Thing`.
  final String type;

  /// The name of the rule, such as `close`.
  final String rule;

  const OperationTransitionRule(
    this.type,
    this.rule,
  );

  /// Reads the rule under [key] of [owner].
  static OperationTransitionRule? _read(DeclarationReader owner, ContractKey key) {
    final text = owner.string(key, ContractTextForm.rule);
    if (text == null) {
      return null;
    }

    // A rule that has its form holds exactly one dot.
    final dot = text.indexOf('.');
    return OperationTransitionRule(text.substring(0, dot), text.substring(dot + 1));
  }

  @override
  bool operator ==(Object other) => other is OperationTransitionRule && (other.type, other.rule) == (type, rule);

  @override
  int get hashCode => Object.hash(type, rule);

  @override
  String toString() => '$type.$rule';
}

/// A transition chosen by the request: the value at [select] in the request body names the rule to perform.
final class OperationTransitionSelect extends OperationTransition {
  /// The JSON Pointer of the value in the request body, such as `/action`.
  final String select;

  /// The rule each value at [select] performs, by that value; at least one.
  final Map<String, OperationTransitionRule> rules;

  const OperationTransitionSelect(
    this.select,
    this.rules,
  );

  static OperationTransitionSelect? _read(DeclarationReader transition) {
    final select = transition.string(ContractKey.select, ContractTextForm.pointer);
    final rules = transition.each(
      key: ContractKey.rules,
      read: OperationTransitionRule._read,
      names: ContractTextForm.text,
    );
    transition.atLeast(ContractKey.rules, 1);
    if (transition.hasFaults) {
      return null;
    }

    return OperationTransitionSelect(select!, rules!);
  }

  @override
  bool operator ==(Object other) {
    if (other is! OperationTransitionSelect || other.select != select) {
      return false;
    }

    return other.rules.length == rules.length && rules.entries.every((entry) => other.rules[entry.key] == entry.value);
  }

  @override
  int get hashCode => Object.hash(select, Object.hashAllUnordered(rules.entries.map((it) => (it.key, it.value))));

  @override
  String toString() => '$select: $rules';
}
