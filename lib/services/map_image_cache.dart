import 'dart:typed_data';

abstract interface class MapImageCache {
  Future<Uint8List?> read(String name, int limit);

  Future<void> write(String name, Uint8List bytes);

  Future<void> clear(String name);
}

class MemoryImageCache implements MapImageCache {
  final _images = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String name, int limit) async {
    final bytes = _images[name];
    if (bytes == null || bytes.isEmpty || bytes.length > limit) return null;
    return bytes;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    _images[name] = bytes;
  }

  @override
  Future<void> clear(String name) async {
    _images.remove(name);
  }
}
