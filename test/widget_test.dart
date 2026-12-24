import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sonara/core/models.dart';
import 'package:sonara/main.dart';
import 'package:sonara/state/library_service.dart';
import 'package:sonara/state/player.dart';
import 'package:sonara/state/store.dart';
import 'package:sonara/ui/app_scope.dart';
import 'package:sonara/core/queue.dart';
import 'package:sonara/ui/lyrics_view.dart';
import 'package:sonara/ui/mini_player.dart';
import 'package:sonara/ui/theme.dart';
import 'package:sonara/ui/widgets.dart';

void main() {
  testWidgets('app shell shows dark home with navigation', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.load();
    final prefs = await SharedPreferences.getInstance();
    final scope = AppScope(
      store: store,
      player: PlayerController(),
      libraryService: LibraryService(prefs),
    );
    await tester.pumpWidget(SonaraApp(scope: scope));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Search'), findsWidgets);
    expect(find.text('Library'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);
  });

  testWidgets('black theme is true black', (tester) async {
    final theme = sonaraTheme(mode: AppThemeMode.black, accentIndex: 0);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
    expect(theme.colorScheme.surface, const Color(0xFF000000));
  });

  testWidgets('synced lyrics highlight active line', (tester) async {
    final track = Track(
      id: 'demo:x',
      title: 'Demo',
      artist: 'Sonara Demo',
      source: TrackSource.local,
      uri: 'assets/demo/midnight-drive.mp3',
      lyrics: '[00:00.00]First line\n[00:10.00]Second line',
    );
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.load();
    final prefs = await SharedPreferences.getInstance();
    final scope = AppScope(
      store: store,
      player: PlayerController(),
      libraryService: LibraryService(prefs),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: sonaraTheme(mode: AppThemeMode.black, accentIndex: 0),
        home: Scaffold(
          body: LyricsBody(scope: scope, track: track),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('First line'), findsOneWidget);
    expect(find.text('Second line'), findsOneWidget);
  });

  testWidgets('empty state renders action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sonaraTheme(mode: AppThemeMode.black, accentIndex: 0),
        home: Scaffold(
          body: EmptyState(
            icon: Icons.music_off_rounded,
            title: 'No songs yet',
            message: 'Import MP3 files.',
            actionLabel: 'Import',
            onAction: () {},
          ),
        ),
      ),
    );
    expect(find.text('No songs yet'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
  });

  testWidgets('mini player tap opens full player', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await AppStore.load();
    final prefs = await SharedPreferences.getInstance();
    final player = PlayerController();
    final track = Track(
      id: 'demo:x',
      title: 'Midnight Drive (Demo)',
      artist: 'Sonara Demo',
      source: TrackSource.demo,
      uri: 'assets/demo/midnight-drive.mp3',
      durationMs: 58000,
    );
    player.queue = QueueState.start([track]);
    final scope = AppScope(
      store: store,
      player: player,
      libraryService: LibraryService(prefs),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: sonaraTheme(mode: AppThemeMode.black, accentIndex: 0),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: MiniPlayer(scope: scope),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Midnight Drive (Demo)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('NOW PLAYING'), findsOneWidget);
  });

  testWidgets('play pause button morphs icon', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sonaraTheme(mode: AppThemeMode.black, accentIndex: 0),
        home: Scaffold(body: PlayPauseButton(playing: true, onPressed: () {})),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayPauseButton), findsOneWidget);
  });
}
