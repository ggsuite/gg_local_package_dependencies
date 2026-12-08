// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Returns the names of all packages the Dart package in [dir] needs to run,
/// directly or through other packages, as `dart pub get` resolved them.
///
/// Read from `.dart_tool/package_graph.json`, starting at the regular
/// dependencies of the package: a dev dependency and whatever only it pulls in
/// is left out, as is the package itself. A repo that reaches another one only
/// through a package outside the folder still has to be released after it —
/// the manifest alone does not show that edge, the resolved graph does.
///
/// Returns an empty set when the file is missing or unreadable, e.g. before
/// the first `dart pub get`.
Set<String> resolvedDependencies(Directory dir) {
  final file = File(p.join(dir.path, '.dart_tool', 'package_graph.json'));
  if (!file.existsSync()) {
    return <String>{};
  }

  final Map<String, List<String>> dependenciesOf;
  final List<String> roots;
  try {
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    roots = (json['roots'] as List<dynamic>).cast<String>();
    dependenciesOf = {
      for (final package in json['packages'] as List<dynamic>)
        (package as Map<String, dynamic>)['name'] as String:
            ((package['dependencies'] as List<dynamic>?) ?? const <dynamic>[])
                .cast<String>(),
    };
  } catch (_) {
    return <String>{};
  }

  final result = <String>{};
  final open = [for (final root in roots) ...?dependenciesOf[root]];
  while (open.isNotEmpty) {
    final name = open.removeLast();
    if (result.add(name)) {
      open.addAll(dependenciesOf[name] ?? const <String>[]);
    }
  }
  return result..removeAll(roots);
}
