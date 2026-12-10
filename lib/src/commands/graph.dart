// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:gg_args/gg_args.dart';
import 'package:gg_console_colors/gg_console_colors.dart';
import 'package:gg_local_package_dependencies/gg_local_package_dependencies.dart';
import 'package:gg_log/gg_log.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;

import '../tools/embedded_dependencies.dart';
import '../tools/resolved_dependencies.dart';

/// Returns dependency graph of packages in a local folder.
class Graph extends DirCommand<void> {
  /// Creates the graph command.
  Graph({
    required super.ggLog,
    super.name = 'graph',
    super.description =
        'Returns dependency graph of packages in a local folder.',
    List<PackageLanguage>? languages,
    this.includeGitOnlyRepos = false,
  }) : languages =
           languages ??
           <PackageLanguage>[
             DartPackageLanguage(),
             TypeScriptPackageLanguage(),
           ];

  /// Supported package languages used for discovery within folders.
  final List<PackageLanguage> languages;

  /// Whether git repos without a manifest ([isGitOnlyRepo]) become nodes.
  final bool includeGitOnlyRepos;

  @override
  Future<void> exec({
    required Directory directory,
    required GgLog ggLog,
    Map<String, dynamic> options = const {},
  }) async {
    final graph = await get(directory: directory, ggLog: ggLog);
    for (final node in graph.values) {
      _printNode(node, ggLog, 0);
    }
  }

