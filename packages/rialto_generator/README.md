# Rialto Generator
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/rialto-dart?color=black)](https://github.com/buijs-dev/rialto-dart/blob/main/LICENSE)

Reads a [Rialto](https://rialto.buijs.dev/) contract into typed Dart values, so that a code generator written in Dart
can work from it.

The `rialto` command line of [rialto-jvm](https://github.com/buijs-dev/rialto-jvm) validates a contract and bundles it
into one document (`rialto bundle`). A generator reads that document, and the documents of the contract's sources such
as an OpenAPI file, with this library. From slice 10 on, the command line will hand both to a generator process
directly (see [Roadmap](#roadmap)).

This library checks the form that the JSON Schema of the contract format gives each key it reads: its JSON type, a
value the schema names, the form of a name, path or reference, the range of a number, a list without duplicates and
with enough elements, and which keys go together. A declaration that breaks one of these rules is read as malformed.
What needs the whole contract it leaves to the command line, which has already validated it: that a name or a reference
refers to something that exists and is of the right kind, and that the rules between declarations hold. It also
leaves two checks of the schema to the command line: that a `pattern` is an ECMA-262 regular expression, and that an
object has no key the schema does not give it.

**Status:** slice 1 of the way to 1.0.0: the model of the contract format, with the domain and mapping profiles. See
[Roadmap](#roadmap).

## What it offers

| Type                                       | What it gives                                                                                                                                                                                                                                                                                                       |
|--------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `Contract`                                 | The sections of a contract: `types`, `shapes`, `operations`, `events` and `mappings` typed, `sources` and the others as a `JsonObject`. `faults` gives every fault of the typed sections                                                                                                                            |
| `TypeDeclaration`, `ShapeDeclaration`      | A type as the class of its kind, such as `EntityType` or `ProjectionType`, with each property typed: its parsed type, `nullable`, `relation`, `default`, rules and `Constraints`. A `Shape` with the role, form and constraints of each property it selects. Or a `MalformedType` or `MalformedShape` with every `ContractFault` |
| `MappingDeclaration`                       | An entry of `mappings` as a `Mapping`: source, target, `MappingDirection`, and for each property a `PropertyMapping` with its source path, `Converter` and policies. Or a `MalformedMapping`                                                                                                                       |
| `OperationDeclaration`, `EventDeclaration` | An operation (`rest`, `input`, `output`, `subject`, `transition` and more) or an event, typed. Or a `MalformedOperation` or `MalformedEvent`. Keys not typed yet, such as `lifecycle` or `list`, are in `json`                                                                                                    |
| `TiebreakerDeclaration`                    | The tiebreaker of a sort as a `Tiebreaker`, with its field and `SortDirection`, or a `MalformedTiebreaker`                                                                                                                                                                                                          |
| `Malformed`                                | What every malformed declaration is: a declaration with its `faults`                                                                                                                                                                                                                                                |
| `JsonObject`                               | A JSON object as written, such as a section the model does not type yet; `string`, `object` and `list` read a key without throwing                                                                                                                                                                                 |
| `JsonValue`                                | A JSON value as written, such as the value of a default; `object`, `list`, `string`, `number` and `boolean` give it in one form, or null                                                                                                                                                                           |
| `TypeExpression`                           | A parsed type expression, such as `decimal(8,3)` or `list<string?>`                                                                                                                                                                                                                                                 |
| `ContractTypes`                            | The properties of a type or shape with their declarations, following a projection or a shape to its source; and property paths such as `destination.city` resolved                                                                                                                                                |
| `readDocument`                             | Reads a YAML or JSON document, from a file or from a given text, into a `ReadDocument`, or into an `UnreadableDocument` that says where and why it cannot be read                                                                                                                                                   |
| `LocatedDocument`                          | A document as unmodifiable plain values, with the file, line and column of every element by JSON Pointer. Numbers are exact: an integer is an `int` or a `BigInt`, a number with a fraction or an exponent a `DecimalNumber`                                                                                       |
| `Sources`, `DocumentSource`                | The OpenAPI, AsyncAPI and JSON Schema documents of a contract, by the name of their source, through which a reference is resolved                                                                                                                                                                                  |

No read of a contract throws. A value that is absent, or not in the form the specification gives it, reads as null or
empty, and a type, shape, operation, event, mapping or tiebreaker that is not in its form reads as malformed, with
every fault: faulty input is never silently dropped. So check `Contract.faults` first, and generate only when it is
empty.

A code such as K2.1 or D3.5 in the documentation names the section of the
[Rialto specification](https://rialto.buijs.dev/) that gives the rule.

```dart
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final read = readDocument('build/rialto/bundled.rialto.yaml');
  final readApi = readDocument('openapi.yaml');
  if (read is! ReadDocument || readApi is! ReadDocument) {
    [read, readApi].whereType<UnreadableDocument>().forEach(print);
    return;
  }

  final document = read.document;
  final contract = Contract(document.root);
  if (contract.faults.isNotEmpty) {
    for (final ContractFault(:pointer, :message) in contract.faults) {
      print('${document.locate(pointer)}: $message');
    }
    return;
  }

  for (final MapEntry(key: name, :value) in contract.operations.entries) {
    if (value case Operation(:final output)) {
      final location = document.locate('/operations/${LocatedDocument.segment(name)}');
      print('$name returns ${output ?? 'nothing'} at $location');
    }
  }

  final sources = Sources({'api': DocumentSource(name: 'api', document: readApi.document)});
  print(sources.element('api#/components/schemas/Shipment'));
}
```

A fault in a bundled contract is located in the bundled file, not in the fragment it was written in, because the
bundled document holds no positions of its fragments.

## Using the develop version

Releases are on [pub.dev](https://pub.dev/packages/rialto_generator). To build against `develop` instead, keep the
dependency in `pubspec.yaml` as it is and add a `pubspec_overrides.yaml` next to it, kept out of version control:

```yaml
dependency_overrides:
  rialto_generator:
    git:
      url: https://github.com/buijs-dev/rialto-dart
      ref: develop
      path: packages/rialto_generator
```

`dart pub upgrade` then takes the latest commit of `develop`.

## Building and testing

```sh
dart pub get
dart format --set-exit-if-changed --output none .
dart analyze --fatal-infos
dart test
```

CI runs the same, and prints the line and branch coverage.

## Roadmap

| Slice | Adds                                                                                                                                                                                                               |
|-------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| 0     | The model of the contract format                                                                                                                                                                                   |
| 1     | The domain and mapping profiles (this)                                                                                                                                                                             |
| 2–9   | What a profile adds to the model, where a generator needs typed access to it                                                                                                                                       |
| 10    | The generator API and `serveProtocol`, which offers a Dart generator as a generator process; SQL sources, as the text the tooling gives; the package `rialto`, which fetches the `rialto` command line and runs it |

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE).
