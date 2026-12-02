# gg_local_package_dependencies

gg_local_package_dependencies reads packages located in a local folder and creates a dependency graph.

`SortedProcessingList` — the list every gg ticket command works on — also
lists the git repositories without a manifest (no `pubspec.yaml`, no
`package.json` naming a package; e.g. a Helm chart) under their folder name.
They depend on nothing, nothing resolves to them, and a package of the same
name always wins. `Graph` takes them in only with
`includeGitOnlyRepos: true`; `ProcessingList` and the CLI command
`sorted-processing-list` list packages only.
