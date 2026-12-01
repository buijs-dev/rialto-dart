# Rialto Generator
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/rialto-dart?color=black)](https://github.com/buijs-dev/rialto-dart/blob/main/LICENSE)

The generator library of Rialto for Dart: what a generator written in Dart needs to read a
[Rialto](https://rialto.buijs.dev/) contract.

It does not validate. The `rialto` command line of [rialto-jvm](https://github.com/buijs-dev/rialto-jvm) validates a
contract and bundles it, and hands a generator the result: the contract as one document, and the documents of its
sources. A generator reads those with this library.

**Status:** slice 0 of the way to 1.0.0, the foundation: the model of the contract format. See [Roadmap](#roadmap).

## What it offers

| Type                                       | What it gives                                                                                                                                                                                                                                                   |
|--------------------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `Contract`                                 | The sections of a contract: `types`, `shapes`, `operations` and `events` typed, `sources` and the others as a `JsonObject`, `mappings` as a list; `faults` gives every fault of the typed sections                                                              |
| `TypeDeclaration`, `ShapeDeclaration`      | A type in the form of its kind, such as `EntityType` or `ProjectionType`, with the type of each property parsed; a `Shape` with the role of each property it selects. Or `MalformedType`/`MalformedShape`, with every `ContractFault`: its JSON Pointer and why |
| `OperationDeclaration`, `EventDeclaration` | The core of an operation (`rest`, `input`, `output`, `subject`, `transition` and more) or an event, typed; or `MalformedOperation`/`MalformedEvent`. The keys of a profile stay in `json` until its slice                                                       |
| `TiebreakerDeclaration`                    | The tiebreaker of a sort as a `Tiebreaker`, with its field and `SortDirection`; or a `MalformedTiebreaker`                                                                                                                                                      |
| `Malformed`                                | What every malformed declaration is: its `faults`                                                                                                                                                                                                               |
| `JsonObject`                               | A JSON object as written, such as the keys of a declaration the model does not read; `string`, `object` and `list` read a key without throwing                                                                                                                  |
| `TypeExpression`                           | A parsed type expression, such as `decimal(8,3)` or `list<string?>`                                                                                                                                                                                             |
| `ContractTypes`                            | The properties of a type or shape, following a projection or a shape to its source, with their parsed types; and property paths such as `destination.city`                                                                                                      |
| `readDocument`                             | Reads a YAML or JSON document, from the file or from a given `text`, into a `DocumentResult`: a `ReadDocument`, or an `UnreadableDocument` with where and why it cannot be read                                                                                 |
| `LocatedDocument`                          | A document as unmodifiable plain values, with the file, line and column of every element by JSON Pointer; a number is exact: an integer an `int` or a `BigInt`, one with a fraction or an exponent a `DecimalNumber`. An alias is located at its anchor         |
| `Sources`, `DocumentSource`                | The OpenAPI and AsyncAPI documents of a contract, by the name of their source                                                                                                                                                                                   |

No read of a contract throws: a value that is absent, or not in the form the specification gives it, reads as null or
empty; a type, shape, operation, event or tiebreaker not in its form reads as malformed, with every fault: faulty
input is never ignored. A code such as K2.1 in the documentation names the section of the
[Rialto specification](https://rialto.buijs.dev/) that gives the rule.

```dart
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final read = readDocument('build/shipment.bundled.yaml');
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
| 0     | The model of the contract format (this)                                                                                                                                                                            |
| 1–9   | What a profile adds to the model, where a generator needs typed access to it                                                                                                                                       |
| 10    | The generator API and `serveProtocol`, which offers a Dart generator as a generator process; SQL sources, as the text the tooling gives; the package `rialto`, which fetches the `rialto` command line and runs it |

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE).
