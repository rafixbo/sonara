/// Sonara — online MP3 player with synced lyrics.
///
/// Dark-black AMOLED flagship UI, smooth Android motion everywhere,
/// legal online sources only (Audius + Internet Archive), local MP3
/// library, LRCLIB lyrics cached on device, no account, no video,
/// no trackers, built for the lowest battery drain.
library;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'state/library_service.dart';
import 'state/player.dart';
import 'state/store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/library_screen.dart';
import 'ui/mini_player.dart';
import 'ui/search_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Edge-to-edge Android feel: content draws behind transparent
  // system bars, icons stay readable on true black.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final store = await AppStore.load();
  final player = PlayerController(
    onTrackPlayed: (track) => store.recordPlay(track),
  );
  final prefs = await SharedPreferences.getInstance();
  final scope = AppScope(
    store: store,
    player: player,
    libraryService: LibraryService(prefs),
  );

  // Background playback + media notification. If the platform has
  // no media session (some web/desktop cases), playback still works
  // in-app; the failure is logged, never fatal.
  try {
    final handler = await AudioService.init(
      builder: () => SonaraAudioHandler(player),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'dev.rafixbo.sonara.playback',
        androidNotificationChannelName: 'Sonara playback',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
      ),
    );
    player.handler = handler;
  } on Object catch (error) {
    debugPrint('Sonara audio service unavailable: $error');
  }

  await player.setSkipSilence(store.settings.skipSilence);
  if (store.settings.equalizerPreset != 'Flat') {
    await player.applyEqualizerPreset(store.settings.equalizerPreset);
  }

  runApp(SonaraApp(scope: scope));
}

class SonaraApp extends StatelessWidget {
  const SonaraApp({super.key, required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scope.store,
      builder: (context, _) {
        final settings = scope.store.settings;
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        return MaterialApp(
          title: 'Sonara',
          debugShowCheckedModeBanner: false,
          theme: sonaraTheme(
            mode: settings.themeMode,
            accentIndex: settings.accentIndex,
            systemBrightness: platformBrightness,
          ),
          home: ShellScreen(scope: scope),
        );
      },
    );
  }
}

/// App shell: animated bottom navigation, tab cross-fade/slide,
/// mini-player docked above the navigation bar.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.scope});

  final AppScope scope;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _tab = 0;
  int _seenErrorTick = 0;

  @override
  void initState() {
    super.initState();
    widget.scope.player.addListener(_showPlaybackErrors);
  }

  @override
  void dispose() {
    widget.scope.player.removeListener(_showPlaybackErrors);
    super.dispose();
  }

  /// Playback failures (dead stream, skipped track) always reach
  /// the user as a message — never a silent stall.
  void _showPlaybackErrors() {
    final player = widget.scope.player;
    if (player.errorTick == _seenErrorTick || player.lastError == null) {
      return;
    }
    _seenErrorTick = player.errorTick;
    if (mounted) showSonaraSnack(context, player.lastError!);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(scope: widget.scope),
      SearchScreen(scope: widget.scope),
      LibraryScreen(scope: widget.scope),
      SettingsScreen(scope: widget.scope),
    ];
    return Scaffold(
      // Pages stay alive (scroll position, loaded shelves) and
      // cross-fade fast, YouTube-style, instead of rebuilding.
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            for (var i = 0; i < pages.length; i++)
              Positioned.fill(
                child: ExcludeSemantics(
                  excluding: _tab != i,
                  child: TickerMode(
                    enabled: _tab == i,
                    child: IgnorePointer(
                      ignoring: _tab != i,
                      child: AnimatedOpacity(
                        opacity: _tab == i ? 1 : 0,
                        duration: Motion.standard,
                        curve: Motion.easeOut,
                        child: AnimatedSlide(
                          offset: _tab == i
                              ? Offset.zero
                              : const Offset(0.015, 0),
                          duration: Motion.standard,
                          curve: Motion.emphasizedCurve,
                          child: pages[i],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MiniPlayer(scope: widget.scope),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: GlassSurface(
                radius: 26,
                blur: false,
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (index) {
                    HapticFeedback.selectionClick();
                    setState(() => _tab = index);
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.search_outlined),
                      selectedIcon: Icon(Icons.search_rounded),
                      label: 'Search',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.library_music_outlined),
                      selectedIcon: Icon(Icons.library_music_rounded),
                      label: 'Library',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings_rounded),
                      label: 'Settings',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
