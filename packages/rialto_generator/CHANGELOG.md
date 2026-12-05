# Changelog

All notable changes to `rialto_generator` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Read a Rialto contract that the `rialto` command line validated and bundled, with its types, shapes, operations and
  events as typed values.
- Read the YAML and JSON documents of a contract and its sources, with the file, line and column of every element.
- Report faulty input as a malformed declaration with every fault, instead of throwing.
- Read the domain profile typed: what an entity, value, enum or union declares besides its kind, every key of a
  property and of a property of a shape, and the constraints of both.
- Read the entries of `mappings` typed, with the source path, converter and policies of each property.
- Check the form that the JSON Schema of the contract format gives each key that is read: names, paths and references,
  the range of numbers, lists without duplicates and with enough elements, and keys that only go with certain others.
  A declaration that breaks one of these rules is malformed.
- Read the value of a default as a `JsonValue`; a value that is not JSON, such as NaN, is a fault.
- Read a value without `wraps` and `properties` as a value without data, such as the variant of a union that carries
  nothing (K2.8).
- Give the properties of a shape, and resolve a path through it, by the properties the shape selects.
- Give the properties of a projection as nullable when their path may meet null (`PropertyDeclaration.asNullable`).
