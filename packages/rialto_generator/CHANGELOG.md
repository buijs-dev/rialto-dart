# Changelog

All notable changes to `rialto_generator` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Read a Rialto contract that the `rialto` command line validated and bundled: types, shapes, operations and events
  as typed values.
- Read the YAML and JSON documents of a contract and its sources, with the file, line and column of every element.
- Report faulty input as malformed, with every fault, instead of throwing.
