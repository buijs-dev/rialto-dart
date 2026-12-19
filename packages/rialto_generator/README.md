# Rialto Generator
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/rialto-dart?color=black)](https://github.com/buijs-dev/rialto-dart/blob/main/LICENSE)

Use `rialto_generator` to build a Dart code generator that reads a [Rialto](https://rialto.buijs.dev/) contract.
The library exposes types, shapes, mappings, operations and events as Dart objects. It also tracks where each
element appears in the input so your generator can report errors with a file, line and column.

Use the [Rialto CLI](https://github.com/buijs-dev/rialto-jvm) to validate the contract and bundle it into a single
document with `rialto bundle`. Your generator reads the bundle and any source documents it needs.

## Get started

The package requires Dart 3.11 or later in the 3.x series and uses `dart:io`. To install a published release, run

```sh
dart pub add rialto_generator
```

To try a local checkout before publication, use a [path dependency](https://dart.dev/tools/pub/dependencies#path-packages)
pointing to `packages/rialto_generator` instead.

This example reads a small excerpt from a bundle and prints the output type of an operation.

```dart
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final read = readDocument('shipment.bundled.yaml', text: '''
operations:
  getShipment:
    output: Shipment
''');
  if (read is! DocumentResultRead) {
    print(read);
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

  if (contract.operations['getShipment'] case Operation(:final output)) {
    print('getShipment returns $output');
  }
}
```

This prints `getShipment returns Shipment`. To read a file from disk, omit `text` and pass the path to
`readDocument`. The [full example](https://github.com/buijs-dev/rialto-dart/blob/develop/packages/rialto_generator/example/example.dart)
also resolves a mapping against an OpenAPI document.
Run it from the package directory with `dart run example/example.dart`.

## Diagnostics and validation

- `readDocument` reads one YAML or JSON object. Empty input becomes an empty object. File and parsing errors,
  duplicate keys and invalid document roots produce a `DocumentResultUnreadable` with a message and location.
- Check `Contract.faults` before generating. It reports sections of the wrong kind and malformed declarations in
  `types`, `shapes`, `operations`, `events` and `mappings`. Each malformed declaration implements
  `DeclarationMalformed` and exposes its own `faults`.
- Pass a fault's JSON Pointer to `LocatedDocument.locate` to find the corresponding key or nearest existing
  ancestor. Locations in a bundle refer to the bundled file. Use `LocatedDocument.segment` to escape names
  containing `/` or `~` when building pointers.
- The reader checks the fields it models, including type expressions, numeric ranges and combinations of keys.
  The CLI checks references, rules between declarations, unknown keys and regular expression syntax.
  An empty fault list alone cannot establish that the contract is valid.

## Working with a contract

| API | Use |
| --- | --- |
| `Contract.types` | Switch on the kind of declaration, such as `TypeDeclarationEntity` or `TypeDeclarationProjection`. Read a property's `type`, `nullable`, `defaultValue` and `constraints` from `PropertyDeclaration`. |
| `Contract.shapes` | Read each selected property's role, caller forms and additional constraints from `Shape.properties`. |
| `ContractTypes(contract)` | Use `propertiesOf` to follow shapes and projections to their sources. Use `resolvePath` for paths such as `destination.city` and check the result's `nullable` and `crossesCollection` flags. |
| `Contract.mappings` | Iterate in declaration order. A `Mapping` describes its source, target, direction and any explicit property mappings, converters and policies. |
| `Contract.operations`, `Contract.events` | Look up an operation or event by name. Fields without typed access, such as an operation's `list`, remain in its `json`. |
| `TiebreakerDeclaration.read` | Read a sort tiebreaker separately. Check for `TiebreakerDeclarationMalformed` here because `Contract.faults` excludes these faults. |
| `TypeExpression.parse` | Parse a type expression such as `decimal(8,3)` or `list<string?>`. Invalid syntax returns null. |
| `JsonObject`, `JsonValue` | Read raw sections such as `Contract.sources` or inspect a default value. Use `JsonValue.isNull` to identify a JSON null. |
| `Sources.element` | Resolve a reference such as `api#/components/schemas/Shipment` against documents you loaded and registered by name with `LoadedSourceDocument`. |

`LocatedDocument.root` holds unmodifiable values. Integers use `int` or `BigInt`. Numbers with a fraction or
exponent use `DecimalNumber` so your generator can preserve their precision.

References such as K2.1 and D3.5 in the API documentation identify sections of the
[Rialto specification](https://rialto.buijs.dev/).

## Using the develop version

To try the latest development code, keep the dependency in `pubspec.yaml` and put this override in a local
`pubspec_overrides.yaml` next to it.

```yaml
dependency_overrides:
  rialto_generator:
    git:
      url: https://github.com/buijs-dev/rialto-dart
      ref: develop
      path: packages/rialto_generator
```

Keep the override out of version control. Run `dart pub upgrade rialto_generator` to update to the latest commit on `develop`.

## Roadmap

The current library covers the contract model and the domain and mapping profiles. Planned work includes typed
access to more profiles, SQL sources, a generator process API (`serveProtocol`) and a separate `rialto` package
to fetch and run the CLI.

## License

See [LICENSE](https://github.com/buijs-dev/rialto-dart/blob/develop/packages/rialto_generator/LICENSE) and
[NOTICE](https://github.com/buijs-dev/rialto-dart/blob/develop/packages/rialto_generator/NOTICE) for the Apache License 2.0 and attribution.
