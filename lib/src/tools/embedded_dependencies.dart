// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:gg_console_colors/gg_console_colors.dart';
import 'package:gg_log/gg_log.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

// An embedded package is a Dart package inside another one - typically an
// `example/` app - whose `pubspec.yaml` points back at the package it lives
// in through a `path` dependency. pub resolves it on its own, but it is
// developed, tested and released together with its host package: whatever
// it depends on has to be released before the host.
//
// The host's manifest does not show these dependencies, and the resolved
// `.dart_tool/package_graph.json` only does after `dart pub get` and only
// when the embedded package is a member of the host's pub workspace. The
// manifests themselves are always there, so they are read directly.

/// Directory names never searched for embedded packages: sources, build
/// output, generated docs, the platform folders of a Flutter app, installed
/// node packages - and tests, whose fixtures may depend on the package on
/// purpose without being part of it. Hidden directories are skipped too.
const Set<String> embeddedPackageSkippedDirNames = <String>{
  'android',
  'bin',
  'build',
  'coverage',
  'doc',
  'ios',
  'lib',
  'linux',
  'macos',
  'node_modules',
  'test',
  'web',
  'windows',
};

/// Returns the names of the regular and dev dependencies declared by the
/// packages embedded in the Dart package in [dir].
///
/// An embedded package is a folder below [dir] whose `pubspec.yaml` depends
/// on [dir] through a `path` dependency. A `pubspec.yaml` that does not point
/// back - a vendored package, a fixture - is none. The returned names are
/// sorted and include the host package, which every embedded package
/// depends on. A `pubspec.yaml` that
/// cannot be read contributes nothing and is reported to [ggLog].
List<String> embeddedDartDependencies(Directory dir, {GgLog? ggLog}) {
  final host = p.normalize(dir.absolute.path);
  final result = <String>{};
  final pending = <Directory>[dir];

  while (pending.isNotEmpty) {
    final current = pending.removeLast();
    for (final entity in current.listSync(followLinks: false)) {
      if (entity is! Directory) {
        continue;
      }
      final name = p.basename(entity.path);
      if (name.startsWith('.') ||
          embeddedPackageSkippedDirNames.contains(name)) {
        continue;
      }
      pending.add(entity);

      final file = File(p.join(entity.path, 'pubspec.yaml'));
      if (!file.existsSync()) {
        continue;
      }

      final Map<dynamic, dynamic> pubspec;
      try {
        final yaml = loadYaml(file.readAsStringSync());
        if (yaml is! Map) {
          throw const FormatException('Expected a map at the top level.');
        }
        pubspec = yaml;
      } catch (e) {
        ggLog?.call(yellow('Ignored the unreadable ${file.path}: $e'));
        continue;
      }

      final entries = _dependencyEntries(pubspec).toList();
      final pointsBack = entries.any((entry) {
        final value = entry.value;
        final path = value is Map ? value['path'] : null;
        return path is String &&
            p.equals(p.normalize(p.join(entity.absolute.path, path)), host);
      });
      if (!pointsBack) {
        continue;
      }

      for (final entry in entries) {
        result.add('${entry.key}');
      }
    }
  }

  return result.toList()..sort();
}

/// The entries of the `dependencies` and `dev_dependencies` of [pubspec].
Iterable<MapEntry<dynamic, dynamic>> _dependencyEntries(
  Map<dynamic, dynamic> pubspec,
) sync* {
  for (final section in const <String>['dependencies', 'dev_dependencies']) {
    final dependencies = pubspec[section];
    if (dependencies is Map) {
      yield* dependencies.entries;
    }
  }
}
