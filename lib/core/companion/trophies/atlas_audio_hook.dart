import 'trophy_models.dart';

/// Optional sound bridge for trophy presentations. ATLAS 030 ships without
/// audio packages; platforms or tests may plug in their own cue player.
abstract interface class AtlasAudioHook {
  void onTrophyPresented(TrophyUnlockEvent event);
}

/// Forwards cues to a plain callback.
class CallbackAtlasAudioHook implements AtlasAudioHook {
  const CallbackAtlasAudioHook(this.onPresented);

  final void Function(TrophyUnlockEvent event) onPresented;

  @override
  void onTrophyPresented(TrophyUnlockEvent event) => onPresented(event);
}
