# gg_local_package_dependencies

gg_local_package_dependencies reads packages located in a local folder and creates a dependency graph.

`SortedProcessingList` — the list every gg ticket command works on — also
lists the git repositories without a manifest (no `pubspec.yaml`, no
`package.json` naming a package; e.g. a Helm chart) under their folder name.
They depend on nothing, nothing resolves to them, and a package of the same
name always wins. `Graph` takes them in only with
`includeGitOnlyRepos: true`; `ProcessingList` and the CLI command
`sorted-processing-list` list packages only.

A package also depends on every package of the folder it reaches through
packages outside the folder, as its package manager resolved them: Dart
packages from `.dart_tool/package_graph.json` (written by `dart pub get`),
TypeScript packages from `pnpm-lock.yaml` (version 9). Only regular and
optional dependencies count, dev dependencies do not. Such edges are listed
in `Node.indirectDependencies`. When a cycle has to be cut, a dev edge goes
first, an indirect edge only when no dev edge is left; a cycle of declared
regular dependencies stays an error.
