// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:gg_local_package_dependencies/src/tools/resolved_dependencies.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  Directory fixture(String name) =>
      Directory(p.join('test', 'sample_folder_resolved', name));

  final messages = <String>[];
  setUp(messages.clear);

  group('resolvedDartDependencies', () {
    test('returns the packages reached through regular dependencies', () {
      expect(resolvedDartDependencies(fixture('dart')), {
        'app',
        'bridge',
        'leaf',
        'local',
        'behind_local',
      });
    });

    test('ends the walk at the names to stop at', () {
      expect(resolvedDartDependencies(fixture('dart'), stopAt: {'local'}), {
        'app',
        'bridge',
        'leaf',
        'local',
      });
    });

    test('returns nothing without a resolved graph', () {
      expect(resolvedDartDependencies(fixture('unresolved')), isEmpty);
    });

    test('reports an unreadable graph and returns nothing', () {
      expect(
        resolvedDartDependencies(fixture('broken'), ggLog: messages.add),
        isEmpty,
      );
      expect(messages.single, contains('Ignored the unreadable'));
      expect(messages.single, contains('package_graph.json'));
    });
  });

  group('resolvedPnpmDependencies', () {
    test('returns the packages reached through regular and optional '
        'dependencies', () {
      expect(resolvedPnpmDependencies(fixture('pnpm')), {
        '@scope/bridge',
        'linked',
        'local',
        'behind_local',
        'leaf',
        '@scope/optional_leaf',
        'extra',
      });
    });

    test('ends the walk at the names to stop at', () {
      expect(
        resolvedPnpmDependencies(fixture('pnpm'), stopAt: {'local'}),
        isNot(contains('behind_local')),
      );
    });

    test('returns nothing without a lock file', () {
      expect(resolvedPnpmDependencies(fixture('unresolved')), isEmpty);
    });

    test('reports an unreadable lock file and returns nothing', () {
      expect(
        resolvedPnpmDependencies(fixture('broken'), ggLog: messages.add),
        isEmpty,
      );
      expect(messages.single, contains('pnpm-lock.yaml'));
    });
  });
}
