# rialto-dart
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/rialto-dart?color=black)](https://github.com/buijs-dev/rialto-dart/blob/main/LICENSE)
[![codecov](https://codecov.io/gh/buijs-dev/rialto-dart/branch/develop/graph/badge.svg)](https://codecov.io/gh/buijs-dev/rialto-dart)
[![CodeScene Average Code Health](https://codescene.io/projects/88811/status-badges/average-code-health)](https://codescene.io/projects/88811)
[![CodeScene System Mastery](https://codescene.io/projects/88811/status-badges/system-mastery)](https://codescene.io/projects/88811)

[rialto_generator](packages/rialto_generator/README.md) reads bundled [Rialto](https://rialto.buijs.dev/)
contracts for Dart code generators. The package README includes installation instructions and a runnable example.

## Local checks

Use the Dart SDK pinned in [mise.toml](mise.toml). From the repository root, run

```sh
dart pub get
dart format --set-exit-if-changed --output none .
dart analyze --fatal-infos
cd packages/rialto_generator
dart test
dart run example/example.dart
dart pub publish --dry-run
```

## Publishing rialto_generator

Only `packages/rialto_generator` is published. Keep release notes under `## [Unreleased]` in the
[package changelog](packages/rialto_generator/CHANGELOG.md) during development. A dry run can warn about
the missing version heading at this stage.

A tag such as `rialto_generator-v1.0.0` on `develop` starts
[Prepare Release](.github/workflows/prepare-release.yml). It sets the package version and moves the notes
under a dated version heading. Merge the preparation pull request into `develop` with a merge commit.

For the **first publication**, use a clean checkout of the prepared release on `develop` before merging the
release pull request into `main`. Run the checks above and review the archive listing. From the package directory,
run `dart pub publish` interactively. Then configure
[automated publishing](https://dart.dev/tools/pub/automated-publishing) on pub.dev for `buijs-dev/rialto-dart`
with tag pattern `rialto_generator-v{{version}}` and GitHub environment `pub.dev`.

Merge the release pull request into `main` with a merge commit. [Publish Release](.github/workflows/publish-release.yml)
moves the tag to the merge commit and creates the GitHub release. It skips the upload if the version is already
on pub.dev and publishes subsequent versions automatically.

## License

See [LICENSE](LICENSE) and [NOTICE](NOTICE) for the Apache License 2.0 and attribution.
