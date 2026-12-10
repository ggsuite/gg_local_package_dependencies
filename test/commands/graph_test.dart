// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:gg_console_colors/gg_console_colors.dart';
import 'package:gg_local_package_dependencies/gg_local_package_dependencies.dart';
import 'package:path/path.dart';
import 'package:test/test.dart';

/// Simple test manifest implementation used for synthetic node graphs.
class _TestManifest implements PackageManifest {
  _TestManifest(this.name);

  @override
  final String name;

  @override
  String? get repositoryUrl => null;

  @override
  Iterable<String> get dependencies => const <String>[];

  @override
  Iterable<String> get devDependencies => const <String>[];
}

void main() {
  final d = Directory(join('test', 'sample_folder', 'hierarchical'));
  final dPlain = Directory(join('test', 'sample_folder', 'plain'));
  final dDuplicate = Directory(join('test', 'sample_folder', 'duplicates'));
  final dCircular = Directory(join('test', 'sample_folder', 'circular'));
  final dDevCircular = Directory(join('test', 'sample_folder', 'dev_circular'));
  final dDevCircularMulti = Directory(
    join('test', 'sample_folder', 'dev_circular_multi'),
  );
  final dDev = Directory(join('test', 'sample_folder', 'dev'));
  final dRenamed = Directory(join('test', 'sample_folder', 'renamed'));
  final dMultiClaim = Directory(join('test', 'sample_folder', 'multi_claim'));

  final dTs = Directory(join('test', 'sample_folder_ts', 'hierarchical'));
  final dPlainTs = Directory(join('test', 'sample_folder_ts', 'plain'));
  final dDuplicateTs = Directory(
    join('test', 'sample_folder_ts', 'duplicates'),
  );
  final dCircularTs = Directory(join('test', 'sample_folder_ts', 'circular'));
  final dDevTs = Directory(join('test', 'sample_folder_ts', 'dev'));

  late Graph graph;
  final messages = <String>[];
  final ggLog = messages.add;
  late CommandRunner<void> runner;

  setUp(() async {
    expect(await d.exists(), isTrue);
    expect(await dTs.exists(), isTrue);
    messages.clear();
    runner = CommandRunner<void>('test', 'test');
    graph = Graph(ggLog: ggLog);
    runner.addCommand(graph);
  });

  tearDown(() {});

  group('Graph', () {
    group('main case', () {
      group('should return a graph showing package dependencies', () {
        test('programmatically', () async {
          final result = await graph.get(directory: d, ggLog: ggLog);
          expect(result.length, 1);
          expect(result.keys, {'pack0'});

          // pack0
          final pack0 = result['pack0']!;
          expect(pack0.name, 'pack0');
          expect(pack0.directory.path, join(d.path, 'pack0'));
          expect(pack0.dependents, isEmpty);
          expect(pack0.dependencies.keys, {'pack01', 'pack02', 'pack03'});

          // pack01
          final pack01 = pack0.dependencies['pack01']!;
          expect(pack01.name, 'pack01');
          expect(pack01.directory.path, join(d.path, 'pack01'));
          expect(pack01.dependents.keys, {'pack0'});
          expect(pack01.dependencies.keys, {'pack011', 'pack012'});

          // pack02
          final pack02 = pack0.dependencies['pack02']!;
          expect(pack02.name, 'pack02');
          expect(pack02.directory.path, join(d.path, 'pack02'));
          expect(pack02.dependents.keys, {'pack0'});
          expect(pack02.dependencies, isEmpty);

          // pack03
          final pack03 = pack0.dependencies['pack03']!;
          expect(pack03.name, 'pack03');
          expect(pack03.directory.path, join(d.path, 'pack03'));
          expect(pack03.dependents.keys, {'pack0'});
          expect(pack03.dependencies.keys, {'pack031'});

          // pack011
          final pack011 = pack01.dependencies['pack011']!;
          expect(pack011.name, 'pack011');
          expect(pack011.directory.path, join(d.path, 'pack011'));
          expect(pack011.dependents.keys, {'pack01'});
          expect(pack011.dependencies, isEmpty);

          // pack012
          final pack012 = pack01.dependencies['pack012']!;
          expect(pack012.name, 'pack012');
          expect(pack012.directory.path, join(d.path, 'pack012'));
          expect(pack012.dependents.keys, {'pack01'});
          expect(pack012.dependencies, isEmpty);

          // pack031
          final pack031 = pack03.dependencies['pack031']!;
          expect(pack031.name, 'pack031');
          expect(pack031.directory.path, join(d.path, 'pack031'));
          expect(pack031.dependents.keys, {'pack03'});
          expect(pack031.dependencies, isEmpty);
        });

        test('via CLI', () async {
          await runner.run(['graph', '-i', d.path]);
          expect(messages[0], 'pack0');
          expect(messages[1], '  pack01');
          expect(messages[2], '    pack011');
          expect(messages[3], '    pack012');
          expect(messages[4], '  pack02');
          expect(messages[5], '  pack03');
          expect(messages[6], '    pack031');
        });

        test('programmatically TypeScript', () async {
          final result = await graph.get(directory: dTs, ggLog: ggLog);
          expect(result.length, 1);
          expect(result.keys, {'pack0'});

          // pack0
          final pack0 = result['pack0']!;
          expect(pack0.name, 'pack0');
          expect(pack0.directory.path, join(dTs.path, 'pack0'));
          expect(pack0.dependents, isEmpty);
          expect(pack0.dependencies.keys, {'pack01', 'pack02', 'pack03'});

          // pack01
          final pack01 = pack0.dependencies['pack01']!;
          expect(pack01.name, 'pack01');
          expect(pack01.directory.path, join(dTs.path, 'pack01'));
          expect(pack01.dependents.keys, {'pack0'});
          expect(pack01.dependencies.keys, {'pack011', 'pack012'});

          // pack02
          final pack02 = pack0.dependencies['pack02']!;
          expect(pack02.name, 'pack02');
          expect(pack02.directory.path, join(dTs.path, 'pack02'));
          expect(pack02.dependents.keys, {'pack0'});
          expect(pack02.dependencies, isEmpty);

          // pack03
          final pack03 = pack0.dependencies['pack03']!;
          expect(pack03.name, 'pack03');
          expect(pack03.directory.path, join(dTs.path, 'pack03'));
          expect(pack03.dependents.keys, {'pack0'});
          expect(pack03.dependencies.keys, {'pack031'});

          // pack011
          final pack011 = pack01.dependencies['pack011']!;
          expect(pack011.name, 'pack011');
          expect(pack011.directory.path, join(dTs.path, 'pack011'));
          expect(pack011.dependents.keys, {'pack01'});
          expect(pack011.dependencies, isEmpty);

          // pack012
          final pack012 = pack01.dependencies['pack012']!;
          expect(pack012.name, 'pack012');
          expect(pack012.directory.path, join(dTs.path, 'pack012'));
          expect(pack012.dependents.keys, {'pack01'});
          expect(pack012.dependencies, isEmpty);

          // pack031
          final pack031 = pack03.dependencies['pack031']!;
          expect(pack031.name, 'pack031');
          expect(pack031.directory.path, join(dTs.path, 'pack031'));
          expect(pack031.dependents.keys, {'pack03'});
          expect(pack031.dependencies, isEmpty);
        });

        test('via CLI TypeScript', () async {
          await runner.run(['graph', '-i', dTs.path]);
          expect(messages[0], 'pack0');
          expect(messages[1], '  pack01');
          expect(messages[2], '    pack011');
          expect(messages[3], '    pack012');
          expect(messages[4], '  pack02');
          expect(messages[5], '  pack03');
          expect(messages[6], '    pack031');
        });

        test('uses command logger when ggLog parameter is omitted', () async {
          final localMessages = <String>[];
          final localGraph = Graph(ggLog: localMessages.add);

          final result = await localGraph.get(directory: dPlain);

          expect(result.keys.toList()..sort(), ['pack0', 'pack1', 'pack2']);
          expect(localMessages, isEmpty);
        });
      });

      test('should complain about circular dependencies', () async {
        late String exception;
        try {
          await graph.get(directory: dCircular, ggLog: ggLog);
        } catch (e) {
          exception = e.toString();
        }

        expect(exception, contains('Please remove circular dependency:'));
        expect(exception, contains('pack1 -> pack2 -> pack3b -> pack1'));
      });

      test(
        'should complain about circular dependencies for TypeScript',
        () async {
          late String exception;
          try {
            await graph.get(directory: dCircularTs, ggLog: ggLog);
          } catch (e) {
            exception = e.toString();
          }

          expect(exception, contains('Please remove circular dependency:'));
          expect(exception, contains('pack1 -> pack2 -> pack3b -> pack1'));
        },
      );

      test('resolves a cycle that closes over a dev dependency', () async {
        // pack_a -> pack_b -> pack_c -> pack_a, where pack_b -> pack_c is
        // the only dev edge. Cutting it leaves the order the regular
        // dependencies demand.
        final result = await graph.get(directory: dDevCircular, ggLog: ggLog);

        expect(result.keys, ['pack_c']);

        final packB =
            result['pack_c']!.dependencies['pack_a']!.dependencies['pack_b']!;
        expect(packB.dependencies, isEmpty);
        expect(packB.devOnlyDependencies, isEmpty);

        expect(
          messages,
          contains(
            yellow('Broke dev dependency pack_b -> pack_c to resolve a cycle.'),
          ),
        );
      });

      test('cuts the same dev edge whatever the read order', () async {
        // m_a -> m_b (dev), m_b -> m_c, m_c -> m_a (dev): two candidates.
        // m_a sorts before m_b, so m_c -> m_a is the one that falls.
        final result = await graph.get(
          directory: dDevCircularMulti,
          ggLog: ggLog,
        );

        expect(result.keys, ['m_a']);
        expect(result['m_a']!.dependencies.keys, ['m_b']);

        expect(
          messages,
          contains(
            yellow('Broke dev dependency m_c -> m_a to resolve a cycle.'),
          ),
        );
      });

      test('adds the edges a package reaches through packages outside '
          'the folder, a dev dependency reached at runtime included', () async {
        final result = await graph.get(
          directory: Directory(join('test', 'sample_folder', 'indirect')),
          ggLog: ggLog,
        );

        expect(result.keys.toList()..sort(), ['app', 'dev_leaf']);
        final app = result['app']!;
        expect(app.dependencies.keys, ['leaf']);
        expect(app.indirectDependencies, {'leaf'});
        expect(app.devOnlyDependencies, isEmpty);
      });

      group('indirect edges', () {
        Directory indirectCase(String name) =>
            Directory(join('test', 'sample_folder', 'indirect_cases', name));

        test('end at the packages of the folder', () async {
          // a -> b -> c: c is reached through b, which brings its own edge.
          final result = await graph.get(
            directory: indirectCase('chain'),
            ggLog: ggLog,
          );
          final a = result['a']!;
          expect(a.dependencies.keys, ['b']);
          expect(a.indirectDependencies, isEmpty);
        });

        test('never match a folder name', () async {
          // app reaches pub's http through bridge, an npm package sits in a
          // folder http.
          final result = await graph.get(
            directory: indirectCase('folder_name'),
            ggLog: ggLog,
          );
          expect(result.keys.toList()..sort(), ['@org/http', 'app']);
          expect(result['app']!.dependencies, isEmpty);
        });

        test('are cut after a dev edge', () async {
          // pack_a -> bridge (outside) -> pack_b, pack_b -> pack_a (dev).
          final result = await graph.get(
            directory: indirectCase('dev_cycle'),
            ggLog: ggLog,
          );

          expect(result.keys, ['pack_a']);
          final packB = result['pack_a']!.dependencies['pack_b']!;
          expect(packB.dependencies, isEmpty);
          expect(
            messages,
            contains(
              yellow(
                'Broke dev dependency pack_b -> pack_a to resolve a cycle.',
              ),
            ),
          );
        });

        test('are cut when a cycle has no dev edge', () async {
          // pack_a -> bridge (outside) -> pack_b, pack_b -> pack_a.
          final result = await graph.get(
            directory: indirectCase('regular_cycle'),
            ggLog: ggLog,
          );
          expect(result.keys, ['pack_b']);
          expect(
            messages,
            contains(
              yellow(
                'Broke indirect dependency pack_a -> pack_b '
                'to resolve a cycle.',
              ),
            ),
          );
        });
      });

      group('embedded packages', () {
        Directory embedded(String name) =>
            Directory(join('test', 'sample_folder', name));

        test('add the dependencies of an example as dev edges', () async {
          // host/example depends on sampler; host itself declares nothing.
          final result = await graph.get(
            directory: embedded('embedded'),
            ggLog: ggLog,
          );

          final host = result['host']!;
          expect(host.dependencies.keys, ['sampler']);
          expect(host.devOnlyDependencies, {'sampler'});
          expect(host.embeddedDependencies, {'sampler'});
          expect(host.indirectDependencies, isEmpty);
        });

        test('ignore test fixtures and folders not pointing back', () async {
          // host/test/fixture points back but lives in test/,
          // host/tool/vendored lives elsewhere but does not point back.
          final result = await graph.get(
            directory: embedded('embedded'),
            ggLog: ggLog,
          );

          expect(result.keys.toList()..sort(), [
            'host',
            'ignored_pkg',
            'vendored_dep',
          ]);
        });

        test('are cut when they close a cycle', () async {
          // app -> core, core/example -> app.
          final result = await graph.get(
            directory: embedded('embedded_cycle'),
            ggLog: ggLog,
          );

          expect(result.keys, ['app']);
          final core = result['app']!.dependencies['core']!;
          expect(core.dependencies, isEmpty);
          expect(core.embeddedDependencies, isEmpty);
          expect(
            messages,
            contains(
              yellow(
                'Broke embedded dependency core -> app to resolve a cycle.',
              ),
            ),
          );
        });

        test('skip unreadable manifests and report them', () async {
          final d = await Directory.systemTemp.createTemp();
          addTearDown(() => d.delete(recursive: true));
          final host = Directory(join(d.path, 'host'));
          await Directory(join(host.path, 'broken')).create(recursive: true);
          await Directory(join(host.path, 'listed')).create();
          await File(join(host.path, 'pubspec.yaml'))
              .writeAsString('name: host\n');
          await File(join(host.path, 'broken', 'pubspec.yaml'))
              .writeAsString('name: [broken\n');
          await File(join(host.path, 'listed', 'pubspec.yaml'))
              .writeAsString('- not\n- a map\n');

          final result = await graph.get(directory: d, ggLog: ggLog);

          expect(result['host']!.dependencies, isEmpty);
          final ignored = messages.where(
            (m) => m.contains('Ignored the unreadable'),
          );
          expect(ignored, hasLength(2));
          expect(
            ignored.any((m) => m.contains('Expected a map at the top level')),
            isTrue,
          );
        });
      });

      test('should incorporate dev dependencies', () async {
        final result = await graph.get(directory: dDev, ggLog: ggLog);

        final names = result.keys.toList()..sort();
        expect(names, ['pack0', 'pack1', 'pack2']);

        final pack1 = result['pack1']!;
        expect(pack1.dependencies.keys.toList()..sort(), ['pack_dev_0']);

        final packDev0 = pack1.dependencies['pack_dev_0']!;
        expect(packDev0.dependencies.keys.toList()..sort(), ['pack_dev_1']);
      });

      test('should incorporate dev dependencies for TypeScript', () async {
        final result = await graph.get(directory: dDevTs, ggLog: ggLog);

        final names = result.keys.toList()..sort();
        expect(names, ['pack0', 'pack1', 'pack2']);

        final pack1 = result['pack1']!;
        expect(pack1.dependencies.keys.toList()..sort(), ['pack_dev_0']);

        final packDev0 = pack1.dependencies['pack_dev_0']!;
        expect(packDev0.dependencies.keys.toList()..sort(), ['pack_dev_1']);
      });
    });
    group('special case', () {
      test(
        'folder does contain a plain list of independent packages',
        () async {
          final result = await graph.get(directory: dPlain, ggLog: ggLog);

          final names = result.keys.toList()..sort();
          expect(names, ['pack0', 'pack1', 'pack2']);
        },
      );

      test(
        'folder does contain a plain list of independent TypeScript packages',
        () async {
          final result = await graph.get(directory: dPlainTs, ggLog: ggLog);

          final names = result.keys.toList()..sort();
          expect(names, ['pack0', 'pack1', 'pack2']);
        },
      );

      group('should throw', () {
        test('when multiple packages have the same name', () async {
          final result = await graph.get(directory: dDuplicate, ggLog: ggLog);

          expect(result.keys, {'pack0'});
          expect(
            messages,
            contains(yellow('Found duplicate package name: pack0')),
          );

          // The folder visited first is kept, the other two are named as the
          // ones that were dropped.
          expect(
            messages,
            contains(
              yellow('  kept    ') + blue(join(dDuplicate.path, 'pack0a')),
            ),
          );
          expect(
            messages,
            contains(
              yellow('  ignored ') + blue(join(dDuplicate.path, 'pack0b')),
            ),
          );
          expect(
            messages,
            contains(
              yellow('  ignored ') + blue(join(dDuplicate.path, 'pack0c')),
            ),
          );

          // None of them declares a repository, so this is not a rename.
          expect(
            messages.where((m) => m.contains('left over from a rename')),
            isEmpty,
          );
        });

        test('when multiple TypeScript packages have the same name', () async {
          final result = await graph.get(directory: dDuplicateTs, ggLog: ggLog);

          expect(result.keys, {'pack0'});
          expect(
            messages,
            contains(yellow('Found duplicate package name: pack0')),
          );
          expect(
            messages,
            contains(
              yellow('  kept    ') + blue(join(dDuplicateTs.path, 'pack0a')),
            ),
          );
          expect(
            messages,
            contains(
              yellow('  ignored ') + blue(join(dDuplicateTs.path, 'pack0b')),
            ),
          );
          expect(
            messages,
            contains(
              yellow('  ignored ') + blue(join(dDuplicateTs.path, 'pack0c')),
            ),
          );
        });

        test(
          'when two folders are left over from a repository rename',
          () async {
            // `dart_dna` is visited first, but `dna_dart` is the folder the
            // package names as its repository — it must win regardless.
            final result = await graph.get(directory: dRenamed, ggLog: ggLog);

            expect(result.keys, {'dna_dart'});
            expect(
              result['dna_dart']!.directory.path,
              join(dRenamed.path, 'dna_dart'),
            );

            expect(
              messages,
              contains(yellow('Found duplicate package name: dna_dart')),
            );
            expect(
              messages,
              contains(
                yellow('  kept    ') + blue(join(dRenamed.path, 'dna_dart')),
              ),
            );
            expect(
              messages,
              contains(
                yellow('  ignored ') + blue(join(dRenamed.path, 'dart_dna')),
              ),
            );
            expect(
              messages,
              contains(
                yellow(
                  '  Both folders hold dna_dart. The ignored one is left over '
                  'from a rename and can be removed.',
                ),
              ),
            );
          },
        );

        test('when a folder claims the names of two other folders', () async {
          // `zalpha` declares `alpha` on the Dart and `beta` on the npm side,
          // so it collides with two nodes at once. Replacing one of them
          // would leave the collision with the other — it is dropped.
          final result = await graph.get(directory: dMultiClaim, ggLog: ggLog);

          expect(result.keys.toList()..sort(), ['alpha', 'beta']);
          expect(
            messages,
            contains(
              yellow('  ignored ') + blue(join(dMultiClaim.path, 'zalpha')),
            ),
          );
        });

        test('when a package contains an invalid pubspec.yaml', () async {
          final d = await Directory.systemTemp.createTemp();
          final d0 = Directory(join(d.path, 'p0'));
          await d0.create();

          final f = File(join(d0.path, 'pubspec.yaml'));
          await f.writeAsString('no-name: pack0\n');

          late String exception;
          try {
            await graph.get(directory: d, ggLog: ggLog);
          } catch (e) {
            exception = e.toString();
          }
          expect(exception, contains('Error parsing pubspec.yaml'));
        });

        test(
          'when a TypeScript package contains an invalid package.json',
          () async {
            final d = await Directory.systemTemp.createTemp();
            final d0 = Directory(join(d.path, 'p0'));
            await d0.create();

            final f = File(join(d0.path, 'package.json'));
            await f.writeAsString('{ invalid json');

            late String exception;
            try {
              await graph.get(directory: d, ggLog: ggLog);
            } catch (e) {
              exception = e.toString();
            }
            expect(exception, contains('Error parsing package.json'));
          },
        );
      });
    });
  });

  group('getNodesBetween', () {
    late Graph localGraph;

    setUp(() async {
      localGraph = Graph(ggLog: (_) {});
    });

    // Helper to collect all nodes reachable via dependencies from roots.
    Map<String, Node> collectAllNodes(Map<String, Node> roots) {
      final map = <String, Node>{};
      void dfs(Node n) {
        if (map.containsKey(n.name)) {
          return;
        }
        map[n.name] = n;
        for (final dep in n.dependencies.values) {
          dfs(dep);
        }
      }

      for (final r in roots.values) {
        dfs(r);
      }

      return map;
    }

    test('hierarchy downward (dependencies only)', () async {
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);

      final pack0 = all['pack0']!;
      final pack011 = all['pack011']!;

      final between = localGraph.getNodesBetween(all, [pack0, pack011]);
      final names = between.map((e) => e.name).toList();
      expect(names, ['pack01']);
    });

    test('hierarchy upward (dependents only)', () async {
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);

      final pack0 = all['pack0']!;
      final pack011 = all['pack011']!;

      final between = localGraph.getNodesBetween(all, [pack011, pack0]);
      final names = between.map((e) => e.name).toList();
      expect(names, ['pack01']);
    });

    test('direct neighbors produce empty result', () async {
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);

      final pack03 = all['pack03']!;
      final pack031 = all['pack031']!;

      final between = localGraph.getNodesBetween(all, [pack03, pack031]);
      expect(between, isEmpty);
    });

    test(
      'siblings or mixed-direction-only unreachable pairs yield empty',
      () async {
        final roots = await localGraph.get(directory: d, ggLog: (_) {});
        final all = collectAllNodes(roots);

        final pack011 = all['pack011']!;
        final pack012 = all['pack012']!;
        final pack031 = all['pack031']!;

        expect(localGraph.getNodesBetween(all, [pack011, pack012]), isEmpty);
        expect(localGraph.getNodesBetween(all, [pack011, pack031]), isEmpty);
      },
    );

    test('multiple endpoints union of inner nodes', () async {
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);

      final pack0 = all['pack0']!;
      final pack011 = all['pack011']!;
      final pack031 = all['pack031']!;

      final between = localGraph.getNodesBetween(all, [
        pack0,
        pack011,
        pack031,
      ]);
      final names = between.map((e) => e.name).toList();
      expect(names, ['pack01', 'pack03']);
    });

    test('diamond graph: longer and shorter paths union', () {
      // Create synthetic nodes A, B, C, D.
      final tmp = Directory.systemTemp;
      final A = Node(name: 'A', directory: tmp, manifest: _TestManifest('A'));
      final B = Node(name: 'B', directory: tmp, manifest: _TestManifest('B'));
      final C = Node(name: 'C', directory: tmp, manifest: _TestManifest('C'));
      final D = Node(name: 'D', directory: tmp, manifest: _TestManifest('D'));

      // A -> B -> D, A -> C -> D.
      A.dependencies['B'] = B;
      B.dependents['A'] = A;

      A.dependencies['C'] = C;
      C.dependents['A'] = A;

      B.dependencies['D'] = D;
      D.dependents['B'] = B;

      C.dependencies['D'] = D;
      D.dependents['C'] = C;

      final all = {
        for (final n in [A, B, C, D]) n.name: n,
      };

      final between = localGraph.getNodesBetween(all, [A, D]);
      final names = between.map((e) => e.name).toList();
      expect(names, ['B', 'C']);
    });

    test('diamond graph: siblings B and C have no single-direction path', () {
      final tmp = Directory.systemTemp;
      final A = Node(name: 'A', directory: tmp, manifest: _TestManifest('A'));
      final B = Node(name: 'B', directory: tmp, manifest: _TestManifest('B'));
      final C = Node(name: 'C', directory: tmp, manifest: _TestManifest('C'));
      final D = Node(name: 'D', directory: tmp, manifest: _TestManifest('D'));

      // A -> B -> D, A -> C -> D.
      A.dependencies['B'] = B;
      B.dependents['A'] = A;

      A.dependencies['C'] = C;
      C.dependents['A'] = A;

      B.dependencies['D'] = D;
      D.dependents['B'] = B;

      C.dependencies['D'] = D;
      D.dependents['C'] = C;

      final all = {
        for (final n in [A, B, C, D]) n.name: n,
      };

      final between = localGraph.getNodesBetween(all, [B, C]);
      expect(between, isEmpty);
    });

    test('disjoint roots return empty', () {
      final tmp = Directory.systemTemp;
      final x1 = Node(
        name: 'X1',
        directory: tmp,
        manifest: _TestManifest('X1'),
      );
      final x2 = Node(
        name: 'X2',
        directory: tmp,
        manifest: _TestManifest('X2'),
      );
      final y1 = Node(
        name: 'Y1',
        directory: tmp,
        manifest: _TestManifest('Y1'),
      );
      final y2 = Node(
        name: 'Y2',
        directory: tmp,
        manifest: _TestManifest('Y2'),
      );

      // X1 -> X2, Y1 -> Y2.
      x1.dependencies['X2'] = x2;
      x2.dependents['X1'] = x1;

      y1.dependencies['Y2'] = y2;
      y2.dependents['Y1'] = y1;

      final all = {
        for (final n in [x1, x2, y1, y2]) n.name: n,
      };

      final between = localGraph.getNodesBetween(all, [x1, y2]);
      expect(between, isEmpty);
    });

    test('duplicate endpoints are ignored', () {
      final tmp = Directory.systemTemp;
      final A = Node(name: 'A', directory: tmp, manifest: _TestManifest('A'));
      final B = Node(name: 'B', directory: tmp, manifest: _TestManifest('B'));
      final C = Node(name: 'C', directory: tmp, manifest: _TestManifest('C'));
      final D = Node(name: 'D', directory: tmp, manifest: _TestManifest('D'));

      // A -> B -> D, A -> C -> D.
      A.dependencies['B'] = B;
      B.dependents['A'] = A;

      A.dependencies['C'] = C;
      C.dependents['A'] = A;

      B.dependencies['D'] = D;
      D.dependents['B'] = B;

      C.dependencies['D'] = D;
      D.dependents['C'] = C;

      final all = {
        for (final n in [A, B, C, D]) n.name: n,
      };

      final between = localGraph.getNodesBetween(all, [A, D, D, A]);
      final names = between.map((e) => e.name).toList();
      expect(names, ['B', 'C']);
    });

    test('empty endpoints list returns empty', () async {
      // Covers early return when endpoints length < 2.
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);
      final between = localGraph.getNodesBetween(all, []);
      expect(between, isEmpty);
    });

    test('single endpoint returns empty', () async {
      // Covers early return when endpoints length < 2.
      final roots = await localGraph.get(directory: d, ggLog: (_) {});
      final all = collectAllNodes(roots);
      final pack0 = all['pack0']!;
      final between = localGraph.getNodesBetween(all, [pack0]);
      expect(between, isEmpty);
    });
  });

  group('cross language', () {
    // A trio mirroring a Dart <-> TypeScript bridge: a pure Dart leaf, a
    // bridge repo carrying both a pubspec.yaml and a package.json, and a pure
    // TypeScript app that depends on the bridge by its npm name.
    final dCross = Directory(join('test', 'sample_folder_cross'));

    late Graph localGraph;

    setUp(() async {
      expect(await dCross.exists(), isTrue);
      localGraph = Graph(ggLog: (_) {});
    });

    // Helper to collect all nodes reachable via dependencies from roots.
    Map<String, Node> collectAllNodes(Map<String, Node> roots) {
      final map = <String, Node>{};
      void dfs(Node n) {
        if (map.containsKey(n.name)) {
          return;
        }
        map[n.name] = n;
        for (final dep in n.dependencies.values) {
          dfs(dep);
        }
      }

      for (final r in roots.values) {
        dfs(r);
      }

      return map;
    }

    test('links the Dart and TypeScript sides through the bridge', () async {
      final roots = await localGraph.get(directory: dCross, ggLog: (_) {});

      // The only root is the TypeScript app; nothing depends on it. Its npm
      // scope is preserved in the node name.
      expect(roots.keys, {'@scope/ts_app'});

      final all = collectAllNodes(roots);
      expect(all.keys, {'@scope/ts_app', 'bridge_dart', 'dart_leaf'});

      // The bridge carries both manifests and is reachable under its Dart
      // name, its full npm name and its directory name.
      final bridge = all['bridge_dart']!;
      expect(bridge.manifests, hasLength(2));
      expect(
        bridge.aliases,
        containsAll(<String>['bridge_dart', '@scope/bridge', 'bridge']),
      );
      expect(basename(bridge.directory.path), 'bridge');

      // ts_app depends on the bridge via its full npm name; the edge resolves
      // to the bridge node keyed by its primary (Dart) name.
      final tsApp = all['@scope/ts_app']!;
      expect(tsApp.dependencies.keys, {'bridge_dart'});
      expect(bridge.dependencies.keys, {'dart_leaf'});
    });

    test('getNodesBetween finds the bridge between both leaves', () async {
      final roots = await localGraph.get(directory: dCross, ggLog: (_) {});
      final all = collectAllNodes(roots);

      final dartLeaf = all['dart_leaf']!;
      final tsApp = all['@scope/ts_app']!;

      final between = localGraph.getNodesBetween(all, [dartLeaf, tsApp]);
      expect(between.map((e) => e.name), ['bridge_dart']);
      expect(between.map((e) => basename(e.directory.path)), ['bridge']);
    });

    test('keeps npm packages with the same bare name but different scopes '
        'distinct', () async {
      final ws = Directory.systemTemp.createTempSync('lpd_scope_collision_');
      try {
        // `@scope/api` and `@other/api` collapse to the same bare name only
        // if the scope is stripped. They must stay distinct nodes.
        Directory(join(ws.path, 'scope_api')).createSync();
        File(join(ws.path, 'scope_api', 'package.json'))
            .writeAsStringSync('{"name":"@scope/api","version":"1.0.0"}');
        Directory(join(ws.path, 'other_api')).createSync();
        File(join(ws.path, 'other_api', 'package.json'))
            .writeAsStringSync('{"name":"@other/api","version":"1.0.0"}');
        // An app that depends specifically on @scope/api.
        Directory(join(ws.path, 'app')).createSync();
        File(join(ws.path, 'app', 'package.json')).writeAsStringSync(
          '{"name":"@scope/app","version":"1.0.0",'
          '"dependencies":{"@scope/api":"^1.0.0"}}',
        );

        final roots = await Graph(ggLog: (_) {})
            .get(directory: ws, ggLog: (_) {});
        final all = collectAllNodes(roots);

        // Both scoped packages survive (no false duplicate-drop).
        expect(all.keys, containsAll(<String>['@scope/api', '@other/api']));

        // The app's dependency resolves to @scope/api, not @other/api.
        final app = all['@scope/app']!;
        expect(app.dependencies.keys, {'@scope/api'});
      } finally {
        ws.deleteSync(recursive: true);
      }
    });
  });

  group('organization folders', () {
    // A workspace that groups its repositories in folders named after the
    // organization they belong to, next to a repository that still sits
    // directly in the workspace.
    final dOrgs = Directory(join('test', 'sample_folder_orgs'));

    late Graph localGraph;

    setUp(() async {
      expect(await dOrgs.exists(), isTrue);
      localGraph = Graph(ggLog: (_) {});
    });

    Map<String, Node> collectAllNodes(Map<String, Node> roots) {
      final map = <String, Node>{};
      void dfs(Node n) {
        if (map.containsKey(n.name)) {
          return;
        }
        map[n.name] = n;
        for (final dep in n.dependencies.values) {
          dfs(dep);
        }
      }

      for (final r in roots.values) {
        dfs(r);
      }

      return map;
    }

    test('finds the repositories inside the organization folders', () async {
      final roots = await localGraph.get(directory: dOrgs, ggLog: (_) {});
      expect(roots.keys, {'flat_pack'});

      final all = collectAllNodes(roots);
      expect(all.keys, {'flat_pack', 'pack0', 'pack1', 'pack2'});

      // The nodes keep the folder they were found in.
      expect(all['pack0']!.directory.path, join(dOrgs.path, 'org_a', 'pack0'));
      expect(all['pack2']!.directory.path, join(dOrgs.path, 'org_b', 'pack2'));
    });

    test('links dependencies across organization folders', () async {
      final roots = await localGraph.get(directory: dOrgs, ggLog: (_) {});
      final all = collectAllNodes(roots);

      // pack0 lives in org_a and depends on pack2 in org_b.
      expect(all['pack0']!.dependencies.keys, {'pack1', 'pack2'});
      expect(all['pack2']!.dependents.keys, {'pack0'});

      // A repository that still sits directly in the workspace is linked to
      // the ones inside the organization folders.
      expect(all['flat_pack']!.dependencies.keys, {'pack0'});
    });

    test('does not descend into a repository', () async {
      // `org_a/pack0/example` is a package too, but it belongs to pack0 and
      // must not become a node of the workspace.
      final roots = await localGraph.get(directory: dOrgs, ggLog: (_) {});
      expect(collectAllNodes(roots).keys, isNot(contains('pack0_example')));
    });

    test('does not descend into a git repository without a manifest', () async {
      final ws = Directory.systemTemp.createTempSync('lpd_orgs_git_');
      try {
        // A repository in a language gg does not know: no manifest, but a
        // `.git` folder. Its inner packages stay invisible.
        final repo = Directory(join(ws.path, 'other_lang_repo'))
          ..createSync(recursive: true);
        Directory(join(repo.path, '.git')).createSync();
        Directory(join(repo.path, 'sub')).createSync();
        File(join(repo.path, 'sub', 'pubspec.yaml'))
            .writeAsStringSync('name: hidden_pack\nversion: 1.0.0\n');

        final roots = await Graph(ggLog: (_) {})
            .get(directory: ws, ggLog: (_) {});
        expect(roots, isEmpty);
      } finally {
        ws.deleteSync(recursive: true);
      }
    });

    test('does not descend into hidden folders', () async {
      final ws = Directory.systemTemp.createTempSync('lpd_orgs_hidden_');
      try {
        final hidden = Directory(join(ws.path, '.cache', 'pack'))
          ..createSync(recursive: true);
        File(join(hidden.path, 'pubspec.yaml'))
            .writeAsStringSync('name: cached_pack\nversion: 1.0.0\n');

        final roots = await Graph(ggLog: (_) {})
            .get(directory: ws, ggLog: (_) {});
        expect(roots, isEmpty);
      } finally {
        ws.deleteSync(recursive: true);
      }
    });

    group('with explicit packageDirs', () {
      test('graphs exactly the given folders', () async {
        final roots = await localGraph.get(
          directory: dOrgs,
          ggLog: (_) {},
          packageDirs: <Directory>[
            Directory(join(dOrgs.path, 'org_a', 'pack0')),
            Directory(join(dOrgs.path, 'org_b', 'pack2')),
          ],
        );

        // pack1 was not offered, so pack0 keeps only its edge to pack2.
        final all = collectAllNodes(roots);
        expect(all.keys, {'pack0', 'pack2'});
        expect(all['pack0']!.dependencies.keys, {'pack2'});
      });

      test('links packages taken from several roots', () async {
        // The layout a ticket produces: some repos are checked out into the
        // ticket, the rest is only available in the master workspace.
        final ws = Directory.systemTemp.createTempSync('lpd_multi_root_');
        try {
          Directory pack(String root, String name) {
            final dir = Directory(join(ws.path, root, name))
              ..createSync(recursive: true);
            return dir;
          }

          final ticketPack = pack('ticket', 'pack_a');
          File(join(ticketPack.path, 'pubspec.yaml')).writeAsStringSync(
            'name: pack_a\nversion: 1.0.0\ndependencies:\n  pack_b: ^1.0.0\n',
          );

          final masterPack = pack('master', 'pack_b');
          File(join(masterPack.path, 'pubspec.yaml'))
              .writeAsStringSync('name: pack_b\nversion: 1.0.0\n');

          final roots = await Graph(ggLog: (_) {}).get(
            directory: ws,
            ggLog: (_) {},
            packageDirs: <Directory>[ticketPack, masterPack],
          );

          expect(roots.keys, {'pack_a'});
          expect(roots['pack_a']!.dependencies.keys, {'pack_b'});
        } finally {
          ws.deleteSync(recursive: true);
        }
      });

      test('ignores folders without a manifest', () async {
        final roots = await localGraph.get(
          directory: dOrgs,
          ggLog: (_) {},
          packageDirs: <Directory>[
            Directory(join(dOrgs.path, 'org_a')),
            Directory(join(dOrgs.path, 'org_a', 'pack1')),
          ],
        );

        expect(collectAllNodes(roots).keys, {'pack1'});
      });
    });
  });

  group('git-only repos', () {
    late Directory ws;
    late Graph ticketGraph;
    final log = <String>[];

    setUp(() {
      ws = Directory.systemTemp.createTempSync('lpd_git_only_');
      log.clear();
      ticketGraph = Graph(ggLog: log.add, includeGitOnlyRepos: true);
    });

    tearDown(() {
      ws.deleteSync(recursive: true);
    });

    // Creates the folder [name] with an optional `.git` and pubspec.yaml.
    Directory repo(String name, {bool git = true, List<String>? pubspec}) {
      final dir = Directory(join(ws.path, name))..createSync(recursive: true);
      if (git) {
        Directory(join(dir.path, '.git')).createSync();
      }
      if (pubspec != null) {
        File(join(dir.path, 'pubspec.yaml'))
            .writeAsStringSync(pubspec.join('\n'));
      }
      return dir;
    }

    test('takes in git repos without a manifest', () async {
      repo('dart_pack', pubspec: ['name: dart_pack']);
      repo('helm_chart');
      repo('no_git', git: false);
      repo('.hidden_repo');

      final roots = await ticketGraph.get(directory: ws);

      expect(roots.keys, unorderedEquals(['dart_pack', 'helm_chart']));
      final helm = roots['helm_chart']!;
      expect(helm.isGitOnly, isTrue);
      expect(helm.directory.path, join(ws.path, 'helm_chart'));
      expect(roots['dart_pack']!.isGitOnly, isFalse);
    });

    test('are not part of the default graph', () async {
      repo('dart_pack', pubspec: ['name: dart_pack']);
      repo('helm_chart');

      final roots = await Graph(ggLog: log.add).get(directory: ws);

      expect(roots.keys, ['dart_pack']);
    });

    test('never become the target of a dependency', () async {
      // dart_pack depends on the pub.dev package helm_chart, not on the repo.
      repo(
        'dart_pack',
        pubspec: ['name: dart_pack', 'dependencies:', '  helm_chart: ^1.0.0'],
      );
      repo('helm_chart');

      final roots = await ticketGraph.get(directory: ws);

      expect(roots.keys, unorderedEquals(['dart_pack', 'helm_chart']));
      expect(roots['dart_pack']!.dependencies, isEmpty);
      expect(roots['helm_chart']!.dependents, isEmpty);
    });

    group('give way to a package of the same name', () {
      test('found after them', () async {
        repo('helm');
        repo('z_dart', pubspec: ['name: helm']);

        final roots = await ticketGraph.get(directory: ws);

        expect(roots.keys, ['helm']);
        expect(roots['helm']!.isGitOnly, isFalse);
        expect(roots['helm']!.directory.path, join(ws.path, 'z_dart'));
        expect(log.first, contains('Found duplicate package name: helm'));
        expect(log.last, contains(join(ws.path, 'helm')));
      });

      test('found before them', () async {
        repo('a_dart', pubspec: ['name: helm']);
        repo('helm');

        final roots = await ticketGraph.get(directory: ws);

        expect(roots.keys, ['helm']);
        expect(roots['helm']!.isGitOnly, isFalse);
        expect(roots['helm']!.directory.path, join(ws.path, 'a_dart'));
        expect(log.first, contains('Found duplicate package name: helm'));
        expect(log.last, contains(join(ws.path, 'helm')));
      });

      test('logging the name they claim', () async {
        // b/helm is the package »other« and claims the folder name »helm«.
        final ws2 = Directory(join(ws.path, 'roots'))..createSync();
        final helm = Directory(join(ws2.path, 'a', 'helm'))
          ..createSync(recursive: true);
        Directory(join(helm.path, '.git')).createSync();
        final pack = Directory(join(ws2.path, 'b', 'helm'))
          ..createSync(recursive: true);
        File(join(pack.path, 'pubspec.yaml')).writeAsStringSync('name: other');

        final roots = await ticketGraph.get(
          directory: ws2,
          packageDirs: [helm, pack],
        );

        expect(roots.keys, ['other']);
        expect(log.first, contains('Found duplicate package name: helm'));
      });
    });

    test('stay when the package claiming their name is dropped', () async {
      // z_hybrid claims »x«, which a_x holds, and »helm«: it is dropped
      // itself, so helm must not give way to it.
      repo('a_x', pubspec: ['name: x']);
      repo('helm');
      final hybrid = repo('z_hybrid', pubspec: ['name: helm']);
      File(join(hybrid.path, 'package.json'))
          .writeAsStringSync('{"name": "x"}');

      final roots = await ticketGraph.get(directory: ws);

      expect(roots.keys, unorderedEquals(['x', 'helm']));
      expect(roots['helm']!.isGitOnly, isTrue);
    });

    test('give way to another git-only repo of the same name', () async {
      final a = Directory(join(ws.path, 'a', 'helm'))
        ..createSync(recursive: true);
      Directory(join(a.path, '.git')).createSync();
      final b = Directory(join(ws.path, 'b', 'helm'))
        ..createSync(recursive: true);
      Directory(join(b.path, '.git')).createSync();

      final roots = await ticketGraph.get(directory: ws, packageDirs: [a, b]);

      expect(roots['helm']!.directory.path, a.path);
    });

    test('include repos whose package.json names no package', () async {
      final tooling = repo('tooling');
      File(join(tooling.path, 'package.json'))
          .writeAsStringSync('{"private": true, "devDependencies": {}}');

      final roots = await ticketGraph.get(directory: ws);

      expect(roots['tooling']!.isGitOnly, isTrue);
    });

    test('are found as worktrees inside an organization folder', () async {
      // ticket/<org>/helm, whose .git is a file as in a worktree.
      final helm = Directory(join(ws.path, 'org', 'helm'))
        ..createSync(recursive: true);
      File(join(helm.path, '.git')).writeAsStringSync('gitdir: ../x');
      repo('dart_pack', pubspec: ['name: dart_pack']);

      final roots = await ticketGraph.get(directory: ws);

      expect(roots.keys, unorderedEquals(['dart_pack', 'helm']));
      expect(roots['helm']!.directory.path, helm.path);
    });

    test('a worktree is no grouping folder', () async {
      // A package nested in a worktree checkout stays invisible.
      final worktree = Directory(join(ws.path, 'wt'))..createSync();
      File(join(worktree.path, '.git')).writeAsStringSync('gitdir: ../x');
      final nested = Directory(join(worktree.path, 'sub'))..createSync();
      File(join(nested.path, 'pubspec.yaml')).writeAsStringSync('name: sub');

      final roots = await Graph(ggLog: log.add).get(directory: ws);

      expect(roots, isEmpty);
    });
  });
}