  /// Returns a map of all root nodes in the dependency graph.
  ///
  /// Pass [packageDirs] to graph an explicit set of package folders instead of
  /// the ones discovered below [directory]. This lets a caller build one graph
  /// across several roots — e.g. the repositories checked out into a ticket
  /// plus the ones that only exist in the master workspace.
  @override
  Future<Map<String, Node>> get({
    required Directory directory,
    GgLog? ggLog,
    List<Directory>? packageDirs,
  }) async {
    final log = ggLog ?? this.ggLog;

    // Get a list of all directories that may hold a package.
    final allDirs = packageDirs == null
        ? packageCandidateDirs(directory)
        : (List<Directory>.from(packageDirs)
            ..sort((a, b) => a.path.compareTo(b.path)));

    // Create a dictionary of name to node.
    final nodes = <String, Node>{};

    // Index every alias (manifest names + directory name) to its node, so
    // dependency edges can be resolved across language boundaries (a Dart
    // package name vs. the npm package name of the very same repo).
    final nodesByAlias = <String, Node>{};

    // Git repos without a manifest, taken in once all packages are known.
    final gitOnlyDirs = <Directory>[];

    for (final dir in allDirs) {
      // Collect a manifest for every language that recognizes this directory.
      // A cross-language repo (e.g. a Dart + TypeScript bridge) yields more
      // than one; single-language repos yield exactly one.
      final manifests = <PackageManifest>[];
      for (final language in languages) {
        if (language.isPackageDirectory(dir)) {
          manifests.add(await language.loadManifest(dir));
        }
      }

      if (manifests.isEmpty) {
        if (includeGitOnlyRepos && isGitOnlyRepo(dir)) {
          gitOnlyDirs.add(dir);
        }
        continue;
      }

      // The first matching language stays primary. This preserves the
      // Dart-first priority and the historical node name for the common
      // single-language case.
      final primary = manifests.first;
      final aliases = <String>{
        for (final manifest in manifests) manifest.name,
        p.basename(dir.path),
      };

      final node = Node(
        name: primary.name,
        directory: dir,
        manifest: primary,
        manifests: manifests,
        aliases: aliases,
      );

      // Only one node may claim a name. When another one already did, the two
      // folders hold the same package and one of them has to go.
      final clashes = aliases.where(nodesByAlias.containsKey).toList();
      if (clashes.isNotEmpty) {
        final claimants = <Node>{for (final a in clashes) nodesByAlias[a]!};

        // Taking over is only well defined against a single incumbent —
        // clashing with two different nodes leaves a clash either way.
        final incumbent = claimants.first;
        final takeOver = claimants.length == 1 && _outranks(node, incumbent);

        _logDuplicatePackage(
          ggLog: log,
          packageName: node.name,
          kept: takeOver ? node : incumbent,
          ignored: takeOver ? incumbent : node,
        );

        if (!takeOver) {
          continue;
        }

        // The incumbent loses its claims before the newcomer takes them: the
        // two overlap, and edges are wired in a later pass, so nothing points
        // at either node yet.
        nodes.remove(incumbent.name);
        nodesByAlias.removeWhere((_, claimed) => claimed == incumbent);
      }

      nodes[node.name] = node;
      for (final alias in aliases) {
        nodesByAlias[alias] = node;
      }
    }

    _addGitOnlyNodes(
      dirs: gitOnlyDirs,
      nodes: nodes,
      nodesByAlias: nodesByAlias,
      ggLog: log,
    );

    // The names the package managers resolve: a Dart name only ever means a
    // Dart package, an npm name an npm package — never a folder name.
    final nodesByResolvedName = _nodesByResolvedName(nodes);
    final stopAt = {
      for (final MapEntry(:key, :value) in nodesByResolvedName.entries)
        key: value.keys.toSet(),
    };

    // Estimate dependencies of all nodes.
    for (final node in nodes.values) {
      // Union of the dependencies declared by every manifest of the node, so
      // both the Dart and the TypeScript side of a cross-language repo
      // contribute edges. The two kinds are resolved separately: a dev-only
      // edge may later be cut to break a cycle, a regular one may not.
      final regularNames = <String>{
        for (final manifest in node.manifests) ...manifest.dependencies,
      };
      final devNames = <String>{
        for (final manifest in node.manifests) ...manifest.devDependencies,
      };

      // Resolve [names] to nodes, add the edges, and collect the resolved
      // primary names in [into]. Resolution goes through the aliases, which
      // is what lets a TypeScript package depending on the npm name of a
      // bridge reach the node that is primarily known under its Dart name.
      void addEdges(
        Iterable<String> names,
        Set<String> into,
        Map<String, Node> index,
      ) {
        for (final dependency in names) {
          final dependentNode = index[dependency];
          if (dependentNode == null || identical(dependentNode, node)) {
            continue;
          }

          into.add(dependentNode.name);

          // Keyed by the resolved primary name so aliases collapse to a
          // single edge.
          node.dependencies[dependentNode.name] = dependentNode;
          dependentNode.dependents[node.name] = node;
        }
      }

      // Compared after resolution, not before: two different names can be
      // aliases of the same node, and an edge that is regular under any name
      // must not end up marked dev-only.
      final regularTargets = <String>{};
      final devTargets = <String>{};
      addEdges(regularNames, regularTargets, nodesByAlias);
      addEdges(devNames, devTargets, nodesByAlias);

      // A package can reach another one of the graph through packages
      // outside of it. The manifest does not show that edge, the dependencies
      // the package manager resolved do. The walk ends at the packages of the
      // graph: their own dependencies are edges of their own.
      final indirectTargets = <String>{};
      for (final manifest in node.manifests) {
        final type = manifest.runtimeType;
        final read = switch (manifest) {
          DartPackageManifest() => resolvedDartDependencies,
          TypeScriptPackageManifest() => resolvedPnpmDependencies,
          _ => null,
        };
        if (read == null) {
          continue;
        }
        addEdges(
          read(node.directory, stopAt: stopAt[type]!, ggLog: log),
          indirectTargets,
          nodesByResolvedName[type]!,
        );
      }

      // The packages embedded in a Dart package - an `example/` app - are
      // developed and released with it, so what they depend on has to be
      // released first. They count as dev dependencies: an example often
      // uses packages that build on its host, and such a cycle is cut.
      final embeddedTargets = <String>{};
      if (node.manifests.any((m) => m is DartPackageManifest)) {
        addEdges(
          embeddedDartDependencies(node.directory, ggLog: log),
          embeddedTargets,
          nodesByResolvedName[DartPackageManifest]!,
        );
      }

      // A target reached at runtime is no dev-only one, even if the package
      // declares it as a dev dependency as well.
      node.indirectDependencies.addAll(
        indirectTargets.difference(regularTargets),
      );
      final devOnly = devTargets
          .union(embeddedTargets)
          .difference(regularTargets)
          .difference(indirectTargets);
      node.devOnlyDependencies.addAll(devOnly);
      node.embeddedDependencies.addAll(devOnly.difference(devTargets));
    }

    // Cut the cycles that close over a dev or an indirect edge, then report
    // whatever cycle is left as the error it is.
    final cycle = _breakCuttableCycles(nodes.values, log);
    if (cycle != null) {
      final part0 = red('Please remove circular dependency:\n');
      final part1 = yellow(cycle.map((n) => n.name).join(' -> '));
      throw Exception('$part0$part1');
    }

    // We want only root nodes.
    // A root node is a node that has no dependents.
    final rootNodes = nodes.values.where((node) => node.dependents.isEmpty);
    final result = <String, Node>{
      for (final item in rootNodes) item.name: item,
    };
    return result;
  }

