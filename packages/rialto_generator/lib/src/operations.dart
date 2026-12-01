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
import 'reference.dart';
import 'type_expression.dart';

/// An operation of the contract's `operations`, read in the form the specification gives it; a
/// [MalformedOperation] when it is not in that form.
///
/// Reading checks that each required key is there, that each key holds the JSON type the specification gives it,
/// and that each value is one the specification names; the `rialto` command line validates the rest.
///
/// It reads the core of an operation. The keys of a profile, such as `lifecycle`, `list` or `batch`, are in [json]
/// until the slice of that profile reads them.
sealed class OperationDeclaration {
  /// The operation as written, with the keys the model does not read.
  final JsonObject json;

  const OperationDeclaration({required this.json});

  /// The operation [name] of a contract's `operations`, as [value] holds it.
  factory OperationDeclaration.read(String name, Object? value) => readDeclaration(
    pointer: '/${Key.operations}/${pointerSegment(name)}',
    value: value,
    read: Operation._read,
    malformed: (faults) => MalformedOperation(json: JsonObject(asMap(value)), faults: faults),
  );
}

/// What an operation takes and gives, the entity it addresses, and the transition it performs.
final class Operation extends OperationDeclaration {
  /// Per source, the element of that source the operation is, such as `api#/paths/~1things/get`.
  final Map<String, String> rest;

  /// The type or shape of the request body.
  final String? input;

  /// What the response holds.
  final OperationOutput? output;

  /// Per parameter, the property path it binds to.
  final Map<String, String> parameters;

  /// The entity the operation addresses (R1.7, R1.8).
  final Subject? subject;

  /// The transition it performs (L5.6).
  final Transition? transition;

  /// The codes of the errors it can respond with.
  final List<String> errors;

  /// The events it can emit.
  final List<String> emits;

  /// Whether its handler is authored (`handler: authored`) rather than generated.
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

  /// Every key of the core is optional: a fault in one is recorded by its read, and [readDeclaration] gives the
  /// operation as malformed.
  static Operation _read(DeclarationReader operation) => Operation(
    json: operation.json,
    rest: operation.optional(Key.rest, (_) => _rest(operation)) ?? const {},
    input: operation.optional(Key.input, operation.string),
    output: OperationOutput._read(operation),
    parameters: operation.optional(Key.parameters, operation.stringMap) ?? const {},
    subject: operation.optional(Key.subject, (_) => Subject._read(operation)),
    transition: operation.optional(Key.transition, (_) => Transition._read(operation)),
    errors: operation.optional(Key.errors, operation.strings) ?? const [],
    emits: operation.optional(Key.emits, operation.strings) ?? const [],
    authoredHandler: operation.optional(Key.handler, (_) => _authored(operation)) ?? false,
  );

  /// `rest` as one reference per source; a single reference is that of the source it names.
  static Map<String, String>? _rest(DeclarationReader operation) {
    final rest = operation.json[Key.rest];
    if (rest is String) {
      return _single(operation.reference(Key.rest));
    }

    if (rest is Map) {
      return operation.each(Key.rest, (entries, name) => entries.reference(name));
    }

    return operation.fault(operation.at(Key.rest), 'is no reference, nor one per source');
  }

  /// The single [reference], as that of the source it names.
  static Map<String, String>? _single(String? reference) {
    if (reference == null) {
      return null;
    }

    // DeclarationReader.reference gives only a reference that parses.
    return Map.unmodifiable({parseReference(reference)!.source: reference});
  }

  /// True for `handler: authored`, the one form of a handler.
  static bool? _authored(DeclarationReader operation) {
    final handler = operation.string(Key.handler);
    if (handler == null) {
      return null;
    }

    if (handler != Value.authored) {
      return operation.fault(operation.at(Key.handler), 'is not authored: $handler');
    }

    return true;
  }
}

/// An operation that is not in the form the specification gives it: every fault, with where it is and why.
final class MalformedOperation extends OperationDeclaration with Malformed {
  @override
  final List<ContractFault> faults;

  const MalformedOperation({
    required super.json,
    required this.faults,
  });
}

/// What the response of an operation holds: one type or shape, or a bare, unpaged list of one (R2.7).
sealed class OperationOutput {
  const OperationOutput();

  /// The output of [operation]; null when it has none. `maxItems` belongs to an output `list<T>`, and is a fault
  /// with any other output, or without one; its own form is checked whatever the output is.
  static OperationOutput? _read(DeclarationReader operation) {
    final output = operation.optional(Key.output, (_) => _parse(operation));
    final maxItems = operation.optional(Key.maxItems, operation.integer);
    if (operation.has(Key.maxItems) && !_isList(operation)) {
      operation.fault(operation.at(Key.maxItems), 'is only for an output list<T>');
    }

    if (output is ListOutput) {
      return ListOutput(output.element, maxItems: maxItems);
    }

    return output;
  }

  /// Whether the output of [operation] is written as a list, also one not in its form, such as `list<string>`.
  static bool _isList(DeclarationReader operation) {
    final text = operation.json.string(Key.output);
    if (text == null) {
      return false;
    }

    return TypeExpression.parse(text) is ListType;
  }

