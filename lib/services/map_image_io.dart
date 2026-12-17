import 'dart:io' show Directory, File, FileSystemException, Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'map_image_memory.dart' show MemoryImageCache;

export 'map_image_memory.dart' show MemoryImageCache;

MemoryImageCache createImageCache() => _FileImageCache();

class _FileImageCache implements MemoryImageCache {
  File _file(String name) {
    // Mobile runners provide an app-private temporary directory.
    final home = Platform.environment['HOME'] ??
        Platform.environment['LOCALAPPDATA'];
    final path = Platform.isAndroid || Platform.isIOS || home == null
        ? Directory.systemTemp.path
        : '$home/.cache/atlas030';
    return File('$path/$name');
  }

  @override
  Future<Uint8List?> read(String name, int limit) async {
    try {
      final file = _file(name);
      if (!file.existsSync()) return null;
      final length = await file.length();
      if (length == 0 || length > limit) return null;
      return await file.readAsBytes();
    } on FileSystemException catch (error) {
      debugPrint('ATLAS 030 map cache read failed: ${error.osError?.errorCode}');
      return null;
    }
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    try {
      final file = _file(name);
      await file.parent.create(recursive: true);
      final temporary = await File('${file.path}.tmp').writeAsBytes(bytes);
      await temporary.rename(file.path);
    } on FileSystemException {
      throw const FormatException('Das Kartenbild konnte nicht gespeichert werden.');
    }
  }

  @override
  Future<void> clear(String name) async {
    try {
      final file = _file(name);
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      throw const FormatException('Das Kartenbild konnte nicht gelöscht werden.');
    }
  }
}