  /// Returns all nodes that lie between the given nodes when moving strictly
  /// along a single hierarchy direction (only dependencies or only dependents)
  /// in the dependency forest.
  ///
  /// Semantics:
  /// - For every unordered pair of endpoints in [givenNodes], this method
  ///   determines the union of inner nodes (without endpoints) across all
  ///   simple directed paths that go exclusively via dependencies or
  ///   exclusively via dependents.
  /// - If multiple paths exist (e.g., diamond shape), the result contains the
  ///   union of all inner nodes on all such simple paths.
  /// - Endpoints are not included in the result.
  /// - The resulting list is unique and deterministically sorted by name.
  ///
  /// Edge cases:
  /// - If [givenNodes] has fewer than two nodes, an empty list is returned.
  /// - Nodes in [givenNodes] that are not present in [allNodes] are ignored.
  List<Node> getNodesBetween(
    Map<String, Node> allNodes,
    List<Node> givenNodes,
  ) {
    // Filter to nodes contained in allNodes and remove duplicates by identity
    // Collect all unique nodes
    final allowed = <Node>{};
    void collect(Node node) {
      if (allowed.contains(node)) {
        return;
      }
      allowed.add(node);
      for (final dep in node.dependencies.values) {
        collect(dep);
      }
    }

    for (final root in allNodes.values) {
      collect(root);
    }

    final endpoints = <Node>[];
    final seen = <Node>{};
    for (final n in givenNodes) {
      if (!allowed.contains(n)) {
        continue;
      }
      if (seen.contains(n)) {
        continue;
      }
      seen.add(n);
      endpoints.add(n);
    }

    if (endpoints.length < 2) {
      return <Node>[];
    }

    final resultSet = <Node>{};

    // Create a deterministic copy of allowed for neighbor filtering.
    final allowedByName = {for (final n in allowed) n.name: n};

    // Iterate over all unordered pairs (i < j).
    for (var i = 0; i < endpoints.length; i++) {
      for (var j = i + 1; j < endpoints.length; j++) {
        final a = endpoints[i];
        final b = endpoints[j];

        // Direction 1: dependencies only from A to B.
        List<Node> depsNeighbors(Node n) =>
            n.dependencies.values
                .where((x) => allowedByName.containsKey(x.name))
                .toList()
              ..sort((l, r) => l.name.compareTo(r.name));

        final pathsDeps = _allSimpleDirectedPaths(
          start: a,
          end: b,
          neighbors: depsNeighbors,
          allowed: allowed,
        );

        for (final p in pathsDeps) {
          _addInnerNodesToSet(p, resultSet);
        }

        // Direction 2: dependents only from A to B.
        List<Node> parentsNeighbors(Node n) =>
            n.dependents.values
                .where((x) => allowedByName.containsKey(x.name))
                .toList()
              ..sort((l, r) => l.name.compareTo(r.name));

        final pathsParents = _allSimpleDirectedPaths(
          start: a,
          end: b,
          neighbors: parentsNeighbors,
          allowed: allowed,
        );

        for (final p in pathsParents) {
          _addInnerNodesToSet(p, resultSet);
        }
      }
    }

    final result = resultSet.toList()..sort((l, r) => l.name.compareTo(r.name));
    return result;
  }

  /// Returns every directory below [directory] that may hold a package: its
  /// direct sub directories plus the sub directories of each of them that is a
  /// grouping folder. The result is sorted by path.
  ///
  /// Workspaces group their repositories in folders named after the
  /// organization a repository belongs to (`<workspace>/<org>/<repo>`). Such a
  /// grouping folder carries no manifest and no `.git`, so descending into it
  /// reaches the repositories, while a repository itself is never descended
  /// into. Packages nested inside a repository (`example/`, test fixtures, …)
  /// therefore stay invisible, exactly as in a flat workspace.
  List<Directory> packageCandidateDirs(Directory directory) {
    final result = <Directory>[];
    for (final dir in _subDirs(directory)) {
      result.add(dir);
      if (_isGroupingDir(dir)) {
        result.addAll(_subDirs(dir));
      }
    }
    return result..sort((a, b) => a.path.compareTo(b.path));
  }

  /// Returns the direct sub directories of [directory].
  List<Directory> _subDirs(Directory directory) =>
      directory.listSync().whereType<Directory>().toList();

  /// Returns true when [dir] groups repositories instead of being one: a
  /// visible folder that is neither a package nor a git repository.
  bool _isGroupingDir(Directory dir) {
    if (p.basename(dir.path).startsWith('.')) {
      return false;
    }
    if (languages.any((language) => language.isPackageDirectory(dir))) {
      return false;
    }
    return !hasGitEntry(dir);
  }

