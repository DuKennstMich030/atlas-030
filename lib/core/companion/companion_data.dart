import 'dart:convert';

int fnv1a32(String text) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(text)) {
    hash ^= byte;
    // Split the prime so the product stays exact on the web as well.
    hash = ((hash << 24) + hash * 0x193) & 0xffffffff;
  }
  return hash;
}

int? validEpochMs(Object? value) =>
    value is int && value >= 0 && value <= 253402300799999 ? value : null;

final _packIdPattern = RegExp(r'^[a-z0-9_-]{3,48}$');

bool isPackId(Object? value) => value is String && _packIdPattern.hasMatch(value);
