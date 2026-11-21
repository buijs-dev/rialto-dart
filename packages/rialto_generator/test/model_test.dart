import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';

/// The typed access to a contract that a generator reads: type expressions, the contract, operations and types.
void main() {
  group('type expressions', () {
    test('parse every form, with whitespace and nullable elements', () {
      expect(TypeExpression.parse(' int64 '), const ScalarType('int64'));
      expect(TypeExpression.parse('Thing'), const NamedType('Thing'));
      expect(TypeExpression.parse('set<Thing?>'), const SetType(NamedType('Thing'), true));
      expect(TypeExpression.parse('list<decimal(8,3)>'), const ListType(ScalarType('decimal', 8, 3), false));
      expect(
        TypeExpression.parse('map<string,int32?>'),
        const MapType(ScalarType('string'), ScalarType('int32'), true),
      );
      expect(TypeExpression.parse('map<Size, Thing>')!.names(), ['Size', 'Thing']);
      expect(TypeExpression.parse('list<Thing>')!.names(), ['Thing']);
      expect(TypeExpression.parse('set<Thing>')!.names(), ['Thing']);
      expect(TypeExpression.parse('uuid')!.names(), isEmpty);
      expect(TypeExpression.parse('decimal(10,2)'), const ScalarType('decimal', 10, 2));
      expect(TypeExpression.parse('list<string?>'), const ListType(ScalarType('string'), true));
    });

    test('reject what the format does not allow', () {
      for (final text in [
        'map<string>',
        'map<json, string>',
        'map<boolean, string>',
        'map<string, nope>',
        'set<nope>',
        'list<Thing??>',
        'list<>',
        'decimal(2,3)',
        'string?',
        'shipment',
        '',
      ]) {
        expect(TypeExpression.parse(text), isNull, reason: text);
      }
    });

    test('compare by value', () {
      // Built at run time, so that two equal expressions are two instances.
      List<TypeExpression> build(String name) => [
        ScalarType('decimal', 8, 3),
        NamedType(name),
        ListType(NamedType(name), false),
        SetType(NamedType(name), false),
        MapType(ScalarType('string'), NamedType(name), false),
      ];
      final expressions = build('Thing');
      final same = build('Thing');
      for (var i = 0; i < expressions.length; i++) {
        expect(identical(expressions[i], same[i]), isFalse);
        expect(expressions[i], same[i]);
        expect(expressions[i].hashCode, same[i].hashCode);
        // Equal to its counterpart only: not to another form of the same name.
        expect(same.where((it) => it == expressions[i]), [same[i]]);
      }
      expect(build('Other').skip(1), everyElement(isNot(anyOf(expressions))));
      expect(const ScalarType('decimal', 8, 2), isNot(const ScalarType('decimal', 8, 3)));
      expect(const ListType(NamedType('Thing'), true), isNot(const ListType(NamedType('Thing'), false)));
      expect(
        const SetType(NamedType('Thing'), true).hashCode,
        isNot(const ListType(NamedType('Thing'), true).hashCode),
      );
    });
  });

  group('a contract', () {
    const contract = Contract({
      'rialto': '1.0.0',
      'info': {'name': 'shipment', 'version': '2.1.0'},
      'sources': {
        'api': {'kind': 'openapi'},
      },
      'types': {
        'Thing': {'kind': 'value'},
      },
      'mappings': [
        {'source': 'Thing', 'target': 'api#/x'},
      ],
    });

    test('gives its format version, its info and its own version', () {
      expect(contract.rialto, '1.0.0');
      expect(contract.info['name'], 'shipment');
      expect(contract.version, '2.1.0');
    });

    test('gives each section by name, and an empty one for a section it does not have', () {
      expect(contract.sources.keys, ['api']);
      expect(contract.types.keys, ['Thing']);
      expect(contract.mappings, hasLength(1));
      expect(contract.section('types'), contract.types);
      for (final section in [
        contract.shapes,
        contract.operations,
        contract.events,
        contract.streams,
        contract.subscriptions,
        contract.storage,
        contract.views,
        contract.navigation,
        contract.errors,
        contract.auth,
      ]) {
        expect(section, isEmpty);
      }
      expect(const Contract({}).mappings, isEmpty);
    });
  });

  group('operations', () {
    test('output, a bare list, maxItems and the subject in both forms', () {
      final list = Operation.of({
        'output': 'list<Thing>',
        'maxItems': 50,
        'subject': {'type': 'User', 'by': 'actor'},
      });
      expect((list.output, list.outputType, list.outputList, list.maxItems), ('list<Thing>', 'Thing', true, 50));
      expect((list.subjectType, list.subjectBy, list.subjectByActor), ('User', 'actor', true));

      final single = Operation.of({'output': 'Thing', 'subject': 'Thing'});
      expect((single.output, single.outputType, single.outputList), ('Thing', 'Thing', false));
      expect((single.subjectType, single.subjectBy, single.subjectByActor), ('Thing', null, false));

      final none = Operation.of(null);
      expect(
        (none.output, none.outputType, none.outputList, none.subjectType, none.maxItems),
        (null, null, false, null, null),
      );
      expect(Operation.of({'output': 'list<string>'}).outputList, isFalse);
      expect(Operation.of({'output': 'list<Thing?>'}).outputList, isFalse);
    });

    test('is the map itself, so every other key reads as before', () {
      final operation = Operation.of({'transition': 'Thing.close'});
      expect(operation['transition'], 'Thing.close');
      expect(operation['missing'], isNull);
    });

    test('a tiebreaker as a name or with a direction', () {
      expect(
        (Tiebreaker.field('id'), Tiebreaker.direction('id'), Tiebreaker.effectiveDirection('id')),
        ('id', null, 'asc'),
      );
      const form = {'field': 'id', 'direction': 'desc'};
      expect((Tiebreaker.field(form), Tiebreaker.effectiveDirection(form)), ('id', 'desc'));
      expect(Tiebreaker.field(1), isNull);
    });
  });

  group('contract types', () {
    final types = ContractTypes(
      const Contract({
        'types': {
          'Size': {
            'kind': 'enum',
            'members': ['small'],
          },
          'Code': {
            'kind': 'value',
            'wraps': 'string',
            'properties': {
              'value': {'type': 'string'},
            },
          },
          'Point': {
            'kind': 'value',
            'properties': {
              'x': {'type': 'int32'},
            },
          },
          'Part': {
            'kind': 'entity',
            'identity': ['id'],
            'properties': {
              'id': {'type': 'uuid'},
              'size': {'type': 'Size'},
            },
          },
          'Other': {
            'kind': 'entity',
            'identity': ['id'],
            'properties': {
              'id': {'type': 'uuid'},
              'size': {'type': 'Size'},
            },
          },
          'Thing': {
            'kind': 'entity',
            'identity': ['id'],
            'properties': {
              'id': {'type': 'uuid'},
              'code': {'type': 'Code'},
              'parts': {'type': 'list<Part>'},
              'point': {'type': 'Point'},
              'tags': {'type': 'set<string>'},
              'bad': {'type': 'not a type'},
            },
          },
          'AnyPart': {
            'kind': 'union',
            'discriminator': 'kind',
            'variants': {'a': 'Part', 'b': 'Other'},
          },
          'Values': {
            'kind': 'union',
            'discriminator': 'kind',
            'variants': {'a': 'Point', 'b': 'Code'},
          },
          'Summary': {
            'kind': 'projection',
            'source': 'Thing',
            'properties': {
              'id': 'id',
              'partSizes': 'parts.size',
              'x': 'point.x',
              'tag': 'tags',
              'nope': 'missing',
              'deeper': 'id.deeper',
              'belowTag': 'tags.x',
              'broken': 'bad',
            },
          },
          'Listed': {
            'kind': 'projection',
            'source': 'Thing',
            'properties': ['id', 'code'],
          },
          'Broken': {
            'kind': 'projection',
            'source': 'Ghost',
            'properties': ['id'],
          },
        },
        'shapes': {
          'ThingInput': {
            'source': 'Thing',
            'properties': {
              'id': {'role': 'caller'},
              'missing': {'role': 'caller'},
            },
          },
        },
      }),
    );

    test('the properties of an entity, a value, a union of entities, a projection and a shape', () {
      expect(types.propertiesOf('Part')!.keys, ['id', 'size']);
      expect(types.propertiesOf('Point')!.keys, ['x']);
      expect(types.propertiesOf('AnyPart')!.keys, ['id']);
      expect(types.propertiesOf('Values'), isNull);
      // Each property of a projection is the one its path ends in, also through a list; a path that does not
      // resolve gives none.
      expect(types.propertiesOf('Summary'), {
        'id': {'type': 'uuid'},
        'partSizes': {'type': 'Size'},
        'x': {'type': 'int32'},
        'tag': {'type': 'set<string>'},
      });
      expect(types.propertiesOf('Listed')!.keys, ['id', 'code']);
      expect(types.propertiesOf('Broken'), isNull);
      expect(types.propertiesOf('ThingInput')!.keys, contains('parts'));
      expect(types.propertiesOf('Size'), isNull);
      expect(types.propertiesOf('Ghost'), isNull);
      expect(types.carriedProperties('ThingInput').keys, ['id']);
      expect(types.carriedProperties('Thing').keys, contains('parts'));
      expect(types.carriedProperties('Ghost'), isEmpty);
    });

    test('a projection or a shape that is its own source has no properties', () {
      const loop = ContractTypes(
        Contract({
          'types': {
            'Loop': {'kind': 'projection', 'source': 'Loop', 'properties': <Object?>[]},
          },
          'shapes': {
            'Self': {'source': 'Self'},
          },
        }),
      );
      expect(loop.propertiesOf('Loop'), isNull);
      expect(loop.propertiesOf('Self'), isNull);
    });

    group('a projection of a type that refers back to it', () {
      ContractTypes types(Map<String, String> paths) => ContractTypes(
        Contract({
          'types': {
            'Node': {
              'kind': 'entity',
              'identity': ['id'],
              'properties': {
                'id': {'type': 'uuid'},
                'parent': {'type': 'NodeView'},
              },
            },
            'NodeView': {'kind': 'projection', 'source': 'Node', 'properties': paths},
          },
        }),
      );

      test('resolves a path through itself to another of its properties', () {
        // parent is a NodeView, so parent.id is the id of a NodeView, which is Node.id.
        expect(types({'id': 'id', 'parentId': 'parent.id'}).propertiesOf('NodeView'), {
          'id': {'type': 'uuid'},
          'parentId': {'type': 'uuid'},
        });
      });

      test('leaves out a property whose path leads back to that property, or to one it does not have', () {
        expect(types({'id': 'id', 'again': 'parent.again', 'nope': 'parent.missing'}).propertiesOf('NodeView'), {
          'id': {'type': 'uuid'},
        });
      });
    });

    test('the source path of each projection property, named after its source or mapped', () {
      expect(types.projectionPaths(asMap(types.contract.types['Listed'])), {'id': 'id', 'code': 'code'});
      expect(types.projectionPaths(asMap(types.contract.types['Summary']))['partSizes'], 'parts.size');
    });
  });
}
