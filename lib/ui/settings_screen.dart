/// Settings: theme/accent, equalizer presets, battery savers,
/// library backup export/import, about and honest source notes.
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../state/player.dart';
import '../state/store.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scope.store,
      builder: (context, _) {
        final settings = scope.store.settings;
        final scheme = Theme.of(context).colorScheme;
        return ListView(
          padding: const EdgeInsets.only(bottom: 34),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Settings',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
            ),
            const SectionHeader(title: 'Appearance'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SegmentedButton<AppThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: AppThemeMode.black,
                    label: Text('Black'),
                    icon: Icon(Icons.dark_mode_rounded),
                  ),
                  ButtonSegment(
                    value: AppThemeMode.dark,
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: AppThemeMode.light,
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: AppThemeMode.system,
                    label: Text('System'),
                  ),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (selection) {
                  settings.themeMode = selection.first;
                  scope.store.saveSettings();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                'Black is true #000000: on AMOLED screens those pixels '
                'are off, which is the single biggest battery saver in '
                'the app.',
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4),
              ),
            ),
            const SectionHeader(title: 'Accent colour'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < accentPalette.length; i++)
                    Semantics(
                      button: true,
                      label: accentPalette[i].name,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          settings.accentIndex = i;
                          scope.store.saveSettings();
                        },
                        child: AnimatedContainer(
                          duration: Motion.standard,
                          curve: Motion.easeOut,
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: accentPalette[i].color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: settings.accentIndex == i
                                  ? scheme.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: settings.accentIndex == i
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.black,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SectionHeader(title: 'Sound'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final preset in equalizerPresets.keys)
                    ChoiceChip(
                      label: Text(preset),
                      selected: settings.equalizerPreset == preset,
                      onSelected: (_) async {
                        settings.equalizerPreset = preset;
                        await scope.store.saveSettings();
                        final applied =
                            await scope.player.applyEqualizerPreset(preset);
                        if (!applied && context.mounted) {
                          showSonaraSnack(
                            context,
                            'Equalizer is available in the Android app; '
                            'this platform has no system equalizer.',
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: const Text('Skip silence'),
              subtitle: const Text(
                'Shortens silent gaps and long intros',
              ),
              value: settings.skipSilence,
              onChanged: (value) async {
                settings.skipSilence = value;
                await scope.store.saveSettings();
                await scope.player.setSkipSilence(value);
              },
            ),
            const SectionHeader(title: 'Battery'),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: const Text('Data saver'),
              subtitle: const Text(
                'Smaller artwork and fewer online requests; lyrics and '
                'metadata stay cached on device',
              ),
              value: settings.dataSaver,
              onChanged: (value) {
                settings.dataSaver = value;
                scope.store.saveSettings();
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Text(
                'Sonara is built for low drain: true-black UI, hardware '
                'audio decoding, no background polling or sync loops, '
                'no analytics or trackers, and the playback service '
                'only runs while music plays. Search is debounced and '
                'lyrics/artwork are cached, so repeat plays are local.',
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.45),
              ),
            ),
            const SectionHeader(title: 'Library backup'),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.upload_file_rounded),
              title: const Text('Export library backup'),
              subtitle: const Text(
                'Playlists, favourites, history and local track list '
                'as one JSON file',
              ),
              onTap: () => _exportBackup(context),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.download_rounded),
              title: const Text('Import library backup'),
              subtitle: const Text('Merges without duplicating'),
              onTap: () => _importBackup(context),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const Icon(Icons.history_rounded),
              title: const Text('Clear listening history'),
              onTap: () async {
                await scope.store.clearHistory();
                if (context.mounted) {
                  showSonaraSnack(context, 'History cleared');
                }
              },
            ),
            const SectionHeader(title: 'About'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.asset(
                          'assets/brand/logo-512.png',
                          width: 52,
                          height: 52,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.graphic_eq_rounded,
                            size: 44,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sonara 1.0.0',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text('Online MP3 player with synced lyrics'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Online music comes from legal sources only: Audius '
                    '(artists\u2019 own uploads) and Internet Archive '
                    'audio collections (public domain and Creative '
                    'Commons). Lyrics come from LRCLIB, embedded MP3 '
                    'tags, or sidecar .lrc files, cached on device. '
                    'No account, no video, no YouTube fetching, no '
                    'trackers. Demo tracks are original songs made '
                    'for Sonara.',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _exportBackup(BuildContext context) async {
    final json = scope.store.exportBackup();
    try {
      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(text: json, subject: 'Sonara library backup'),
        );
        return;
      }
      final docs = await getApplicationDocumentsDirectory();
      final file = File('${docs.path}/sonara-library-backup.json');
      await file.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Sonara library backup',
        ),
      );
    } on Object catch (error) {
      if (context.mounted) {
        showSonaraSnack(context, 'Export failed: $error');
      }
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked.isEmpty) return;
      final bytes = await picked.first.readAsBytes();
      final merged = await scope.store.importBackup(utf8.decode(bytes));
      if (context.mounted) {
        showSonaraSnack(
          context,
          'Imported ${merged.playlists} playlists, '
          '${merged.favorites} favourites, ${merged.tracks} tracks',
        );
      }
    } on Object catch (error) {
      if (context.mounted) {
        showSonaraSnack(context, 'Import failed: $error');
      }
    }
  }
}
