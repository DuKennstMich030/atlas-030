import 'dart:typed_data';

import '../core/companion/companion_data.dart';
import 'map_image_cache.dart';
import 'map_image_memory.dart' if (dart.library.io) 'map_image_io.dart';

class MapImageStore {
  MapImageStore() : _cache = createImageCache();
  MapImageStore.memory() : _cache = MemoryImageCache();

  static const maxBytes = 3 * 1024 * 1024;
  final MapImageCache _cache;

  String _name(String packId) {
    if (!isPackId(packId)) {
      throw const FormatException('Ungültige Paket-ID.');
    }
    return 'atlas030_map_$packId.img';
  }

  Future<Uint8List?> read(String packId) => _cache.read(_name(packId), maxBytes);

  Future<void> write(String packId, Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException(
        'Das Kartenbild darf nicht leer und höchstens 3 MiB groß sein.',
      );
    }
    await _cache.write(_name(packId), bytes);
  }

  Future<void> clear(String packId) => _cache.clear(_name(packId));
}
