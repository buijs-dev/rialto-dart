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

/// Reads bundled Rialto contracts for Dart code generators.
///
/// Validate and bundle the contract with the `rialto` CLI. Call [readDocument] on the bundle, handle
/// [DocumentResultUnreadable], then pass the root of the [DocumentResultRead] document to [Contract].
/// Check [Contract.faults] before generating code. Use [LocatedDocument.locate] to report each fault.
///
/// The reader checks the structure of types, shapes, mappings, operations and events. The CLI validates
/// references and rules between declarations. To resolve external references, load each source document
/// separately and register it with [Sources].
///
/// A code such as K2.1 or D3.5 in the documentation names the section of the
/// [Rialto specification](https://rialto.buijs.dev/) that gives the rule.
library;

// Each export names what it makes public, so that a new top-level declaration stays internal until it is added
// here. test/public_api.txt holds the whole public API, and test/public_api_test.dart checks it.
export 'src/domain/property_constraints.dart' show PropertyConstraints;
export 'src/contract/contract.dart' show Contract;
export 'src/contract/contract_fault.dart' show ContractFault, DeclarationMalformed;
export 'src/contract/contract_types.dart' show ContractTypes, ContractTypesPath;
export 'src/json/decimal_number.dart' show DecimalNumber;
export 'src/document/document_result.dart' show DocumentResult, DocumentResultRead, DocumentResultUnreadable;
export 'src/event/event.dart' show Event, EventDeclaration, EventMode, EventDeclarationMalformed;
export 'src/json/json_object.dart' show JsonObject;
export 'src/json/json_value.dart' show JsonValue;
export 'src/document/located_document.dart' show LocatedDocument;
export 'src/document/location.dart' show Location;
export 'src/mapping/mapping.dart'
    show
        MappingConverter,
        MappingConverterNulls,
        MappingConverterScope,
        MappingDuplicatePolicy,
        MappingSourceForm,
        MappingDeclarationMalformed,
        Mapping,
        MappingDeclaration,
        MappingDirection,
        MappingSource,
        MappingSourcePath,
        MappingProperty;
export 'src/operation/operation.dart'
    show
        OperationOutputList,
        Operation,
        OperationDeclaration,
        OperationOutput,
        OperationTransitionRule,
        OperationTransitionSelect,
        OperationSubject,
        OperationTransition,
        OperationOutputType,
        OperationDeclarationMalformed;
export 'src/domain/shape.dart'
    show
        ShapeCallerForm,
        ShapeDeclarationMalformed,
        Shape,
        ShapeCommand,
        ShapeDeclaration,
        ShapeProperty,
        ShapeRole,
        ShapeUpdateStrategy;
export 'src/contract/sources.dart' show LoadedSourceDocument, LoadedSource, Sources;
export 'src/query/tiebreaker.dart'
    show TiebreakerDeclarationMalformed, TiebreakerSortDirection, Tiebreaker, TiebreakerDeclaration;
export 'src/domain/type_expression.dart'
    show
        TypeExpressionList,
        TypeExpressionMap,
        TypeExpressionNamed,
        TypeExpressionScalar,
        TypeExpressionSet,
        TypeExpression;
export 'src/domain/property_declaration.dart'
    show PropertyDefaultPhase, PropertyCondition, PropertyDeclaration, PropertyDefault, PropertyRelation;
export 'src/domain/type_declaration.dart'
    show
        TypeDeclarationEntity,
        TypeDeclarationEnum,
        TypeDeclarationProjection,
        TypeDeclaration,
        TypeDeclarationUnion,
        TypeDeclarationMalformed,
        TypeDeclarationValue;
export 'src/document/yaml_document_reader.dart' show readDocument;
