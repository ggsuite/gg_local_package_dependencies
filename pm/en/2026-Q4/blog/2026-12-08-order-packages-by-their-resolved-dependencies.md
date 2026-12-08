<!--
@license
Copyright (c) ggsuite

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Order packages by the dependencies they resolve

## Motivation

- The processing order lists the packages of a folder dependencies first.
  Until now it knew only the edges the manifests declare.
- A package can reach another package of the folder through packages that
  are not part of the folder. Its manifest does not name that package, so
  the order put the two in any sequence.
- Whoever builds or releases in that order then builds a package against an
  old version of a package it needs at runtime.

```mermaid
graph LR
  app -->|declared| bridge["bridge (outside)"]
  bridge -->|resolved| leaf
  app -.->|new indirect edge| leaf
```

## Strategy

- Read what the package manager resolved: it knows the whole tree, the
  packages outside the folder included.
- Follow the regular dependencies only; dev dependencies and what only
  they pull in do not order a release.
- End the walk at the packages of the folder: their own dependencies are
  edges of their own.
- Match resolved names only against the manifest names of the same
  language, never against folder names.
- Keep the new edges cuttable, so a resolution that is out of date cannot
  turn into a hard error.

## Read the resolved dependencies

- Dart: `.dart_tool/package_graph.json`, written by `dart pub get`, walked
  from the regular dependencies of the root.
- TypeScript: `pnpm-lock.yaml` of version 9, walked from
  `importers['.']` through `snapshots`, optional dependencies included.
- A dependency without a snapshot, e.g. one linked to a local folder,
  counts; the walk ends there.
- A missing file adds nothing. A file that cannot be read adds nothing
  either and is reported.

## Add the indirect edges

- Every edge found this way lands in `Node.dependencies` and is listed in
  the new `Node.indirectDependencies`.
- A target the manifest declares as a dev dependency but the package also
  reaches at runtime counts as indirect, not as dev-only.

## Cut cycles in a fixed order

- A cycle is cut at a dev edge first: it is the weakest constraint.
- An indirect edge is cut only when no dev edge is left in the cycle, and
  the log says `Broke indirect dependency`.
- A cycle of declared regular edges stays an error.
- The remaining cycle is found with one linear walk; the former check
  walked every path and grew exponentially with the depth of the graph.

## Dependency updates

- New dependency `yaml` to read `pnpm-lock.yaml`.

## Open Points

- Lock files of npm, yarn and pnpm before version 9 are not read; their
  packages keep the declared edges only.
- A resolution is trusted as it is; a stale `package_graph.json` is not
  detected.
