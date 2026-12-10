<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Order packages by the dependencies of their embedded packages

## Motivation

- A Dart package often carries an embedded package of its own: an
  `example/` app with a `pubspec.yaml` that points back at the package
  through a `path` dependency.
- The embedded package is developed, tested and released together with
  its host. Whatever it depends on has to be processed before the host.
- The host's manifest does not show these dependencies. The graph ordered
  the host by its own manifest only, and two packages that do not know of
  each other fall back to the order of their names. A host could therefore
  come before a package its example needs.
- The resolved `.dart_tool/package_graph.json` only shows them after
  `dart pub get`, and only when the embedded package is a member of the
  host's pub workspace. The order must not hinge on either.

## Strategy

- Read the manifests of the embedded packages directly from disk; they
  are always there, unlike a resolution.
- Treat their dependencies as dev edges of the host: they order the graph,
  but an example that uses a package building on its host closes a cycle,
  and such a cycle must be cut, not reported as an error.
- Find embedded packages the way pub workspaces do: a folder below the
  host whose `pubspec.yaml` points back at it.
- Never search where fixtures, sources or build output live.

## Implementation: finding the embedded packages

- `embeddedDartDependencies` in `lib/src/tools/embedded_dependencies.dart`
  walks the folders below a Dart package.
- Hidden folders and `android`, `bin`, `build`, `coverage`, `doc`, `ios`,
  `lib`, `linux`, `macos`, `node_modules`, `test`, `web`, `windows` are
  skipped. A test fixture may depend on its package on purpose without
  being part of it.
- A `pubspec.yaml` counts only if its `dependencies` or `dev_dependencies`
  point back at the host through `path`. A vendored package is ignored.
- It returns the names of both the regular and the dev dependencies of
  every embedded package.
- An unreadable `pubspec.yaml` is skipped and reported to the log, like an
  unreadable resolution file.

## Implementation: wiring the edges

- `Graph` resolves the names against the Dart packages of the folder only,
  never against folder names.
- The edges join `Node.devOnlyDependencies`. A name the host declares
  itself, or reaches at runtime, keeps its stronger kind.
- `Node.embeddedDependencies` lists the edges that come from embedded
  packages alone.
- When such an edge closes a cycle, it is cut like a dev edge, and the log
  says so: `Broke embedded dependency core -> app to resolve a cycle.`

## Result

```mermaid
flowchart LR
  sampler --> host_example
  host_example -. path .-> host
  sampler == embedded edge ==> host
```

- `host` sorts before `sampler` by name. Since `host/example` depends on
  `sampler`, `SortedProcessingList` now lists `sampler` first, with no
  `dart pub get` and no pub workspace needed.
- New fixtures: `test/sample_folder/embedded/` and
  `test/sample_folder/embedded_cycle/`.

## Open Points

- TypeScript packages are not searched for embedded packages yet.
