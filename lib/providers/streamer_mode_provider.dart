import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../theme/atlas_theme.dart';
import '../services/schema_migration_service.dart';

/// Streamer-Clean-HUD: masks private player details and boosts HUD contrast
/// for 9:16 screen recordings. Both switches are stored locally.
class StreamerModeProvider extends ChangeNotifier {
  StreamerModeProvider({Future<SharedPreferences> Function()? preferencesLoader})
      : _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const maskedPlayerName = 'ATLAS AGENT';
  static const fallbackPlayerName = 'Scout';
  static const hiddenNoticeDe = 'Durch Streamer-Modus ausgeblendet';
  static const toggleTooltipDe = 'Streamer-Clean-HUD';

  /// Near-opaque HUD fill that survives compressed 1080p streams.
  static const hudPanelFill = AtlasColors.panel;

  /// Coordinate and distance readouts grow by this factor while streaming.
  static const readoutScale = 1.15;

  final Future<SharedPreferences> Function() _preferencesLoader;
  bool _isStreamerMode = false;
  bool _showNineSixteenGuides = false;
  int _revision = 0;
  bool _isDisposed = false;
  Future<void> _saveQueue = Future<void>.value();

  bool get isStreamerMode => _isStreamerMode;
  bool get showNineSixteenGuides => _showNineSixteenGuides;

  /// The 9:16 corner guides only frame recordings while the clean HUD is on.
  bool get showsCropGuides => _isStreamerMode && _showNineSixteenGuides;

  /// The ambient provider, or `null` for screens used without it; the clean
  /// HUD then behaves as switched off.
  static StreamerModeProvider? maybeOf(
    BuildContext context, {
    bool listen = true,
  }) =>
      Provider.of<StreamerModeProvider?>(context, listen: listen);

  /// Trimmed player name, `Scout` when empty, or `ATLAS AGENT` when
  /// [masked].
  static String resolvePlayerName(String rawName, {bool masked = false}) {
    if (masked) return maskedPlayerName;
    final trimmed = rawName.trim();
    return trimmed.isEmpty ? fallbackPlayerName : trimmed;
  }

  String effectivePlayerName(String rawName) =>
      resolvePlayerName(rawName, masked: _isStreamerMode);

  Color hudPanelColor(Color regular) =>
      _isStreamerMode ? hudPanelFill : regular;

  double readoutFontSize(double base) =>
      _isStreamerMode ? base * readoutScale : base;

  Future<void> load() async {
    final revision = _revision;
    try {
      final storage = SchemaMigrationService(await _preferencesLoader());
      // A toggle during loading wins over the stored value.
      if (_isDisposed || revision != _revision) return;
      final streamer =
          storage.read<bool>(AppConfig.streamerHudPreferenceKey) ?? false;
      final guides =
          storage.read<bool>(AppConfig.streamerCropGuidesPreferenceKey) ??
              false;
      if (streamer == _isStreamerMode && guides == _showNineSixteenGuides) {
        return;
      }
      _isStreamerMode = streamer;
      _showNineSixteenGuides = guides;
      notifyListeners();
    } catch (error) {
      debugPrint('ATLAS 030 streamer settings load failed: ${error.runtimeType}');
    }
  }

  Future<void> toggleStreamerMode() => _update(streamer: !_isStreamerMode);

  Future<void> toggleNineSixteenGuides() =>
      _update(guides: !_showNineSixteenGuides);

  Future<void> flushPendingSaves() => _saveQueue;

  Future<void> _update({bool? streamer, bool? guides}) {
    if (_isDisposed) return _saveQueue;
    if (!kIsWeb) unawaited(HapticFeedback.selectionClick());
    _revision++;
    _isStreamerMode = streamer ?? _isStreamerMode;
    _showNineSixteenGuides = guides ?? _showNineSixteenGuides;
    notifyListeners();
    final streamerValue = _isStreamerMode;
    final guidesValue = _showNineSixteenGuides;
    _saveQueue = _saveQueue.then((_) async {
      final preferences = await _preferencesLoader();
      // Saves from a newer app version stay read-only.
      if (!SchemaMigrationService(preferences).canWrite) return;
      await preferences.setBool(
        AppConfig.streamerHudPreferenceKey,
        streamerValue,
      );
      await preferences.setBool(
        AppConfig.streamerCropGuidesPreferenceKey,
        guidesValue,
      );
    }).catchError((Object error) {
      debugPrint('ATLAS 030 streamer settings save failed: ${error.runtimeType}');
    });
    return _saveQueue;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
