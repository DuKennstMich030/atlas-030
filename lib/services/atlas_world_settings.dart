const atlasWorldThemes = <String>[
  'Küsten-Sonnenuntergang',
  'Neon-Hafen bei Nacht',
  'Korallenbucht-Lagune',
  'Südkap-Sturm',
];

const atlasWeatherEffects = <String>[
  'Keine',
  'Glühwürmchen',
  'Regen',
  'Neon-Staub',
];

const atlasAvatarEmblems = <String>[
  'Kompass',
  'Leuchtfeuer',
  'Welle',
  'Sternkarte',
];

int atlasSessionRemainingSeconds({
  required int endEpochMs,
  required int nowEpochMs,
}) =>
    ((endEpochMs - nowEpochMs) / 1000)
        .ceil()
        .clamp(0, 1000000000)
        .toInt();
