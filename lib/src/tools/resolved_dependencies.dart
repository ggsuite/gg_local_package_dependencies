// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:convert';
import 'dart:io';

import 'package:gg_console_colors/gg_console_colors.dart';
import 'package:gg_log/gg_log.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

// The two functions below find the packages a package reaches through
// packages that are not part of the folder: the manifest does not show such
// an edge, the dependencies the package manager resolved do.
//
// Both walk the regular dependencies only: a dev dependency and whatever
// only it pulls in is left out; a cycle back may return the package itself.
// The walk ends at every name in `stopAt` — the packages of the folder, whose
// own dependencies are edges of their own — and returns such a name without
// going through it.
//
// A missing file contributes nothing, e.g. before the first install. A file
// that cannot be read contributes nothing either and is reported to `ggLog`.

/// Returns the packages the Dart package in [dir] reaches through regular
/// dependencies, read from `.dart_tool/package_graph.json` as written by
/// `dart pub get`.
Set<String> resolvedDartDependencies(
  Directory dir, {
  Set<String> stopAt = const {},
  GgLog? ggLog,
}) => _readResolved(
  File(p.join(dir.path, '.dart_tool', 'package_graph.json')),
  ggLog,
  (content) {
    final json = jsonDecode(content) as Map<String, dynamic>;
    final roots = (json['roots'] as List<dynamic>).cast<String>();
    final dependenciesOf = {
      for (final package in json['packages'] as List<dynamic>)
        (package as Map<String, dynamic>)['name'] as String:
            ((package['dependencies'] as List<dynamic>?) ?? const <dynamic>[])
                .cast<String>(),
    };

    return _reachable(
      start: [for (final root in roots) ...?dependenciesOf[root]],
      next: (name) => stopAt.contains(name)
          ? const <String>[]
          : dependenciesOf[name] ?? const <String>[],
    );
  },
);

/// Returns the packages the TypeScript package in [dir] reaches through
/// regular and optional dependencies, read from a `pnpm-lock.yaml` of
/// version 9.
///
/// The lock file keys every resolved package as `<name>@<version>` in
/// `snapshots` and lists the `<name>: <version>` pairs it depends on, so the
/// walk goes from key to key. A dependency without a snapshot, e.g. one
/// resolved to a local folder (`link:`), counts, the walk ends there.
Set<String> resolvedPnpmDependencies(
  Directory dir, {
  Set<String> stopAt = const {},
  GgLog? ggLog,
}) => _readResolved(File(p.join(dir.path, 'pnpm-lock.yaml')), ggLog, (content) {
  final lock = loadYaml(content) as YamlMap;
  final importer = (lock['importers'] as YamlMap)['.'] as YamlMap;
  final snapshots = (lock['snapshots'] as YamlMap?) ?? YamlMap();

  // `<name>@<version>` of the regular dependencies of [entry]. The importer
  // writes `{specifier, version}` per dependency, a snapshot the version.
  Iterable<String> keysOf(YamlMap? entry) sync* {
    for (final section in const ['dependencies', 'optionalDependencies']) {
      final deps = entry?[section] as YamlMap?;
      for (final MapEntry(:key, :value) in deps?.entries ?? const []) {
        final version = value is YamlMap ? value['version'] : value;
        yield '$key@$version';
      }
    }
  }

  final keys = _reachable(
    start: keysOf(importer),
    next: (key) => stopAt.contains(_nameOf(key))
        ? const <String>[]
        : keysOf(snapshots[key] as YamlMap?),
  );
  return {for (final key in keys) _nameOf(key)};
});

/// Parses [file] with [parse]: nothing when it is missing, nothing and a
/// note to [ggLog] when it cannot be read.
Set<String> _readResolved(
  File file,
  GgLog? ggLog,
  Set<String> Function(String content) parse,
) {
  if (!file.existsSync()) {
    return <String>{};
  }
  try {
    return parse(file.readAsStringSync());
  } catch (e) {
    ggLog?.call(yellow('Ignored the unreadable ${file.path}: $e'));
    return <String>{};
  }
}

/// The package name of a `<name>@<version>` key; a scoped name starts with
/// `@` itself.
String _nameOf(String key) => key.substring(0, key.indexOf('@', 1));

/// All values reachable from [start] by following [next], [start] included.
Set<String> _reachable({
  required Iterable<String> start,
  required Iterable<String> Function(String) next,
}) {
  final result = <String>{};
  final open = [...start];
  while (open.isNotEmpty) {
    final value = open.removeLast();
    if (result.add(value)) {
      open.addAll(next(value));
    }
  }
  return result;
}
