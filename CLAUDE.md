# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Dart CLI + library that scans a folder containing sibling packages, builds a local dependency graph between them, and exposes it either as a tree or as a flat processing order. Supports Dart (`pubspec.yaml`) and TypeScript/JavaScript (`package.json`) packages side-by-side.

## Commands

Dart SDK `>=3.8.1 <4.0.0`.

- Install deps: `dart pub get`
- Analyze: `dart analyze`
- Format: `dart format .`
- Run all tests: `dart test`
- Run one test file: `dart test test/commands/graph_test.dart`
- Run a single test by name: `dart test -N "<substring of test name>"`
- Coverage: `dart test --coverage=coverage`
- Run the CLI locally: `dart run bin/gg_local_package_dependencies.dart <subcommand> -i <dir>`
  - Subcommands: `graph`, `processingList`, `sortedProcessingList`

`check.yaml` declares which gates run under the repo's `gg` tooling (`analyze`, `format`, `tests` enabled; `pana` disabled).

## Architecture

Entry point `bin/gg_local_package_dependencies.dart` wires `GgCommandRunner` (from `gg_args`) to the root `GgLocalPackageDependencies` command, which registers three subcommands: `Graph`, `ProcessingList`, `SortedProcessingList`. Each extends `DirCommand<T>` from `gg_args`, so every subcommand takes `-i <input-directory>` and is invoked via `exec({directory, ggLog})`.

Graph construction (`lib/src/commands/graph.dart`) is the core:

1. Enumerate the candidate directories (`packageCandidateDirs`): the immediate subdirectories of the input folder, plus the children of every immediate subdirectory that is a *grouping folder* — a visible directory that is neither a package nor a git repository. This makes the organization-folder layout `<workspace>/<org>/<repo>` transparent while a repository is never descended into, so packages nested inside a repo (`example/`, test fixtures, `node_modules`) never become nodes of their own — an `example/` only contributes edges to its host (step 4). Fixtures: `test/sample_folder_orgs/`.
2. For each dir, ask every registered `PackageLanguage` whether it owns the dir (`isPackageDirectory`); **all** matching languages contribute a manifest, so a cross-language repo (e.g. a Dart + TypeScript bridge with both `pubspec.yaml` and `package.json`) yields one node carrying multiple manifests. This is the extension point for new languages.
3. Load a `PackageManifest` per matching language (name + local deps + dev deps + the repository it declares); the first language stays primary. npm-scoped names are kept in full (`@scope/pkg`), so different scopes are distinct. When two folders claim one name, **both** paths are reported — kept and ignored — and the one that sits in the folder its own `repositoryUrl` names wins, whatever the path order is. That folder mismatch is the tell of a repository rename: the platform keeps redirecting the former name, so cloning it still succeeds and leaves a second checkout behind; the message says so only when the ignored folder actually names another repository, never for two unrelated packages that merely share a name.
   With `includeGitOnlyRepos` (the default of `SortedProcessingList`, i.e. every ticket command), a dir no language owns but `isGitOnlyRepo` accepts (`.git`, no `pubspec.yaml`, no `package.json` naming a package) becomes a node named after its folder (`GitOnlyPackageManifest`, `Node.isGitOnly`). These nodes are added after all packages and stay out of the alias index — nothing can depend on them — and a package or an earlier git-only repo claiming the folder name wins.
4. Cross-link nodes: for each declared dep/dev-dep, if the name matches another discovered node, wire it into both `Node.dependencies` and the counterpart's `Node.dependents`.
   A package also gets an edge to every node it reaches only through packages outside the folder (`lib/src/tools/resolved_dependencies.dart`): `resolvedDartDependencies` walks the regular dependencies in `.dart_tool/package_graph.json`, `resolvedPnpmDependencies` those of `pnpm-lock.yaml` v9 (`importers['.']` through `snapshots`); dev dependencies and what only they pull in stay out. The walk ends at the packages of the folder (`stopAt`), and resolved names are matched against the manifest names of their own language only, never against folder names. Such edges land in `Node.indirectDependencies` (a dev-declared target that is also reached at runtime counts as indirect, not dev-only). Cycles: a dev edge is cut first, an indirect edge only when no dev edge is left; a cycle of declared regular edges is an error (`_findCycle`). An unreadable file is logged and adds nothing. Fixtures: `test/sample_folder/indirect*/`, `test/sample_folder_ts/indirect/`, `test/sample_folder_resolved/` (their `.dart_tool/` is re-included in `.gitignore`).
   A Dart package also gets a dev edge to every dependency of its *embedded packages* (`lib/src/tools/embedded_dependencies.dart`): folders below it whose `pubspec.yaml` points back at it through `path`, e.g. `example/`. Read straight from the manifests, so no `dart pub get` or pub workspace is needed; hidden folders and `test`, `lib`, `bin`, `doc`, build and platform folders are skipped. Names resolve against Dart manifest names only. Edges only an embedded package declares are listed in `Node.embeddedDependencies` and cut like dev edges ("Broke embedded dependency …"). Fixtures: `test/sample_folder/embedded*/`; unreadable manifests are created in a temp dir by the test, never committed.
5. Return the map of **root** nodes (nodes with no dependents). `_printNode` recursively prints the tree; circular dependencies are detected and raised as errors.

`ProcessingList` and `SortedProcessingList` consume the same graph to produce flat build orders (dependencies before dependents).

The language abstraction lives in `lib/src/tools/package_manifest.dart`:

- `PackageLanguage` — detects + loads a manifest for a directory.
- `PackageManifest` — language-agnostic view exposing `name`, `dependencies`, `devDependencies`.
- Concrete implementations: `DartPackageLanguage` / `DartPackageManifest` (uses `pubspec_parse`), `TypeScriptPackageLanguage` / `TypeScriptPackageManifest` (decodes `package.json`).

To add a new language: implement both interfaces and register it by passing a `languages:` list to `Graph()` (the default list in the constructor defines priority order).

The public library surface is `lib/gg_local_package_dependencies.dart`, which re-exports the root command, the three subcommands, `Node`, and `PackageManifest`. Consumers use it programmatically in addition to the CLI.

## Tests

Fixture-based. `test/sample_folder/` (Dart) and `test/sample_folder_ts/` (TypeScript) each contain `plain/`, `hierarchical/`, `dev/`, `duplicates/`, and `circular/` subtrees that graph/processing tests run against. When touching graph logic, add or adjust a fixture under the relevant scenario folder rather than inventing ad-hoc test dirs.

<!-- helix:claude_md:start -->
<!-- helix:claude_md:end -->
