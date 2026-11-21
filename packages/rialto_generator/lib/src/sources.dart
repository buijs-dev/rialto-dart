import 'located_document.dart';

/// An external document the contract refers to, as the tooling gave it to the generator.
sealed class LoadedSource {
  const LoadedSource(this.name, this.file);

  /// The name of the source in the contract's `sources`.
  final String name;
  final String file;
}

/// An OpenAPI or AsyncAPI document, addressed by JSON Pointer.
class DocumentSource extends LoadedSource {
  const DocumentSource(super.name, super.file, this.document);
  final LocatedDocument document;
}

/// The sources of one contract, by name.
class Sources {
  const Sources(this.loaded);

  final Map<String, LoadedSource> loaded;

  /// The element the reference `<source>#<pointer>` points at, or null.
  Object? element(String reference) {
    final hash = reference.indexOf('#');
    if (hash < 0) {
      return null;
    }
    return switch (loaded[reference.substring(0, hash)]) {
      DocumentSource(:final document) => document.at(reference.substring(hash + 1)),
      null => null,
    };
  }
}
