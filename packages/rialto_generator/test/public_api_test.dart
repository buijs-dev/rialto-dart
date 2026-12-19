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

import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:test/test.dart';

/// The public API of the library, one declaration or member per line. Run with `RIALTO_UPDATE_API=1` to rewrite it
/// after a deliberate change, so that the change shows in the diff.
const _expected = 'test/public_api.txt';

/// The library, found through its package so that the test runs from any working directory, such as the workspace.
final _library = File.fromUri(
  Isolate.resolvePackageUriSync(Uri.parse('package:rialto_generator/rialto_generator.dart'))!,
);

void main() {
  test('given the library, when its public API is described, then it is what test/public_api.txt holds', () {
    // Given
    final file = File('${_library.parent.parent.path}/$_expected');

    // When
    final actual = publicApi(_library.path);
    if (Platform.environment['RIALTO_UPDATE_API'] == '1') {
      file.writeAsStringSync(actual);
    }

    // Then
    expect(actual, file.readAsStringSync(), reason: 'run RIALTO_UPDATE_API=1 dart test to accept a deliberate change');
  });
}

/// The declarations [library] exports, with their public members, as text.
String publicApi(String library) {
  final lines = <String>[];
  for (final directive in _parse(library).directives.whereType<ExportDirective>()) {
    final shown = directive.combinators.whereType<ShowCombinator>().expand((it) => it.shownNames).map((it) => it.name);
    final uri = directive.uri.stringValue!;
    if (shown.isEmpty) {
      throw StateError("export '$uri' names nothing it shows: every export of the library has a show");
    }

    final declarations = {
      for (final member in _parse('${File(library).parent.path}/$uri').declarations) ?_name(member): member,
    };
    for (final name in shown) {
      final declaration = declarations[name] ?? (throw StateError("export '$uri' shows $name, which it does not have"));
      lines.addAll(_describe(name, declaration));
    }
  }
  return '${lines.join('\n')}\n';
}

CompilationUnit _parse(String path) => parseString(content: File(path).readAsStringSync(), path: path).unit;

String? _name(CompilationUnitMember member) {
  if (member is ClassDeclaration) {
    return member.namePart.typeName.lexeme;
  }

  if (member is ExtensionTypeDeclaration) {
    return member.namePart.typeName.lexeme;
  }

  if (member is EnumDeclaration) {
    return member.namePart.typeName.lexeme;
  }

  if (member is MixinDeclaration) {
    return member.name.lexeme;
  }

  if (member is TypeAlias) {
    return member.name.lexeme;
  }

  if (member is FunctionDeclaration) {
    return member.name.lexeme;
  }

  return null;
}

List<String> _describe(String name, CompilationUnitMember declaration) {
  if (declaration is EnumDeclaration) {
    final header = _join([declaration.withClause, declaration.implementsClause]);
    return [
      'enum $name$header',
      for (final constant in declaration.body.constants) '  value ${constant.name.lexeme}',
      ..._sorted(name, declaration.body.members),
    ];
  }

  if (declaration is ClassDeclaration) {
    return [_classHeader(name, declaration), ..._members(name, declaration.body)];
  }

  if (declaration case ExtensionTypeDeclaration(namePart: final PrimaryConstructorDeclaration primary)) {
    final keyword = _keywords([primary.constKeyword]);
    final header = _join([primary.typeParameters, primary.formalParameters, declaration.implementsClause]);
    return ['extension type $keyword$name$header', ..._members(name, declaration.body)];
  }

  if (declaration is MixinDeclaration) {
    final header = _join([declaration.typeParameters, declaration.onClause, declaration.implementsClause]);
    return ['mixin $name$header', ..._members(name, declaration.body)];
  }

  if (declaration is TypeAlias) {
    return [_withoutEnd(declaration.toSource())];
  }

  if (declaration is FunctionDeclaration) {
    final function = declaration.functionExpression;
    final kind = _keywords([declaration.propertyKeyword]);
    final signature = _join([function.typeParameters, function.parameters]);
    return ['${_typeOf(declaration.returnType)}$kind$name$signature'];
  }

  throw UnsupportedError('${declaration.runtimeType} $name');
}

