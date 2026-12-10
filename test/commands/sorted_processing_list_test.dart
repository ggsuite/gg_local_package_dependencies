// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:gg_local_package_dependencies/gg_local_package_dependencies.dart';
import 'package:path/path.dart';
import 'package:test/test.dart';

void main() {
  group('SortedProcessingList', () {
    final d = Directory(join('test', 'sample_folder', 'hierarchical'));
    final dPlain = Directory(join('test', 'sample_folder', 'plain'));

    final dTs = Directory(join('test', 'sample_folder_ts', 'hierarchical'));
    final dPlainTs = Directory(join('test', 'sample_folder_ts', 'plain'));

    late SortedProcessingList sortedProcessingList;
    final messages = <String>[];
    final ggLog = messages.add;
    late CommandRunner<void> runner;

    // .........................................................................
    setUp(() async {
      expect(await d.exists(), isTrue);
      expect(await dTs.exists(), isTrue);
      messages.clear();
      runner = CommandRunner<void>('test', 'test');
      sortedProcessingList = SortedProcessingList(ggLog: ggLog);
      runner.addCommand(sortedProcessingList);
    });

    group('main cases', () {
      group('should return a sorted processing list of all dart packages '
          'in a folder', () {
        test('programmatically', () async {
          final result = await sortedProcessingList.get(
            directory: d,
            ggLog: ggLog,
          );
          expect(result.length, 7);
          final names = result.map((e) => e.name).toList();
          expect(names, [
            'pack011',
            'pack012',
            'pack01',
            'pack02',
            'pack031',
            'pack03',
            'pack0',
          ]);
        });

        test('via CLI', () async {
          await runner.run(['sorted-processing-list', '-i', d.path]);
          expect(messages.length, 7);
          expect(messages[0], 'pack011');
          expect(messages[1], 'pack012');
          expect(messages[2], 'pack01');
          expect(messages[3], 'pack02');
          expect(messages[4], 'pack031');
          expect(messages[5], 'pack03');
          expect(messages[6], 'pack0');
        });

        test('programmatically TypeScript', () async {
          final result = await sortedProcessingList.get(
            directory: dTs,
            ggLog: ggLog,
          );
          expect(result.length, 7);
          final names = result.map((e) => e.name).toList();
          expect(names, [
            'pack011',
            'pack012',
            'pack01',
            'pack02',
            'pack031',
            'pack03',
            'pack0',
          ]);
        });

        test('via CLI TypeScript', () async {
          await runner.run(['sorted-processing-list', '-i', dTs.path]);
          expect(messages.length, 7);
          expect(messages[0], 'pack011');
          expect(messages[1], 'pack012');
          expect(messages[2], 'pack01');
          expect(messages[3], 'pack02');
          expect(messages[4], 'pack031');
          expect(messages[5], 'pack03');
          expect(messages[6], 'pack0');
        });
      });
    });

    group('git-only repos', () {
      late Directory ws;

      setUp(() {
        ws = Directory.systemTemp.createTempSync('lpd_spl_git_only_');
      });

      tearDown(() {
        ws.deleteSync(recursive: true);
      });

      // Creates a repo [name] with a `.git` folder and optional [pubspec].
      void repo(String name, [List<String>? pubspec]) {
        final dir = Directory(join(ws.path, name));
        Directory(join(dir.path, '.git')).createSync(recursive: true);
        if (pubspec != null) {
          File(join(dir.path, 'pubspec.yaml'))
              .writeAsStringSync(pubspec.join('\n'));
        }
      }

      test('are listed by default', () async {
        repo('b_dart', ['name: b_dart']);
        repo('a_dart', ['name: a_dart', 'dependencies:', '  b_dart: any']);
        repo('helm_chart');

        final result = await sortedProcessingList.get(directory: ws);

        expect(result.map((n) => n.name), ['b_dart', 'a_dart', 'helm_chart']);
      });

      test('are not listed by the CLI', () async {
        repo('b_dart', ['name: b_dart']);
        repo('helm_chart');
        final cliRunner = CommandRunner<void>('test', 'test')
          ..addCommand(GgLocalPackageDependencies(ggLog: ggLog));

        await cliRunner.run([
          'ggLocalPackageDependencies',
          'sorted-processing-list',
          '-i',
          ws.path,
        ]);

        expect(messages, ['b_dart']);
      });
    });

    group('special cases', () {
      test(
        'folder does contain a plain list of independent packages',
        () async {
          final result = await sortedProcessingList.get(
            directory: dPlain,
            ggLog: ggLog,
          );
          final names = result.map((e) => e.name).toList();
          expect(names, ['pack0', 'pack1', 'pack2']);
        },
      );

      test(
        'folder does contain a plain list of independent TypeScript packages',
        () async {
          final result = await sortedProcessingList.get(
            directory: dPlainTs,
            ggLog: ggLog,
          );
          final names = result.map((e) => e.name).toList();
          expect(names, ['pack0', 'pack1', 'pack2']);
        },
      );

      test('orders a package after the ones it reaches through packages '
          'outside the folder', () async {
        // app -> bridge (outside) -> leaf. app -> tool (dev, outside) ->
        // dev_leaf does not count.
        final result = await sortedProcessingList.get(
          directory: Directory(join('test', 'sample_folder', 'indirect')),
          ggLog: ggLog,
        );
        final names = result.map((e) => e.name).toList();
        expect(names, ['dev_leaf', 'leaf', 'app']);
      });

      test('orders a package after the ones its example depends on', () async {
        // host sorts before sampler by name, but host/example depends on
        // sampler.
        final result = await sortedProcessingList.get(
          directory: Directory(join('test', 'sample_folder', 'embedded')),
          ggLog: ggLog,
        );
        final names = result.map((e) => e.name).toList();
        expect(names.indexOf('sampler'), lessThan(names.indexOf('host')));
      });

      test('orders a TypeScript package after the ones it reaches through '
          'packages outside the folder', () async {
        final result = await sortedProcessingList.get(
          directory: Directory(join('test', 'sample_folder_ts', 'indirect')),
          ggLog: ggLog,
        );
        final names = result.map((e) => e.name).toList();
        expect(names, ['dev_leaf', 'leaf', 'app']);
      });
    });
  });
}
