
import 'package:flutter/material.dart';
import 'package:log/core/core_services.dart';
import 'package:get_it/get_it.dart';
import '../controllers/note_controller.dart';
import '../services/note_service.dart';
import '../screens/notes_screen.dart';

export '../models/note_entity.dart';
export '../services/note_service.dart';
export '../controllers/note_controller.dart';
export '../screens/notes_screen.dart';
export '../screens/note_write_screen.dart';
export '../widgets/note_options_sheet.dart';

class NotesModule implements AppModule {
  @override
  String get id => 'notes';

  @override
  String get name => 'Journal & Notes';

  @override
  String get description => 'Daily logs and notes tracking';

  @override
  bool get isPremium => false;

  @override
  Future<void> initialize() async {
    GetIt.instance.registerLazySingleton(() => NoteService());
    GetIt.instance.registerLazySingleton(() => NoteController());
    // Register NoteService as the JournalLogger so other modules (e.g. pomodoro) can log entries
    GetIt.instance.registerLazySingleton<JournalLogger>(
      () => _NoteJournalLogger(GetIt.instance<NoteService>()),
    );
  }

  @override
  Future<void> shutdown() async {
    GetIt.instance.unregister<NoteController>();
    GetIt.instance.unregister<NoteService>();
  }

  @override
  Widget buildDashboardWidget(BuildContext context) {
    return const SizedBox.shrink();
  }

  @override
  List<NavigationItem> getNavigationItems(BuildContext context) {
    return [
      NavigationItem(
        icon: Icons.book,
        label: 'Notes',
        route: '/notes',
        builder: (context) => const NotesScreen(),
      ),
    ];
  }
}

class _NoteJournalLogger implements JournalLogger {
  final NoteService _noteService;

  _NoteJournalLogger(this._noteService);

  @override
  Future<void> createEntry({
    required String title,
    required String body,
    String? category,
    Map<String, dynamic>? metadata,
  }) {
    return _noteService.createEntry(
      title,
      body,
      '📝',
      category == null ? const <String>[] : <String>[category],
    );
  }
}
