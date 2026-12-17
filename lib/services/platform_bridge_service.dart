import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Outcome of handing a share card to the platform.
enum ShareDispatchResult {
  /// The native share sheet opened.
  shared,

  /// No share sheet is available; the text summary was copied instead.
  clipboardFallback,

  /// Neither the share sheet nor the clipboard was available.
  failed,
}

/// Plugin-free bridge to native platform features.
///
/// Android answers with an `Intent.ACTION_SEND` chooser backed by a
/// `FileProvider`, iOS with a `UIActivityViewController`. Web, desktop and
/// widget tests have no handler, so the summary goes to the clipboard.
class PlatformBridgeService {
  const PlatformBridgeService({this.channel = defaultChannel});

  static const channelName = 'com.dukennstmich030.atlas030/platform_bridge';
  static const defaultChannel = MethodChannel(channelName);

  final MethodChannel channel;

  Future<String?> pickJsonFileText() => _pick<String>('pickJsonFileText');

  Future<Uint8List?> pickMapImageBytes() => _pick<Uint8List>('pickMapImageBytes');

  Future<T?> _pick<T>(String method) async {
    try {
      return await channel.invokeMethod<T>(method);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('ATLAS 030 $method failed: ${error.code}');
      return null;
    }
  }

  Future<ShareDispatchResult> sharePngBytes({
    required Uint8List pngBytes,
    required String fileName,
    required String shareText,
    required String fallbackSummary,
  }) async {
    try {
      final opened = await channel.invokeMethod<bool>(
        'sharePngBytes',
        <String, Object>{
          'bytes': pngBytes,
          'fileName': fileName,
          'text': shareText,
        },
      );
      if (opened ?? false) return ShareDispatchResult.shared;
    } on MissingPluginException {
      // No native handler on this platform; fall back to the clipboard.
    } on PlatformException catch (error) {
      debugPrint('ATLAS 030 share sheet unavailable: ${error.code}');
    }
    try {
      await Clipboard.setData(ClipboardData(text: fallbackSummary));
      return ShareDispatchResult.clipboardFallback;
    } on PlatformException {
      return ShareDispatchResult.failed;
    } on MissingPluginException {
      return ShareDispatchResult.failed;
    }
  }
}