  /// Adds a node named after its folder for each of [dirs] to [nodes],
  /// unless a package or an earlier repo claims the name. Nothing depends on
  /// such a repo, so it stays out of [nodesByAlias].
  void _addGitOnlyNodes({
    required List<Directory> dirs,
    required Map<String, Node> nodes,
    required Map<String, Node> nodesByAlias,
    required GgLog ggLog,
  }) {
    for (final dir in dirs) {
      final name = p.basename(dir.path);
      final node = Node(
        name: name,
        directory: dir,
        manifest: GitOnlyPackageManifest(name: name),
      );
      final claimant = nodesByAlias[name] ?? nodes[name];
      if (claimant == null) {
        nodes[name] = node;
        continue;
      }
      _logDuplicatePackage(
        ggLog: ggLog,
        packageName: name,
        kept: claimant,
        ignored: node,
      );
    }
  }

  /// Whether [candidate] is the better checkout of a package [incumbent]
  /// claims the name of.
  ///
  /// A repository rename leaves the old checkout behind — the platform keeps
  /// redirecting the old name, so cloning it still succeeds — and the folder
  /// it sits in no longer matches the repository its own manifests declare.
  /// Preferring the folder that does match keeps the current checkout in the
  /// graph instead of whichever of the two happens to be visited first.
  bool _outranks(Node candidate, Node incumbent) =>
      _sitsInDeclaredRepoFolder(candidate) &&
      !_sitsInDeclaredRepoFolder(incumbent);

  /// Whether [node] sits in the folder named after the repository its own
  /// manifests declare. False when none of them declares one.
  bool _sitsInDeclaredRepoFolder(Node node) {
    final declared = _declaredRepoName(node);
    return declared != null && declared == p.basename(node.directory.path);
  }

  /// The repository name the manifests of [node] declare, e.g. `dna_dart` for
  /// `git+https://github.com/ggdna/dna_dart.git`, or null when none of them
  /// names a repository. The last path segment is the repository on every url
  /// shape the platforms hand out, so splitting is enough here.
  String? _declaredRepoName(Node node) {
    for (final manifest in node.manifests) {
      final segments = (manifest.repositoryUrl ?? '')
          .split(RegExp(r'[/:]'))
          .where((segment) => segment.isNotEmpty);

      if (segments.isNotEmpty) {
        return segments.last.replaceFirst(RegExp(r'\.git$'), '');
      }
    }
    return null;
  }

  /// Logs that two folders claim one package name and which of them is used.
  ///
  /// Naming both sides is what makes the message actionable: the folder that
  /// is dropped says nothing about the one it collided with, and the pair is
  /// what tells a leftover of a rename from two genuinely different packages.
  void _logDuplicatePackage({
    required GgLog ggLog,
    required String packageName,
    required Node kept,
    required Node ignored,
  }) {
    ggLog(yellow('Found duplicate package name: $packageName'));
    ggLog(yellow('  kept    ') + blue(kept.directory.path));
    ggLog(yellow('  ignored ') + blue(ignored.directory.path));

    // Only claimed when the ignored folder itself names another repository
    // than the one it sits in — two unrelated packages that happen to share a
    // name are a different problem and must not be reported as a rename.
    final declared = _declaredRepoName(ignored);
    final isLeftoverOfRename =
        declared != null &&
        declared != p.basename(ignored.directory.path) &&
        _sitsInDeclaredRepoFolder(kept);

    if (isLeftoverOfRename) {
      ggLog(
        yellow(
          '  Both folders hold $declared. The ignored one is left over from '
          'a rename and can be removed.',
        ),
      );
    }
  }

  /// Prints a node and its dependencies using indentation for hierarchy.
  void _printNode(Node node, GgLog ggLog, int indentation) {
    ggLog(' ' * indentation * 2 + node.name);
    for (final dependency in node.dependencies.values) {
      _printNode(dependency, ggLog, indentation + 1);
    }
  }

