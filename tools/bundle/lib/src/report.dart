/// What the bundler found, file by file.
library;

/// Errors fail the build. Warnings point at content that is almost certainly
/// a mistake but is still safe. Notices say what was skipped.
enum Severity { error, warning, notice }

class Diagnostic {
  const Diagnostic(this.severity, this.file, this.where, this.message);

  final Severity severity;

  /// Path under `content/`, e.g. `pathways/fever.yaml`; empty for the tree.
  final String file;

  /// Where in the file, e.g. `differentials[cause_a].likely_test`.
  final String where;
  final String message;

  @override
  String toString() {
    final at = [
      if (file.isNotEmpty) 'content/$file',
      if (where.isNotEmpty) where,
    ].join(': ');
    return '${severity.name}: ${at.isEmpty ? '' : '$at: '}$message';
  }
}

/// A place in a content file, for messages.
class Loc {
  const Loc(this.file, [this.where = '']);

  final String file;
  final String where;

  Loc key(String key) => Loc(file, where.isEmpty ? key : '$where.$key');

  /// A list item, named by its id when it has one.
  Loc item(int index, [String? id]) => Loc(file, '$where[${id ?? index}]');

  /// A list item, named by its `id` key if it has one, before that is
  /// checked.
  Loc entry(int index, Object? item) => switch (item) {
    {'id': final String id} => this.item(index, id),
    _ => this.item(index),
  };
}

class Report {
  final List<Diagnostic> all = [];

  void error(Loc at, String message) => _add(Severity.error, at, message);

  void warning(Loc at, String message) => _add(Severity.warning, at, message);

  void notice(Loc at, String message) => _add(Severity.notice, at, message);

  Iterable<Diagnostic> get errors =>
      all.where((d) => d.severity == Severity.error);

  Iterable<Diagnostic> get warnings =>
      all.where((d) => d.severity == Severity.warning);

  bool get hasErrors => errors.isNotEmpty;

  void _add(Severity severity, Loc at, String message) =>
      all.add(Diagnostic(severity, at.file, at.where, message));
}
