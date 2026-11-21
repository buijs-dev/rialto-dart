# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Towards 1.0.0, built in slices. This section holds slice 0, the foundation: the model of the contract format.

### Added

- The workspace: `rialto_generator`, and the recommended lints with `--fatal-infos`; an if statement or a loop
  always has braces, with its body on a line of its own.
- `rialto_generator`, the generator library: what a generator written in Dart needs to read a contract that the
  `rialto` command line has validated and bundled. It does not validate.
  - `Contract`: a contract as plain values, with typed access to its sections; `Operation`, with the forms of
    `output` and `subject`, and `Tiebreaker`;
  - `TypeExpression`: a parsed type expression;
  - `ContractTypes`: the properties of types and shapes, following a projection or a shape to its source;
  - `LocatedDocument`: YAML and JSON with the file, line and column of every element by JSON Pointer, and
    `Location`;
  - `Sources` and `DocumentSource`: the OpenAPI and AsyncAPI documents of a contract.
- CI: formatting, analysis, tests and coverage.
