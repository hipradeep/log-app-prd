import 'dart:async';
import '../services/database_service.dart';

/// Helpers for turning SQLite queries into change-driven streams.
///
/// SQLite has no live snapshots, so services re-run their query whenever
/// [DatabaseService.onDataChanged] reports a write for a matching source.
class DbStreamUtils {
  DbStreamUtils._();

  /// Emits [query] immediately, then again after every data change whose
  /// source is in [sources] (or for every change when [sources] is null).
  static Stream<T> watch<T>(
    Future<T> Function() query, {
    Set<String>? sources,
  }) async* {
    yield await query();
    await for (final source in DatabaseService.instance.onDataChanged) {
      if (sources == null || sources.contains(source)) {
        yield await query();
      }
    }
  }
}
