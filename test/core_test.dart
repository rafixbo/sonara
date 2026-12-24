import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:sonara/core/format.dart';
import 'package:sonara/core/id3.dart';
import 'package:sonara/core/library.dart';
import 'package:sonara/core/lyrics.dart';
import 'package:sonara/core/models.dart';
import 'package:sonara/core/online.dart';
import 'package:sonara/core/queue.dart';
import 'package:sonara/state/library_service.dart';
import 'package:sonara/state/player.dart';
import 'package:sonara/state/store.dart';

Track t(String id, {String title = '', String artist = ''}) => Track(
  id: id,
  title: title.isEmpty ? 'Song $id' : title,
  artist: artist.isEmpty ? 'Artist $id' : artist,
  album: 'Album $id',
  source: TrackSource.online,
  uri: 'https://example.com/$id.mp3',
  durationMs: 180000,
);

void main() {
  group('format', () {
    test('duration m:ss', () {
      expect(formatDuration(const Duration(minutes: 3, seconds: 7)), '3:07');
    });
    test('duration hours', () {
      expect(
        formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });
    test('duration null and zero', () {
      expect(formatDuration(null), '--:--');
      expect(formatDuration(Duration.zero), '0:00');
    });
    test('compact count', () {
      expect(formatCount(950), '950');
      expect(formatCount(1500), '1.5k');
      expect(formatCount(2000000), '2.0M');
    });
    test('bytes', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
    });
    test('relative date', () {
      final now = DateTime(2026, 12, 24, 18);
      expect(relativeDate(DateTime(2026, 12, 24, 17), now: now), 'Today');
      expect(relativeDate(DateTime(2026, 12, 20), now: now), '4d ago');
    });
    test('strip html', () {
      expect(
        stripHtml('<p>Hello <b>world</b> &amp; you</p>'),
        'Hello world & you',
      );
    });
    test('parse file name artist title', () {
      final parsed = parseFileName('Arnob - Tomar Jonno.mp3');
      expect(parsed.artist, 'Arnob');
      expect(parsed.title, 'Tomar Jonno');
    });
    test('parse file name no dash', () {
      final parsed = parseFileName('midnight_drive.mp3');
      expect(parsed.artist, '');
      expect(parsed.title, 'midnight drive');
    });
    test('audio extension check', () {
      expect(isAudioFile('a.MP3'), isTrue);
      expect(isAudioFile('a.flac'), isTrue);
      expect(isAudioFile('a.mp4'), isFalse);
    });
  });

  group('models', () {
    test('track json round trip', () {
      final track = t('1', title: 'X');
      final back = Track.fromJson(
        jsonDecode(jsonEncode(track.toJson())) as Map<String, dynamic>,
      );
      expect(back.id, '1');
      expect(back.title, 'X');
      expect(back.source, TrackSource.online);
      expect(back.durationMs, 180000);
    });
    test('track matches query', () {
      expect(t('1', title: 'Monsoon').matches('monsoon'), isTrue);
      expect(t('1').matches('zzz'), isFalse);
      expect(t('1').matches(''), isTrue);
    });
    test('playlist add dedupe and move', () {
      final playlist = Playlist(id: 'p', name: 'P', tracks: [t('1'), t('2')]);
      expect(playlist.add(t('1')), isFalse);
      expect(playlist.add(t('3')), isTrue);
      playlist.move(2, 0);
      expect(playlist.tracks.first.id, '3');
      expect(playlist.totalDurationMs, 540000);
    });
    test('history most recent first dedupe cap', () {
      var history = <HistoryEntry>[];
      history = recordPlayInHistory(history, t('1'));
      history = recordPlayInHistory(history, t('2'));
      history = recordPlayInHistory(history, t('1'));
      expect(history.map((e) => e.track.id), ['1', '2']);
      for (var i = 0; i < 250; i++) {
        history = recordPlayInHistory(history, t('x$i'), cap: 200);
      }
      expect(history.length, 200);
    });
    test('subscription json', () {
      final sub = Subscription(
        id: 's',
        title: 'Netlabels',
        kind: 'collection',
        feedUrl: 'netlabels',
      );
      final back = Subscription.fromJson(sub.toJson());
      expect(back.feedUrl, 'netlabels');
    });
  });

  group('queue', () {
    test('start and current', () {
      final queue = QueueState.start([t('1'), t('2')], startIndex: 1);
      expect(queue.current?.id, '2');
      expect(queue.hasNext, isFalse);
    });
    test('next on complete advances', () {
      final queue = QueueState.start([t('1'), t('2')]);
      expect(queue.nextIndexOnComplete(), 1);
      expect(
        QueueState.start([t('1')], startIndex: 0).nextIndexOnComplete(),
        isNull,
      );
    });
    test('repeat all wraps', () {
      final queue = QueueState.start(
        [t('1'), t('2')],
        startIndex: 1,
        repeat: RepeatMode.all,
      );
      expect(queue.nextIndexOnComplete(), 0);
      expect(queue.skipNext().current?.id, '1');
    });
    test('repeat one stays and cycles', () {
      final queue = QueueState.start([t('1'), t('2')], repeat: RepeatMode.one);
      expect(queue.nextIndexOnComplete(), 0);
      expect(queue.cycleRepeat().repeat, RepeatMode.off);
      expect(QueueState.start([t('1')]).cycleRepeat().repeat, RepeatMode.all);
    });
    test('skip previous at start stays', () {
      final queue = QueueState.start([t('1'), t('2')]);
      expect(queue.skipPrevious().current?.id, '1');
    });
    test('shuffle keeps current and unshuffle restores', () {
      final tracks = [t('1'), t('2'), t('3'), t('4')];
      var queue = QueueState.start(tracks, startIndex: 2);
      queue = queue.toggleShuffle(random: Random(42));
      expect(queue.current?.id, '3');
      expect(queue.tracks.length, 4);
      queue = queue.toggleShuffle();
      expect(queue.tracks.map((e) => e.id), ['1', '2', '3', '4']);
      expect(queue.current?.id, '3');
    });
    test('play next inserts after current', () {
      final queue = QueueState.start([t('1'), t('2')]).playNext(t('9'));
      expect(queue.tracks.map((e) => e.id), ['1', '9', '2']);
    });
    test('remove adjusts index', () {
      final queue = QueueState.start([
        t('1'),
        t('2'),
        t('3'),
      ], startIndex: 2).removeAt(0);
      expect(queue.current?.id, '3');
      expect(queue.index, 1);
    });
    test('move keeps current track', () {
      final queue = QueueState.start([t('1'), t('2'), t('3')]).move(2, 0);
      expect(queue.current?.id, '1');
    });
    test('clear upcoming and add', () {
      final queue = QueueState.start([t('1'), t('2'), t('3')]).clearUpcoming();
      expect(queue.tracks.length, 1);
      expect(queue.addToQueue(t('9')).tracks.length, 2);
    });
    test('jump bounds', () {
      final queue = QueueState.start([t('1')]);
      expect(queue.jumpTo(5).current?.id, '1');
      expect(queue.jumpTo(0).current?.id, '1');
    });
    test('sleep choices labels', () {
      expect(sleepTimerChoices.length, greaterThan(4));
      expect(sleepTimerLabel(15), '15 minutes');
      expect(sleepTimerLabel(0), 'Off');
    });
  });

  group('library', () {
    test('sort by title and artist', () {
      final tracks = [
        t('1', title: 'B', artist: 'Z'),
        t('2', title: 'A', artist: 'Y'),
      ];
      expect(sortTracks(tracks, LibrarySort.titleAsc).first.id, '2');
      expect(sortTracks(tracks, LibrarySort.artistAsc).first.id, '2');
    });
    test('group by album and artist', () {
      final tracks = [t('1'), t('2')];
      expect(groupByAlbum(tracks).length, 2);
      final same = [t('1', artist: 'Same'), t('2', artist: 'Same')];
      expect(groupByArtist(same)['Same']!.length, 2);
    });
    test('search local', () {
      expect(searchTracks([t('1', title: 'Rain')], 'rain').length, 1);
      expect(searchTracks([t('1')], 'zzz'), isEmpty);
    });
    test('backup encode decode merge', () {
      final backup = LibraryBackup(
        localTracks: [t('1')],
        playlists: [
          Playlist(id: 'p1', name: 'One', tracks: [t('1')]),
        ],
        favorites: [t('1')],
        history: [],
      );
      final decoded = LibraryBackup.decode(backup.encode());
      expect(decoded.localTracks.length, 1);
      expect(decoded.favorites.length, 1);
      final current = LibraryBackup(
        localTracks: [t('1')],
        playlists: [],
        favorites: [t('2')],
        history: [],
      );
      final counts = mergeBackup(current, decoded);
      expect(counts.tracks, 0);
      expect(counts.playlists, 1);
      expect(current.favorites.length, 2);
      expect(current.playlists.length, 1);
    });
    test('backup decode rejects junk', () {
      expect(() => LibraryBackup.decode('not json'), throwsA(anything));
    });
  });

  group('lyrics', () {
    test('parse synced lrc', () {
      final lyrics = parseLrc('[00:04.00]First line\n[00:08.50]Second');
      expect(lyrics.hasSynced, isTrue);
      expect(lyrics.synced.length, 2);
      expect(lyrics.synced.first.time, const Duration(seconds: 4));
      expect(
        lyrics.synced.last.time,
        const Duration(seconds: 8, milliseconds: 500),
      );
    });
    test('multiple timestamps one line', () {
      final lyrics = parseLrc('[00:01.00][00:05.00]Chorus');
      expect(lyrics.synced.length, 2);
      expect(lyrics.synced.every((l) => l.text == 'Chorus'), isTrue);
    });
    test('offset tag shifts lines', () {
      final lyrics = parseLrc('[offset:+500]\n[00:10.00]Line');
      expect(
        lyrics.synced.first.time,
        const Duration(seconds: 10, milliseconds: 500),
      );
    });
    test('metadata tags ignored, plain fallback', () {
      final lyrics = parseLrc('[ti:Title]\n[ar:Artist]\nJust words');
      expect(lyrics.hasSynced, isFalse);
      expect(lyrics.plain, 'Just words');
    });
    test('active index binary search', () {
      final lyrics = parseLrc('[00:00.00]A\n[00:10.00]B\n[00:20.00]C');
      expect(lyrics.activeIndexAt(const Duration(seconds: 5)), 0);
      expect(lyrics.activeIndexAt(const Duration(seconds: 10)), 1);
      expect(lyrics.activeIndexAt(const Duration(minutes: 1)), 2);
    });
    test('looks like lrc', () {
      expect(looksLikeLrc('[00:01.00]x'), isTrue);
      expect(looksLikeLrc('plain words'), isFalse);
    });
    test('lyrics from text detects lrc', () {
      expect(lyricsFromText('[00:01.00]x').hasSynced, isTrue);
      expect(lyricsFromText('a\nb').hasSynced, isFalse);
    });
    test('to lrc round trip', () {
      final lyrics = parseLrc('[00:04.25]Hello');
      expect(toLrc(lyrics), contains('[00:04.25] Hello'));
    });
    test('lrclib prefers synced', () {
      final lyrics = parseLrclibResponse(
        jsonEncode({
          'syncedLyrics': '[00:01.00]Synced',
          'plainLyrics': 'Plain',
          'instrumental': false,
        }),
      );
      expect(lyrics?.hasSynced, isTrue);
    });
    test('lrclib instrumental and empty', () {
      expect(
        parseLrclibResponse(jsonEncode({'instrumental': true}))?.plain,
        contains('Instrumental'),
      );
      expect(parseLrclibResponse(jsonEncode({})), isNull);
    });
    test('lrclib search picks synced match', () {
      final lyrics = parseLrclibSearch(
        jsonEncode([
          {'plainLyrics': 'plain only'},
          {'syncedLyrics': '[00:02.00]yes'},
        ]),
      );
      expect(lyrics?.hasSynced, isTrue);
    });
    test('lyrics json round trip', () {
      final lyrics = parseLrc('[00:01.00]Hi');
      final back = Lyrics.fromJson(lyrics.toJson());
      expect(back.synced.first.text, 'Hi');
      expect(back.hasSynced, isTrue);
    });
  });

  group('online parsing', () {
    test('archive search parse', () {
      final items = parseArchiveSearch(
        jsonEncode({
          'response': {
            'docs': [
              {
                'identifier': 'abc',
                'title': 'Album',
                'creator': 'Band',
                'date': '2020-01-01T00:00:00Z',
                'downloads': 42,
              },
              {'title': 'No id'},
            ],
          },
        }),
      );
      expect(items.length, 1);
      expect(items.first.artworkUrl, contains('archive.org/services/img/abc'));
      expect(items.first.downloads, 42);
    });
    test('archive metadata picks mp3 dedupes samples', () {
      const item = ArchiveItem(
        identifier: 'abc',
        title: 'Album',
        creator: 'Band',
      );
      final tracks = parseArchiveMetadata(
        jsonEncode({
          'files': [
            {'name': '01 Song.mp3', 'size': '1000', 'length': '180.5'},
            {'name': '01 Song_sample.mp3', 'size': '100'},
            {'name': '01 Song.flac', 'size': '9000'},
            {'name': '02 Next_vbr.mp3', 'size': '2000', 'length': '210'},
            {'name': 'cover.jpg', 'size': '10'},
          ],
        }),
        item: item,
      );
      expect(tracks.length, 2);
      expect(
        tracks.first.uri,
        'https://archive.org/download/abc/01%20Song.mp3',
      );
      expect(tracks.first.durationMs, 180500);
      expect(tracks.last.durationMs, 210000);
    });
    test('audius parse stream url and skip non-streamable', () {
      final tracks = parseAudiusTracks(
        jsonEncode({
          'data': [
            {
              'id': 'xyz',
              'title': 'Track',
              'duration': 200,
              'genre': 'Electronic',
              'is_streamable': true,
              'stream': {'url': 'https://cdn.example.com/xyz.mp3'},
              'user': {'name': 'DJ'},
              'artwork': {'480x480': 'https://img/480.jpg'},
            },
            {
              'id': 'no',
              'title': 'Hidden',
              'is_streamable': false,
              'user': {'name': 'DJ'},
            },
          ],
        }),
        host: AudiusApi.defaultHost,
      );
      expect(tracks.length, 1);
      // Playback re-resolves through the fresh stream endpoint,
      // never the signed node URL from search results.
      expect(
        tracks.first.uri,
        'https://discoveryprovider.audius.co/v1/tracks/xyz/stream'
        '?app_name=Sonara',
      );
      expect(tracks.first.artworkUrl, 'https://img/480.jpg');
      expect(tracks.first.durationMs, 200000);
    });
    test('playback url repairs saved signed audius urls', () {
      final saved = Track(
        id: 'audius:6xxEZ',
        title: 'Adho Raat',
        artist: 'Mahtim Shakib',
        source: TrackSource.online,
        uri: 'https://dead-node.example.com/tracks/cidstream/abc?sig=x',
      );
      expect(
        playbackUrlFor(saved),
        'https://discoveryprovider.audius.co/v1/tracks/6xxEZ/stream'
        '?app_name=Sonara',
      );
      final archive = Track(
        id: 'archive:item/song.mp3',
        title: 'Song',
        artist: 'Band',
        source: TrackSource.online,
        uri: 'https://archive.org/download/item/song.mp3',
      );
      expect(playbackUrlFor(archive), archive.uri);
    });
    test('audius skips streamless and zero-duration entries', () {
      final tracks = parseAudiusTracks(
        jsonEncode({
          'data': [
            {
              'id': 'a',
              'title': 'No stream',
              'duration': 100,
              'is_streamable': true,
            },
            {
              'id': 'b',
              'title': 'Zero duration',
              'duration': 0,
              'is_streamable': true,
              'stream': {'url': 'https://cdn.example.com/b.mp3'},
            },
          ],
        }),
        host: AudiusApi.defaultHost,
      );
      expect(tracks, isEmpty);
    });
    test('archive prefers mobile derivative over huge original', () {
      const item = ArchiveItem(
        identifier: 'abc',
        title: 'Album',
        creator: 'Band',
      );
      final tracks = parseArchiveMetadata(
        jsonEncode({
          'files': [
            {
              'name': '01 Song_320kb.mp3',
              'size': '${60 * 1024 * 1024}',
              'format': '320Kbps MP3',
            },
            {
              'name': '01 Song_128kb.mp3',
              'size': '${5 * 1024 * 1024}',
              'format': '128Kbps MP3',
            },
            {
              'name': '01 Song_64kb.mp3',
              'size': '${2 * 1024 * 1024}',
              'format': '64Kbps MP3',
            },
          ],
        }),
        item: item,
      );
      expect(tracks.length, 1);
      expect(tracks.first.uri, contains('01%20Song_128kb.mp3'));
    });
    test('search variants cover bengali transliteration', () {
      final adho = searchQueryVariants('Adho Raat a jodi ghum');
      expect(adho.first, 'Adho Raat a jodi ghum');
      expect(adho, contains('Adho Raat'));
      final nilche = searchQueryVariants('Tumar Jonno Nilche Tara');
      expect(nilche, contains('Tomar Jonno Nilche Tara'));
      expect(searchQueryVariants('lofi'), ['lofi']);
      expect(searchQueryVariants('  '), isEmpty);
    });
    test('clean track title strips upload noise', () {
      expect(
        cleanTrackTitle('Tomar_Jonno_Nilche_Tara-Arnob[Lyrics](128k)'),
        'Tomar Jonno Nilche Tara-Arnob',
      );
      expect(
        cleanTrackTitle('Adho Raat _ Talat Mahmood (MP3_320K)'),
        'Adho Raat Talat Mahmood',
      );
    });
    test('collections curated', () {
      expect(archiveCollections.length, greaterThanOrEqualTo(4));
      expect(archiveCollections.first.id, 'netlabels');
    });
  });

  group('settings and equalizer', () {
    test('settings json round trip defaults black', () {
      final settings = AppSettings();
      expect(settings.themeMode, AppThemeMode.black);
      final back = AppSettings.fromJson(settings.toJson());
      expect(back.themeMode, AppThemeMode.black);
      expect(back.dataSaver, isFalse);
    });
    test('equalizer presets interpolate bands', () {
      final gains = presetGainsForBands('Bass', 5);
      expect(gains.length, 5);
      expect(gains.first, greaterThan(gains.last));
      expect(presetGainsForBands('Flat', 3), [0, 0, 0]);
      expect(presetGainsForBands('Unknown', 2), [0, 0]);
    });
    test('demo tracks original and complete', () {
      final demos = demoTracks();
      expect(demos.length, 3);
      expect(demos.every((d) => d.source == TrackSource.demo), isTrue);
      expect(demos.every((d) => d.uri.endsWith('.mp3')), isTrue);
      expect(demos.every((d) => d.durationMs != null), isTrue);
    });
  });

  group('extra coverage', () {
    test('format count millions and bytes gb', () {
      expect(formatCount(2500000), '2.5M');
      expect(formatBytes(2 * 1024 * 1024 * 1024), '2.0 GB');
    });
    test('relative date yesterday and weeks', () {
      final now = DateTime(2026, 12, 24);
      expect(relativeDate(DateTime(2026, 12, 23), now: now), 'Yesterday');
      expect(relativeDate(DateTime(2026, 12, 10), now: now), '2w ago');
    });
    test('strip html entities numeric', () {
      expect(stripHtml('A &#65; &quot;B&quot;'), 'A A "B"');
    });
    test('parse filename track number', () {
      final parsed = parseFileName('01. Artist - Title.mp3');
      expect(parsed.artist, 'Artist');
      expect(parsed.title, 'Title');
    });
    test('queue empty safe', () {
      const queue = QueueState();
      expect(queue.current, isNull);
      expect(queue.nextIndexOnComplete(), isNull);
      expect(queue.skipNext().isEmpty, isTrue);
    });
    test('queue shuffle start keeps chosen current', () {
      final queue = QueueState.start(
        [t('1'), t('2'), t('3')],
        startIndex: 1,
        shuffle: true,
        random: Random(7),
      );
      expect(queue.current?.id, '2');
      expect(queue.shuffle, isTrue);
    });
    test('lyrics empty and plain json', () {
      expect(const Lyrics().isEmpty, isTrue);
      final back = Lyrics.fromJson(
        const Lyrics(plain: 'hello', source: 'embedded').toJson(),
      );
      expect(back.plain, 'hello');
      expect(back.hasPlain, isTrue);
    });
    test('lrc sorts out of order lines', () {
      final lyrics = parseLrc('[00:20.00]B\n[00:05.00]A');
      expect(lyrics.synced.first.text, 'A');
    });
    test('archive metadata no mp3 empty', () {
      const item = ArchiveItem(identifier: 'x', title: 'X', creator: 'Y');
      expect(
        parseArchiveMetadata(
          jsonEncode({
            'files': [
              {'name': 'a.flac'},
            ],
          }),
          item: item,
        ),
        isEmpty,
      );
    });
    test('audius empty data', () {
      expect(
        parseAudiusTracks(jsonEncode({'data': []}), host: 'https://h'),
        isEmpty,
      );
    });
    test('settings unknown theme falls back black', () {
      expect(
        AppSettings.fromJson({'themeMode': 'nope'}).themeMode,
        AppThemeMode.black,
      );
    });
    test('equalizer single band and zero bands', () {
      expect(presetGainsForBands('Bass', 1), [1]);
      expect(presetGainsForBands('Bass', 0), isEmpty);
    });
  });

  group('id3', () {
    test('parses bundled demo mp3 tags and lyrics', () {
      final bytes = File('assets/demo/midnight-drive.mp3').readAsBytesSync();
      final tag = parseId3(Uint8List.fromList(bytes.sublist(0, 512 * 1024)));
      expect(tag.title, contains('Midnight Drive'));
      expect(tag.artist, 'Sonara Demo');
      expect(tag.album, 'Sonara Demo Tracks');
      expect(tag.lyrics, contains('City lights'));
      expect(tag.pictureBytes, isNotNull);
    });
    test('junk bytes give empty tags', () {
      expect(parseId3(Uint8List.fromList([1, 2, 3])).isEmpty, isTrue);
    });
  });

  group('v1.2 playback/lyrics regressions', () {
    test('archive clock lengths parse', () {
      expect(parseArchiveLength('04:29'), 269);
      expect(parseArchiveLength('1:02:03'), 3723);
      expect(parseArchiveLength('269.5'), 269.5);
      expect(parseArchiveLength(''), isNull);
      expect(parseArchiveLength('abc'), isNull);
    });
    test('lyrics title cleaning strips upload noise', () {
      expect(
        cleanLyricsTitle('Tomar_Jonno_Nilche_Tara-Arnob[Lyrics](128k)'),
        contains('Nilche Tara'),
      );
      expect(
        cleanLyricsTitle('Adho Raat Talat Mahmood Cover (256k)'),
        isNot(contains('256k')),
      );
    });
    test('lrclib search rejects wrong song, picks scored match', () {
      final body = jsonEncode([
        {
          'trackName': 'Need Somebody Else',
          'artistName': 'Other Artist',
          'duration': 100,
          'syncedLyrics': '[00:01.00]wrong',
        },
        {
          'trackName': 'Majhe Majhe Tobo Dekha Pai',
          'artistName': 'Debojit Saha',
          'duration': 240,
          'syncedLyrics': '[00:01.00]right',
        },
      ]);
      final lyrics = parseLrclibSearch(
        body,
        trackName: 'Majhe Majhe Tobo Dekha Pai',
        artistName: 'Uploader Name',
        durationSeconds: 241,
      );
      expect(lyrics?.plain, contains('right'));
      final none = parseLrclibSearch(
        body,
        trackName: 'Completely Different Song',
        artistName: 'Nobody',
        durationSeconds: 999,
      );
      expect(none, isNull);
    });
    test('audius gated tracks filtered and genre is not album', () {
      final tracks = parseAudiusTracks(
        jsonEncode({
          'data': [
            {
              'id': 'a1',
              'title': 'Song One',
              'genre': 'Pop',
              'duration': 200,
              'is_streamable': true,
              'access': {'stream': true},
              'stream': {'url': 'https://node/x'},
              'user': {'name': 'Artist'},
            },
            {
              'id': 'a2',
              'title': 'Gated Song',
              'genre': 'Pop',
              'duration': 200,
              'is_streamable': true,
              'access': {'stream': false},
              'stream': {'url': 'https://node/y'},
              'user': {'name': 'Artist'},
            },
          ],
        }),
        host: 'https://h',
      );
      expect(tracks, hasLength(1));
      expect(tracks.single.album, isEmpty);
      expect(tracks.single.genre, 'Pop');
    });
  });
}
