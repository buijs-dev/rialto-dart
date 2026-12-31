# Changelog

All notable changes to `rialto_generator` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Read a bundled Rialto contract as a `Contract` with typed declarations for types, shapes, mappings, operations
  and events. Access other sections through `JsonObject`.
- Read YAML and JSON from files or strings with `readDocument`. Locate elements by JSON Pointer and resolve
  references to loaded source documents with `Sources.element`.
- Report unreadable documents with `DocumentResultUnreadable`. Collect faults in typed sections with
  `Contract.faults` and inspect individual malformed declarations through `DeclarationMalformed`.
- Read entities, values, enums, unions and projections, including values without data. Inspect property types,
  relations, defaults, rules and constraints, and the roles and additional constraints of shape properties.
- Preserve exact numeric values in documents, bounds and defaults. Read defaults as `JsonValue` and report
  non-JSON values such as NaN as faults.
- Resolve property paths with `ContractTypes`. Follow shape selections and account for nullable paths when
  resolving projection properties.
- Read mapping directions, source paths, converters and policies for individual properties. Report a property mapping
  without `source`, `custom`, `version` or `presence` as a fault. Accept every name for a property, such as
  `first-name`, as an external schema may use any.
- Parse type expressions with `TypeExpression.parse` and sort tiebreakers with `TiebreakerDeclaration.read`.
