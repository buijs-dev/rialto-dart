import 'dart:io';

import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';

void main() {
  late Directory work;

  setUp(() => work = Directory.systemTemp.createTempSync('rialto-document'));
  tearDown(() => work.deleteSync(recursive: true));

  String write(String name, String text) => (File('${work.path}/$name')..writeAsStringSync(text)).path;

  group('located documents', () {
    test('YAML keeps the line and column of every key and list element', () {
      final document = LocatedDocument.parse('a:\n  b: [x, y]\n  "c/d~e": 1\n', 'doc.yaml');
      expect(document.root, {
        'a': {
          'b': ['x', 'y'],
          'c/d~e': 1,
        },
      });
      expect(document.positions[''], ('doc.yaml', 1, 1));
      expect(document.positions['/a'], ('doc.yaml', 1, 1));
      expect(document.positions['/a/b'], ('doc.yaml', 2, 3));
      expect(document.positions['/a/b/1'], ('doc.yaml', 2, 10));
      expect(document.positions['/a/c~1d~0e'], ('doc.yaml', 3, 3));
    });

    test('JSON is read as YAML, with positions', () {
      final file = write('doc.json', '{\n  "types": {\n    "A": {"kind": "enum", "members": ["a"]}\n  }\n}\n');
      final document = LocatedDocument.read(file);
      expect(document.at('/types/A/members/0'), 'a');
      expect(document.locate('/types/A').line, 3);
      expect(document.locate('/types/A').column, 5);
    });

    test('a pointer without a position is located at its nearest ancestor', () {
      final document = LocatedDocument.parse('a:\n  b: 1\n', 'doc.yaml');
      final location = document.locate('/a/b/missing/deeper');
      expect((location.line, location.column, location.pointer), (2, 3, '/a/b/missing/deeper'));
      final empty = LocatedDocument.bundled('root.yaml', const {}, const {}).locate('/x');
      expect((empty.file, empty.line, empty.pointer), ('root.yaml', null, '/x'));
    });

    test('a bundled document locates each element in the file it was read from', () {
      final document = LocatedDocument.bundled(
        'root.yaml',
        const {
          'types': {
            'A': {'kind': 'value'},
          },
        },
        const {'': ('root.yaml', 1, 1), '/types': ('types.yaml', 1, 1), '/types/A': ('types.yaml', 2, 3)},
      );
      final exact = document.locate('/types/A');
      expect((exact.file, exact.line, exact.column), ('types.yaml', 2, 3));
      final below = document.locate('/types/A/kind');
      expect((below.file, below.line, below.pointer), ('types.yaml', 2, '/types/A/kind'));
      final elsewhere = document.locate('/shapes');
      expect((elsewhere.file, elsewhere.line), ('root.yaml', 1));
    });

    test('elementAt follows maps and list indexes, and returns null for anything that does not exist', () {
      final root = {
        'a': [
          {'b': 1},
          'c',
        ],
        'x/y': {'~': true},
      };
      expect(LocatedDocument.elementAt(root, ''), root);
      expect(LocatedDocument.elementAt(root, '/a/0/b'), 1);
      expect(LocatedDocument.elementAt(root, '/a/1'), 'c');
      expect(LocatedDocument.elementAt(root, '/x~1y/~0'), true);
      for (final pointer in ['a', '/missing', '/a/2', '/a/-1', '/a/first', '/a/1/deeper']) {
        expect(LocatedDocument.elementAt(root, pointer), isNull, reason: pointer);
      }
    });

    test('the JSON value helpers give empty values for anything of another type', () {
      expect(asMap([1]), isEmpty);
      expect(asList({'a': 1}), isEmpty);
      expect(asString(1), isNull);
      expect(asMap({'a': 1}), {'a': 1});
      expect(asList([1]), [1]);
      expect(asString('a'), 'a');
    });
  });

  test('a location prints the file name, the position when known, and the pointer', () {
    expect(
      const Location('/a/b/contract.yaml', line: 3, column: 7, pointer: '/types/A').toString(),
      'contract.yaml:3:7 #/types/A',
    );
    expect(const Location('c.yaml', line: 2).toString(), 'c.yaml:2:1');
    expect(const Location('c.yaml').toString(), 'c.yaml');
  });
}
