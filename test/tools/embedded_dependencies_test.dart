// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:gg_local_package_dependencies/src/tools/embedded_dependencies.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  Directory fixture(String name) =>
      Directory(p.join('test', 'sample_folder', name));

  final messages = <String>[];
  setUp(messages.clear);

  group('embeddedDartDependencies', () {
    test('returns the dependencies of an example pointing back', () {
      // host/example: host (path), sampler, test (dev).
      // host/test/fixture and host/tool/vendored do not count.
      expect(
        embeddedDartDependencies(
          Directory(p.join(fixture('embedded').path, 'host')),
        ),
        ['host', 'sampler', 'test'],
      );
    });

    test('accepts a path without a trailing slash', () {
      expect(
        embeddedDartDependencies(
          Directory(p.join(fixture('embedded_cycle').path, 'core')),
        ),
        ['app', 'core'],
      );
    });

    test('returns nothing for a package without embedded packages', () {
      expect(
        embeddedDartDependencies(
          Directory(p.join(fixture('embedded').path, 'sampler')),
        ),
        isEmpty,
      );
    });

    test('skips unreadable manifests and reports them', () async {
      final d = await Directory.systemTemp.createTemp();
      addTearDown(() => d.delete(recursive: true));
      await Directory(p.join(d.path, 'broken')).create();
      await Directory(p.join(d.path, 'listed')).create();
      await File(p.join(d.path, 'broken', 'pubspec.yaml'))
          .writeAsString('name: [broken\n');
      await File(p.join(d.path, 'listed', 'pubspec.yaml'))
          .writeAsString('- not\n- a map\n');

      expect(embeddedDartDependencies(d, ggLog: messages.add), isEmpty);
      expect(messages, hasLength(2));
      expect(
        messages.any((m) => m.contains('Expected a map at the top level')),
        isTrue,
      );
    });

    test('skips unreadable manifests silently without a logger', () async {
      final d = await Directory.systemTemp.createTemp();
      addTearDown(() => d.delete(recursive: true));
      await Directory(p.join(d.path, 'broken')).create();
      await File(p.join(d.path, 'broken', 'pubspec.yaml'))
          .writeAsString('name: [broken\n');

      expect(embeddedDartDependencies(d), isEmpty);
    });
  });
}