  /// Cuts dev and indirect edges until no cycle runs through one, and
  /// returns the cycle that is left, or null.
  ///
  /// pub accepts a cycle that closes over a dev dependency — `helix` tests
  /// against `gg_args` while `gg_args` builds on `helix` — but a release
  /// order cannot contain one. Cutting the dev edge keeps the order the
  /// regular dependencies demand. An indirect edge is a runtime chain and is
  /// only cut when no dev edge is left in the cycle: it is not declared by
  /// the package itself and may come from a resolution that is out of date.
  ///
  /// A cycle made of regular dependencies alone is left in place and
  /// returned; it is a real error.
  List<Node>? _breakCuttableCycles(Iterable<Node> nodes, GgLog log) {
    while (true) {
      final cycle = _findCycle(nodes);
      if (cycle == null) {
        return null;
      }

      final cut =
          _edgeToCut(cycle, (node) => node.devOnlyDependencies) ??
          _edgeToCut(cycle, (node) => node.indirectDependencies);
      if (cut == null) {
        return cycle;
      }
      final (from, to) = cut;
      final kind = from.embeddedDependencies.contains(to.name)
          ? 'embedded'
          : from.devOnlyDependencies.contains(to.name)
          ? 'dev'
          : 'indirect';

      from.dependencies.remove(to.name);
      from.devOnlyDependencies.remove(to.name);
      from.indirectDependencies.remove(to.name);
      from.embeddedDependencies.remove(to.name);
      to.dependents.remove(from.name);

      log(
        yellow(
          'Broke $kind dependency ${from.name} -> ${to.name} '
          'to resolve a cycle.',
        ),
      );
    }
  }

  /// The edge of [cycle] listed in [cuttable] of its source node, the one
  /// with the smallest target name, or null when there is none. Picked by
  /// name, so the same graph always yields the same order no matter which
  /// sequence the packages were read in.
  (Node, Node)? _edgeToCut(
    List<Node> cycle,
    Set<String> Function(Node node) cuttable,
  ) {
    (Node, Node)? result;
    for (var i = 0; i < cycle.length - 1; i++) {
      final from = cycle[i];
      final to = cycle[i + 1];
      if (!cuttable(from).contains(to.name)) {
        continue;
      }
      if (result == null || to.name.compareTo(result.$2.name) < 0) {
        result = (from, to);
      }
    }
    return result;
  }

  /// Indexes [nodes] per manifest type by the names their manifests of that
  /// type declare. A name a package manager resolves only ever means a
  /// package of its own language, never a folder name.
  static Map<Type, Map<String, Node>> _nodesByResolvedName(
    Map<String, Node> nodes,
  ) {
    final result = <Type, Map<String, Node>>{};
    for (final node in nodes.values) {
      for (final manifest in node.manifests) {
        (result[manifest.runtimeType] ??= {})[manifest.name] = node;
      }
    }
    return result;
  }

  /// Returns the nodes of one cycle, first and last entry equal, or `null`
  /// when [nodes] is acyclic.
  List<Node>? _findCycle(Iterable<Node> nodes) {
    final path = <Node>[];
    final onPath = <Node>{};
    final settled = <Node>{};

    List<Node>? visit(Node node) {
      if (onPath.contains(node)) {
        return <Node>[...path.sublist(path.indexOf(node)), node];
      }
      if (settled.contains(node)) {
        return null;
      }

      path.add(node);
      onPath.add(node);
      // Copied: the caller removes edges between two searches.
      for (final dependency in node.dependencies.values.toList()) {
        final cycle = visit(dependency);
        if (cycle != null) {
          return cycle;
        }
      }
      path.removeLast();
      onPath.remove(node);
      settled.add(node);
      return null;
    }

    for (final node in nodes) {
      final cycle = visit(node);
      if (cycle != null) {
        return cycle;
      }
    }
    return null;
  }

  /// Returns all simple directed paths from [start] to [end] using [neighbors].
  List<List<Node>> _allSimpleDirectedPaths({
    required Node start,
    required Node end,
    required Iterable<Node> Function(Node) neighbors,
    required Set<Node> allowed,
  }) {
    final paths = <List<Node>>[];

    void dfs(Node current, List<Node> path, Set<Node> onPath) {
      if (identical(current, end)) {
        // Store a copy of the current path.
        paths.add(List<Node>.from(path));
        return;
      }

      for (final next in neighbors(current)) {
        if (!allowed.contains(next)) {
          continue;
        }
        if (onPath.contains(next)) {
          // Avoid cycles on the current path.
          continue;
        }
        onPath.add(next);
        path.add(next);
        dfs(next, path, onPath);
        path.removeLast();
        onPath.remove(next);
      }
    }

    dfs(start, [start], {start});
    return paths;
  }

  /// Adds all inner nodes of the path (without first and last) to [set].
  void _addInnerNodesToSet(List<Node> path, Set<Node> set) {
    if (path.length <= 2) {
      // Direct neighbors or identical.
      return;
    }
    for (var i = 1; i < path.length - 1; i++) {
      set.add(path[i]);
    }
  }
}

/// Mock of Graph.
class MockGraph extends Mock implements Graph {}