/// The class [name] as declared, such as `final class Shape extends ShapeDeclaration`.
String _classHeader(String name, ClassDeclaration declaration) {
  final modifiers = _keywords([
    declaration.abstractKeyword,
    declaration.sealedKeyword,
    declaration.baseKeyword,
    declaration.interfaceKeyword,
    declaration.finalKeyword,
  ]);
  final typeParameters = _join([declaration.namePart.typeParameters]);
  final clauses = _join([declaration.extendsClause, declaration.withClause, declaration.implementsClause]);
  return '${modifiers}class $name$typeParameters$clauses';
}

/// Each of [parts] that is written, as written: type parameters and parameters right after the name, a clause such as
/// `extends` after a space.
String _join(List<AstNode?> parts) => parts.nonNulls.map(_spaced).join();

String _spaced(AstNode part) {
  if (part is TypeParameterList) {
    return part.toSource();
  }

  if (part is FormalParameterList) {
    return part.toSource();
  }

  return ' ${part.toSource()}';
}

/// Each of [keywords] that is written, each before a space.
String _keywords(List<Token?> keywords) => keywords.nonNulls.map((it) => '${it.lexeme} ').join();

/// [source] without the `;` it ends in.
String _withoutEnd(String source) => source.endsWith(';') ? source.substring(0, source.length - 1) : source;

/// The public members of a class body, sorted.
List<String> _members(String owner, ClassBody body) =>
    _sorted(owner, body is BlockClassBody ? body.members : const <ClassMember>[]);

/// The public [members] of [owner], sorted by name, so that a diff of the API shows a member where it was.
List<String> _sorted(String owner, List<ClassMember> members) {
  final signatures = <Signature>[];
  for (final member in members) {
    final internal = member.metadata.any((it) => it.name.name == 'internal') ? '@internal ' : '';
    signatures.addAll([
      for (final (:name, :line) in _describeMember(owner, member)) (name: name, line: '$internal$line'),
    ]);
  }

  signatures.sort(_byName);
  return [for (final (name: _, :line) in signatures) '  $line'];
}

/// A member of the API: its name, by which it is sorted, and its signature.
typedef Signature = ({String name, String line});

int _byName(Signature a, Signature b) {
  final byName = a.name.compareTo(b.name);
  if (byName != 0) {
    return byName;
  }

  return a.line.compareTo(b.line);
}

/// The signature of [member] of [owner], when it is public: none for a private member, nor for one that is no
/// constructor, field or method.
List<Signature> _describeMember(String owner, ClassMember member) {
  if (member is ConstructorDeclaration) {
    return _constructor(owner, member);
  }

  if (member is FieldDeclaration) {
    return [
      for (final variable in member.fields.variables)
        if (!variable.name.lexeme.startsWith('_'))
          (name: variable.name.lexeme, line: '${_fieldPrefix(member)}${variable.name.lexeme}'),
    ];
  }

  if (member is MethodDeclaration) {
    return _method(member);
  }

  return const [];
}

List<Signature> _constructor(String owner, ConstructorDeclaration constructor) {
  final name = constructor.name?.lexeme ?? 'new';
  if (name.startsWith('_')) {
    return const [];
  }

  final keywords = _keywords([constructor.constKeyword, constructor.factoryKeyword]);
  // A constructor sorts before the members, as it is written before them.
  return [(name: '', line: '$keywords$owner.$name${constructor.parameters.toSource()}')];
}

/// `static`, `late`, `final` or `const`, and the type of the fields of [field].
String _fieldPrefix(FieldDeclaration field) {
  final fields = field.fields;
  return '${_keywords([field.staticKeyword, fields.lateKeyword, fields.keyword])}${_typeOf(fields.type)}';
}

List<Signature> _method(MethodDeclaration method) {
  final name = method.name.lexeme;
  if (name.startsWith('_')) {
    return const [];
  }

  final modifier = _keywords([method.modifierKeyword]);
  final kind = _keywords([method.propertyKeyword, method.operatorKeyword]);
  final parameters = method.parameters?.toSource() ?? '';
  return [(name: name, line: '$modifier${_typeOf(method.returnType)}$kind$name$parameters')];
}

/// [type] as written, and a space; nothing when it is not written.
String _typeOf(TypeAnnotation? type) => switch (type) {
  final type? => '${type.toSource()} ',
  null => '',
};