  static OperationOutput? _parse(DeclarationReader operation) {
    final text = operation.string(Key.output);
    if (text == null) {
      return null;
    }

    final type = TypeExpression.parse(text);
    if (type is NamedType) {
      return TypeOutput(type.name);
    }

    if (type case ListType(element: NamedType(:final name), nullableElements: false)) {
      return ListOutput(name);
    }

    return operation.fault(operation.at(Key.output), 'is no type, shape or list<T>: $text');
  }
}

/// A response that holds one type or shape.
final class TypeOutput extends OperationOutput {
  final String type;

  const TypeOutput(this.type);

  @override
  bool operator ==(Object other) => other is TypeOutput && other.type == type;

  @override
  int get hashCode => type.hashCode;

  @override
  String toString() => type;
}

/// A response that is a bare, unpaged array of one type or shape (R2.7).
final class ListOutput extends OperationOutput {
  final String element;

  /// The most elements the response holds; null when it declares none.
  final int? maxItems;

  const ListOutput(
    this.element, {
    this.maxItems,
  });

  @override
  bool operator ==(Object other) => other is ListOutput && (other.element, other.maxItems) == (element, maxItems);

  @override
  int get hashCode => Object.hash(element, maxItems);

  @override
  String toString() => '${Collection.list}<$element>';
}

/// The entity an operation addresses: written as its name (R1.7), or as `{type, by: actor}` for the entity of the
/// verified principal (R1.8).
final class Subject {
  final String type;

  /// Whether the identity of the subject comes from the verified principal.
  final bool byActor;

  const Subject(
    this.type, {
    this.byActor = false,
  });

  static Subject? _read(DeclarationReader operation) {
    final subject = operation.json[Key.subject];
    if (subject is String) {
      return Subject(subject);
    }

    if (subject is Map) {
      return operation.nested(Key.subject, _byActor);
    }

    return operation.fault(operation.at(Key.subject), 'is no type, nor {type, by}');
  }

  static Subject? _byActor(DeclarationReader subject) {
    final type = subject.string(Key.type);
    final by = subject.string(Key.by);
    if (by != null && by != Value.actor) {
      return subject.fault(subject.at(Key.by), 'is not actor: $by');
    }

    if (subject.hasFaults) {
      return null;
    }

    return Subject(type!, byActor: true);
  }

  @override
  bool operator ==(Object other) => other is Subject && (other.type, other.byActor) == (type, byActor);

  @override
  int get hashCode => Object.hash(type, byActor);

  @override
  String toString() => byActor ? '$type by actor' : type;
}

/// The transition an operation performs (L5.6): one rule, or the rule a value of the request body selects.
sealed class Transition {
  const Transition();

  static Transition? _read(DeclarationReader operation) {
    final transition = operation.json[Key.transition];
    if (transition is String) {
      return RuleTransition._read(operation, Key.transition);
    }

    if (transition is Map) {
      return operation.nested(Key.transition, SelectTransition._read);
    }

    return operation.fault(operation.at(Key.transition), 'is no <Type>.<rule>, nor {select, rules}');
  }
}

/// One rule of the lifecycle of a type, written as `<Type>.<rule>`, such as `Thing.close`.
final class RuleTransition extends Transition {
  final String type;
  final String rule;

  const RuleTransition(
    this.type,
    this.rule,
  );

  /// The rule under [key] of [owner].
  static RuleTransition? _read(DeclarationReader owner, String key) {
    final text = owner.string(key);
    if (text == null) {
      return null;
    }

    if (text.split('.') case [final type, final rule] when type.isNotEmpty && rule.isNotEmpty) {
      return RuleTransition(type, rule);
    }

    return owner.fault(owner.at(key), 'is no <Type>.<rule>: $text');
  }

  @override
  bool operator ==(Object other) => other is RuleTransition && (other.type, other.rule) == (type, rule);

  @override
  int get hashCode => Object.hash(type, rule);

  @override
  String toString() => '$type.$rule';
}

/// The rule that the value at [select] in the request body names.
final class SelectTransition extends Transition {
  /// The JSON Pointer of the value in the request body.
  final String select;

  /// Per value at [select], the rule it performs.
  final Map<String, RuleTransition> rules;

  const SelectTransition(
    this.select,
    this.rules,
  );

  static SelectTransition? _read(DeclarationReader transition) {
    final select = transition.string(Key.select);
    final rules = transition.each(Key.rules, RuleTransition._read);
    if (transition.hasFaults) {
      return null;
    }

    return SelectTransition(select!, rules!);
  }

  @override
  bool operator ==(Object other) {
    if (other is! SelectTransition || other.select != select) {
      return false;
    }

    return other.rules.length == rules.length && rules.entries.every((entry) => other.rules[entry.key] == entry.value);
  }

  @override
  int get hashCode => Object.hash(select, Object.hashAllUnordered(rules.entries.map((it) => (it.key, it.value))));

  @override
  String toString() => '$select: $rules';
}
