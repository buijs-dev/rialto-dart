# rialto-dart

The generator library of Rialto for Dart: what a generator written in Dart needs to read a
[Rialto contract](https://github.com/buijs-dev/rialto-spec).

It does not validate. The `rialto` command line of [rialto-jvm](https://github.com/buijs-dev/rialto-jvm) validates a
contract and bundles it, and hands a generator the result: the contract as one document, and the documents of its
sources. A generator reads those with this library.

**Status:** slice 0 of the way to 1.0.0, the foundation: the model of the contract format. See [Roadmap](#roadmap).

## Packages

| Package | Purpose |
|---|---|
| `rialto_generator` | The contract as plain values with typed access; type expressions; the properties of types and shapes; the source documents, with the line and column of every element |

## What it offers

| Type | What it gives |
|---|---|
| `Contract` | The sections of a contract as plain values: `types`, `shapes`, `operations`, `sources` and the others |
| `Operation` | The forms of an operation's `output` and `subject`; `Tiebreaker`, those of a sort's tiebreaker |
| `TypeExpression` | A parsed type expression, such as `decimal(8,3)` or `list<string?>` |
| `ContractTypes` | The properties of a type or shape, following a projection or a shape to its source |
| `LocatedDocument` | A YAML or JSON document as plain values, with the file, line and column of every element by JSON Pointer |
| `Sources`, `DocumentSource` | The OpenAPI and AsyncAPI documents of a contract, by the name of their source |

```dart
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final document = LocatedDocument.read('build/shipment.bundled.yaml');
  final contract = Contract(asMap(document.root));
  final openApi = LocatedDocument.read('openapi.yaml');
  final sources = Sources({'api': DocumentSource('api', openApi.file, openApi)});

  for (final MapEntry(key: name, :value) in contract.operations.entries) {
    final operation = Operation.of(value);
    print('$name returns ${operation.outputType} at ${document.locate('/operations/$name')}');
  }
  print(sources.element('api#/components/schemas/Shipment'));
}
```

## Building and testing

```sh
dart pub get
dart format --set-exit-if-changed --output none .
dart analyze --fatal-infos
(cd packages/rialto_generator && dart test)
```

CI runs the same, and prints the line and branch coverage.

## Roadmap

| Slice | Adds |
|---|---|
| 0 | The model of the contract format (this) |
| 1–9 | What a profile adds to the model, where a generator needs typed access to it |
| 10 | The generator API and `serveProtocol`, which offers a Dart generator as a generator process; SQL sources, as the text the tooling gives; the package `rialto`, which fetches the `rialto` command line and runs it |

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE).
