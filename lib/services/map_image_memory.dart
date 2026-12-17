import 'dart:typed_data';

MemoryImageCache createImageCache() => MemoryImageCache();

class MemoryImageCache {
  final _images = <String, Uint8List>{};

  Future<Uint8List?> read(String name, int limit) async => _images[name];

  Future<void> write(String name, Uint8List bytes) async {
    _images[name] = bytes;
  }

  Future<void> clear(String name) async {
    _images.remove(name);
  }
}
