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

/// Reads a Rialto contract into typed Dart values, so that a code generator written in Dart can work from it.
///
/// The `rialto` command line validates a contract and bundles it into one document. Read that document with
/// `readDocument`, wrap its root in a [Contract], and check [Contract.faults] before generating: when it is empty,
/// every type, shape, operation, event and mapping is in its typed form. The documents of the contract's sources,
/// such as an OpenAPI file, are read the same way and resolved through [Sources].
///
/// This library checks the form that the JSON Schema of the contract format gives each key it reads, and reports a
/// declaration that breaks it as malformed, with every fault, instead of throwing. What needs the whole contract,
/// such as whether a name refers to a type that exists, it leaves to the command line, which has validated it.
///
/// A code such as K2.1 or D3.5 in the documentation names the section of the
/// [Rialto specification](https://rialto.buijs.dev/) that gives the rule.
library;

// Each export names what it makes public, so that a new top-level declaration stays internal until it is added
// here. test/public_api.txt holds the whole public API, and test/public_api_test.dart checks it.
export 'src/constraints.dart' show Constraints;
export 'src/contract.dart' show Contract;
export 'src/contract_fault.dart' show ContractFault, Malformed;
export 'src/contract_types.dart' show ContractTypes, ResolvedPath;
export 'src/decimal_number.dart' show DecimalNumber;
export 'src/document_result.dart' show DocumentResult, ReadDocument, UnreadableDocument;
export 'src/events.dart' show Event, EventDeclaration, EventMode, MalformedEvent;
export 'src/json_object.dart' show JsonObject;
export 'src/json_value.dart' show JsonValue;
export 'src/located_document.dart' show LocatedDocument;
export 'src/location.dart' show Location;
export 'src/mappings.dart'
    show
        Converter,
        ConverterNulls,
        ConverterScope,
        DuplicatePolicy,
        FormSource,
        MalformedMapping,
        Mapping,
        MappingDeclaration,
        MappingDirection,
        MappingSource,
        PathSource,
        PropertyMapping;
export 'src/operations.dart'
    show
        ListOutput,
        Operation,
        OperationDeclaration,
        OperationOutput,
        RuleTransition,
        SelectTransition,
        Subject,
        Transition,
        TypeOutput,
        MalformedOperation;
export 'src/shapes.dart'
    show CallerForm, MalformedShape, Shape, ShapeCommand, ShapeDeclaration, ShapeProperty, ShapeRole, UpdateStrategy;
export 'src/sources.dart' show DocumentSource, LoadedSource, Sources;
export 'src/tiebreaker.dart' show MalformedTiebreaker, SortDirection, Tiebreaker, TiebreakerDeclaration;
export 'src/type_expression.dart' show ListType, MapType, NamedType, ScalarType, SetType, TypeExpression;
export 'src/types.dart'
    show
        DefaultPhase,
        EntityType,
        EnumType,
        ProjectionType,
        PropertyCondition,
        PropertyDeclaration,
        PropertyDefault,
        Relation,
        TypeDeclaration,
        UnionType,
        MalformedType,
        ValueType;
export 'src/yaml_document_reader.dart' show readDocument;
