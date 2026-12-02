// @license
// Copyright (c) ggsuite
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'package:args/command_runner.dart';
import 'package:gg_local_package_dependencies/gg_local_package_dependencies.dart';
import 'package:gg_log/gg_log.dart';

/// The command line interface for GgLocalPackageDependencies
class GgLocalPackageDependencies extends Command<dynamic> {
  /// Constructor
  GgLocalPackageDependencies({required this.ggLog}) {
    addSubcommand(Graph(ggLog: ggLog));
    addSubcommand(ProcessingList(ggLog: ggLog));
    // The CLI lists packages only, like the other two commands.
    addSubcommand(
      SortedProcessingList(
        ggLog: ggLog,
        description:
            'Creates a sorted processing list of all packages in a folder',
        graph: Graph(ggLog: ggLog),
      ),
    );
  }

  /// The log function
  final GgLog ggLog;

  // ...........................................................................
  @override
  final name = 'ggLocalPackageDependencies';
  @override
  final description = 'Add your description here.';
}
