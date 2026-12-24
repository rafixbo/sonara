/// Minimal ID3 tag reader for MP3 import: ID3v2.3/2.4 text frames
/// (title, artist, album, length), unsynchronised lyrics (USLT) and
/// attached cover art (APIC), with an ID3v1 fallback.
///
/// Written for Sonara instead of depending on a native tag plugin:
/// pure Dart, unit-tested, no extra APK weight, and it only ever
/// reads the header bytes of the file.
library;

import 'dart:convert';
import 'dart:typed_data';

class Id3Tags {
  const Id3Tags({
    this.title = '',
    this.artist = '',
    this.album = '',
    this.lyrics = '',
    this.durationMs,
    this.pictureBytes,
  });

  final String title;
  final String artist;
  final String album;
  final String lyrics;
  final int? durationMs;
  final Uint8List? pictureBytes;

  bool get isEmpty =>
      title.isEmpty &&
      artist.isEmpty &&
      album.isEmpty &&
      lyrics.isEmpty &&
      pictureBytes == null;
}

/// Parses ID3 tags from the leading bytes of an MP3 file. Pass at
/// least the first 256 KB when available; a truncated final frame is
/// ignored rather than failing the whole parse.
Id3Tags parseId3(Uint8List bytes) {
  if (bytes.length >= 10 &&
      bytes[0] == 0x49 && // I
      bytes[1] == 0x44 && // D
      bytes[2] == 0x33) {
    // 3
    final tags = _parseId3v2(bytes);
    if (!tags.isEmpty) return tags;
  }
  return _parseId3v1(bytes);
}

Id3Tags _parseId3v2(Uint8List bytes) {
  final major = bytes[3];
  if (major < 2 || major > 4) return const Id3Tags();
  final flags = bytes[5];
  final tagSize = _syncSafe(bytes, 6);
  var offset = 10;

  // Extended header (v2.3/v2.4 flag 0x40): skip it.
  if (flags & 0x40 != 0 && bytes.length > offset + 4) {
    final extSize = major == 4
        ? _syncSafe(bytes, offset)
        : _uint32(bytes, offset) + 4;
    offset += extSize;
  }

  final end = (10 + tagSize).clamp(0, bytes.length);
  var title = '';
  var artist = '';
  var album = '';
  var lyrics = '';
  int? durationMs;
  Uint8List? picture;

  while (offset + 10 <= end) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    if (id.codeUnits.every((c) => c == 0)) break;
    final frameSize = major == 4
        ? _syncSafe(bytes, offset + 4)
        : _uint32(bytes, offset + 4);
    final frameStart = offset + 10;
    if (frameSize <= 0 || frameStart + frameSize > bytes.length) break;
    final frame = bytes.sublist(frameStart, frameStart + frameSize);

    switch (id) {
      case 'TIT2':
        title = _decodeText(frame);
      case 'TPE1':
        artist = _decodeText(frame);
      case 'TALB':
        album = _decodeText(frame);
      case 'TLEN':
        durationMs = int.tryParse(_decodeText(frame).trim());
      case 'USLT':
        lyrics = _decodeUslt(frame);
      case 'APIC':
        picture = _decodeApic(frame);
    }
    offset = frameStart + frameSize;
  }

  return Id3Tags(
    title: title.trim(),
    artist: artist.trim(),
    album: album.trim(),
    lyrics: lyrics.trim(),
    durationMs: durationMs,
    pictureBytes: picture,
  );
}

Id3Tags _parseId3v1(Uint8List bytes) {
  if (bytes.length < 128) return const Id3Tags();
  final start = bytes.length - 128;
  if (bytes[start] != 0x54 || bytes[start + 1] != 0x41 || bytes[start + 2] != 0x47) {
    return const Id3Tags();
  }
  String field(int from, int length) => latin1
      .decode(bytes.sublist(start + from, start + from + length))
      .replaceAll('\x00', '')
      .trim();
  return Id3Tags(
    title: field(3, 30),
    artist: field(33, 30),
    album: field(63, 30),
  );
}

int _syncSafe(Uint8List bytes, int offset) =>
    ((bytes[offset] & 0x7F) << 21) |
    ((bytes[offset + 1] & 0x7F) << 14) |
    ((bytes[offset + 2] & 0x7F) << 7) |
    (bytes[offset + 3] & 0x7F);

int _uint32(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];

/// Text frame: one encoding byte, then the string.
String _decodeText(Uint8List frame) {
  if (frame.isEmpty) return '';
  return _decodeEncoded(frame[0], frame.sublist(1));
}

/// USLT frame: encoding byte, 3 language bytes, a null-terminated
/// description, then the lyrics text.
String _decodeUslt(Uint8List frame) {
  if (frame.length < 5) return '';
  final encoding = frame[0];
  final rest = frame.sublist(4);
  final textStart = _afterTerminator(encoding, rest);
  if (textStart < 0) return '';
  return _decodeEncoded(encoding, rest.sublist(textStart));
}

/// APIC frame: encoding byte, null-terminated MIME type, one picture
/// type byte, null-terminated description, then the image bytes.
Uint8List? _decodeApic(Uint8List frame) {
  if (frame.length < 4) return null;
  final encoding = frame[0];
  var offset = 1;
  // MIME type is always latin1, single-byte terminated.
  while (offset < frame.length && frame[offset] != 0) {
    offset++;
  }
  offset++; // terminator
  offset++; // picture type
  if (offset >= frame.length) return null;
  final descriptionEnd = _afterTerminator(encoding, frame.sublist(offset));
  if (descriptionEnd < 0) return null;
  final imageStart = offset + descriptionEnd;
  if (imageStart >= frame.length) return null;
  return Uint8List.fromList(frame.sublist(imageStart));
}

/// Index just past the string terminator for [encoding], or -1.
int _afterTerminator(int encoding, Uint8List bytes) {
  if (encoding == 1 || encoding == 2) {
    // UTF-16: two-byte terminator, aligned to the string start.
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      if (bytes[i] == 0 && bytes[i + 1] == 0) return i + 2;
    }
    return -1;
  }
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] == 0) return i + 1;
  }
  return -1;
}

String _decodeEncoded(int encoding, Uint8List bytes) {
  var data = bytes;
  // Strip trailing terminators.
  while (data.isNotEmpty && data.last == 0) {
    data = data.sublist(0, data.length - 1);
  }
  switch (encoding) {
    case 0:
      return latin1.decode(data, allowInvalid: true);
    case 3:
      return utf8.decode(data, allowMalformed: true);
    case 1:
    case 2:
      return _decodeUtf16(data, bigEndian: encoding == 2);
    default:
      return utf8.decode(data, allowMalformed: true);
  }
}

String _decodeUtf16(Uint8List bytes, {required bool bigEndian}) {
  var offset = 0;
  var be = bigEndian;
  if (bytes.length >= 2) {
    if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
      be = false;
      offset = 2;
    } else if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
      be = true;
      offset = 2;
    }
  }
  final units = <int>[];
  for (var i = offset; i + 1 < bytes.length; i += 2) {
    units.add(be ? (bytes[i] << 8) | bytes[i + 1] : (bytes[i + 1] << 8) | bytes[i]);
  }
  return String.fromCharCodes(units);
}
