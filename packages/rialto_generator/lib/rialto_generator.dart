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

/// The generator library of Rialto for Dart: what a generator written in Dart needs to read a contract that the
/// `rialto` command line has validated and bundled. It does not validate.
///
/// A code such as K2.1 or R1.7 in the documentation names the section of the
/// [Rialto specification](https://rialto.buijs.dev/) that gives the rule.
library;

// Each export names what it makes public, so that a new top-level declaration stays internal until it is added
// here. test/public_api_test.dart holds the whole public API.
export 'src/contract.dart' show Contract;
export 'src/contract_fault.dart' show ContractFault, Malformed;
export 'src/contract_types.dart' show ContractTypes, ResolvedPath;
export 'src/decimal_number.dart' show DecimalNumber;
export 'src/document_result.dart' show DocumentResult, ReadDocument, UnreadableDocument;
export 'src/events.dart' show Event, EventDeclaration, EventMode, MalformedEvent;
export 'src/json_object.dart' show JsonObject;
export 'src/located_document.dart' show LocatedDocument;
export 'src/location.dart' show Location;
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
export 'src/shapes.dart' show Shape, ShapeDeclaration, ShapeProperty, ShapeRole, MalformedShape;
export 'src/sources.dart' show DocumentSource, LoadedSource, Sources;
export 'src/tiebreaker.dart' show MalformedTiebreaker, SortDirection, Tiebreaker, TiebreakerDeclaration;
export 'src/type_expression.dart' show ListType, MapType, NamedType, ScalarType, SetType, TypeExpression;
export 'src/types.dart'
    show
        EntityType,
        EnumType,
        ProjectionType,
        PropertyDeclaration,
        TypeDeclaration,
        UnionType,
        MalformedType,
        ValueType;
export 'src/yaml_document_reader.dart' show readDocument;
