// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:convert';
import 'dart:io';

import 'package:gg_local_package_dependencies/gg_local_package_dependencies.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('resolvedDependencies', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('resolved_dependencies_');
    });

    tearDown(() {
      dir.deleteSync(recursive: true);
    });

    void writeGraph(String content) {
      final file = File(p.join(dir.path, '.dart_tool', 'package_graph.json'))
        ..createSync(recursive: true);
      file.writeAsStringSync(content);
    }

    test('returns the packages reached through regular dependencies', () {
      writeGraph(
        jsonEncode({
          'roots': ['app'],
          'configVersion': 1,
          'packages': [
            {
              'name': 'app',
              'dependencies': ['bridge'],
              'devDependencies': ['tool'],
            },
            {
              'name': 'bridge',
              'dependencies': ['leaf', 'app'],
            },
            {'name': 'leaf'},
            {
              'name': 'tool',
              'dependencies': ['dev_leaf'],
            },
            {'name': 'dev_leaf', 'dependencies': <String>[]},
          ],
        }),
      );

      expect(resolvedDependencies(dir), {'bridge', 'leaf'});
    });

    test('returns nothing without a resolved graph', () {
      expect(resolvedDependencies(dir), isEmpty);
    });

    test('returns nothing for an unreadable graph', () {
      writeGraph('{"roots": 1}');
      expect(resolvedDependencies(dir), isEmpty);
    });
  });
}
