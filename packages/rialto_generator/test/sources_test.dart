import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';

void main() {
  final document = LocatedDocument.parse('{"components": {"schemas": {"Thing": {}}}}', 'api.json');
  final sources = Sources({'api': DocumentSource('api', 'api.json', document)});

  test('a source has its name in the contract, its file and its document', () {
    final api = sources.loaded['api']! as DocumentSource;
    expect((api.name, api.file), ('api', 'api.json'));
    expect(api.document, same(document));
  });

  test('a reference gives the element its pointer names in the document of its source', () {
    expect(sources.element('api#/components/schemas/Thing'), isEmpty);
    expect(sources.element('api#'), document.root);
  });

  test('a reference gives nothing without a pointer, to a missing element, or into a source that is not there', () {
    expect(sources.element('api'), isNull);
    expect(sources.element('api#/components/schemas/Nope'), isNull);
    expect(sources.element('db#thing'), isNull);
  });
}
