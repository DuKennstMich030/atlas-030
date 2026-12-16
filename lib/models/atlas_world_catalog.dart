class AtlasCharacter {
  const AtlasCharacter({
    required this.id,
    required this.name,
    required this.faction,
    required this.district,
    required this.role,
    required this.bio,
    required this.accentHex,
    required this.paletteIndex,
    required this.chapterMin,
    required this.linkedPinId,
  });

  final String id;
  final String name;
  final String faction;
  final String district;
  final String role;
  final String bio;
  final String accentHex;
  final int paletteIndex;
  final int chapterMin;
  final String linkedPinId;

  factory AtlasCharacter.fromJson(Map<String, Object?> json) => AtlasCharacter(
        id: _text(json, 'id'),
        name: _text(json, 'name'),
        faction: _text(json, 'faction'),
        district: _text(json, 'district'),
        role: _text(json, 'role'),
        bio: _text(json, 'bio'),
        accentHex: _text(json, 'accentHex'),
        paletteIndex: _integer(json, 'paletteIndex'),
        chapterMin: _chapter(json, 'chapterMin'),
        linkedPinId: _text(json, 'linkedPinId'),
      );
}

class AtlasWorldEntry {
  const AtlasWorldEntry({
    required this.id,
    required this.domain,
    required this.name,
    required this.district,
    required this.category,
    required this.summary,
    required this.statA,
    required this.statB,
    required this.chapterMin,
    required this.linkedPinId,
  });

  final String id;
  final String domain;
  final String name;
  final String district;
  final String category;
  final String summary;
  final String statA;
  final String statB;
  final int chapterMin;
  final String linkedPinId;

  factory AtlasWorldEntry.fromJson(Map<String, Object?> json) =>
      AtlasWorldEntry(
        id: _text(json, 'id'),
        domain: _text(json, 'domain'),
        name: _text(json, 'name'),
        district: _text(json, 'district'),
        category: _text(json, 'category'),
        summary: _text(json, 'summary'),
        statA: _text(json, 'statA'),
        statB: _text(json, 'statB'),
        chapterMin: _chapter(json, 'chapterMin'),
        linkedPinId: _text(json, 'linkedPinId'),
      );
}

class AtlasTrophy {
  const AtlasTrophy({
    required this.id,
    required this.tier,
    required this.title,
    required this.description,
    required this.weight,
    required this.chapterMin,
    required this.missable,
  });

  final String id;
  final String tier;
  final String title;
  final String description;
  final int weight;
  final int chapterMin;
  final bool missable;

  factory AtlasTrophy.fromJson(Map<String, Object?> json) => AtlasTrophy(
        id: _text(json, 'id'),
        tier: _text(json, 'tier'),
        title: _text(json, 'title'),
        description: _text(json, 'description'),
        weight: _integer(json, 'weight'),
        chapterMin: _chapter(json, 'chapterMin'),
        missable: _boolean(json, 'missable'),
      );
}

class AtlasCollectibleSet {
  const AtlasCollectibleSet({
    required this.id,
    required this.title,
    required this.district,
    required this.targetCount,
    required this.chapterMin,
    required this.linkedPinId,
  });

  final String id;
  final String title;
  final String district;
  final int targetCount;
  final int chapterMin;
  final String linkedPinId;

  factory AtlasCollectibleSet.fromJson(Map<String, Object?> json) =>
      AtlasCollectibleSet(
        id: _text(json, 'id'),
        title: _text(json, 'title'),
        district: _text(json, 'district'),
        targetCount: _integer(json, 'targetCount'),
        chapterMin: _chapter(json, 'chapterMin'),
        linkedPinId: _text(json, 'linkedPinId'),
      );
}

class AtlasWildlife {
  const AtlasWildlife({
    required this.id,
    required this.species,
    required this.habitat,
    required this.district,
    required this.rarity,
    required this.chapterMin,
  });

  final String id;
  final String species;
  final String habitat;
  final String district;
  final String rarity;
  final int chapterMin;

  factory AtlasWildlife.fromJson(Map<String, Object?> json) => AtlasWildlife(
        id: _text(json, 'id'),
        species: _text(json, 'species'),
        habitat: _text(json, 'habitat'),
        district: _text(json, 'district'),
        rarity: _text(json, 'rarity'),
        chapterMin: _chapter(json, 'chapterMin'),
      );
}

class AtlasGuideSecret {
  const AtlasGuideSecret({
    required this.id,
    required this.title,
    required this.district,
    required this.timeWindow,
    required this.walkthrough,
    required this.chapterMin,
    required this.missable,
    required this.linkedPinId,
  });

  final String id;
  final String title;
  final String district;
  final String timeWindow;
  final String walkthrough;
  final int chapterMin;
  final bool missable;
  final String linkedPinId;

  factory AtlasGuideSecret.fromJson(Map<String, Object?> json) =>
      AtlasGuideSecret(
        id: _text(json, 'id'),
        title: _text(json, 'title'),
        district: _text(json, 'district'),
        timeWindow: _text(json, 'timeWindow'),
        walkthrough: _text(json, 'walkthrough'),
        chapterMin: _chapter(json, 'chapterMin'),
        missable: _boolean(json, 'missable'),
        linkedPinId: _text(json, 'linkedPinId'),
      );
}

class AtlasDistrictGuide {
  const AtlasDistrictGuide({
    required this.district,
    required this.tagline,
    required this.highlights,
    required this.tacticalTip,
    required this.linkedPinId,
  });

  final String district;
  final String tagline;
  final List<String> highlights;
  final String tacticalTip;
  final String linkedPinId;

  factory AtlasDistrictGuide.fromJson(Map<String, Object?> json) {
    final highlights = json['highlights'];
    if (highlights is! List || highlights.any((value) => value is! String)) {
      throw const FormatException('Guide highlights must be a string list.');
    }
    return AtlasDistrictGuide(
      district: _text(json, 'district'),
      tagline: _text(json, 'tagline'),
      highlights: List.unmodifiable(List<String>.from(highlights)),
      tacticalTip: _text(json, 'tacticalTip'),
      linkedPinId: _text(json, 'linkedPinId'),
    );
  }
}

class AtlasStoryEnding {
  const AtlasStoryEnding({
    required this.id,
    required this.code,
    required this.title,
    required this.unlockCondition,
    required this.summary,
    required this.spoilerLevel,
  });

  final String id;
  final String code;
  final String title;
  final String unlockCondition;
  final String summary;
  final int spoilerLevel;

  factory AtlasStoryEnding.fromJson(Map<String, Object?> json) =>
      AtlasStoryEnding(
        id: _text(json, 'id'),
        code: _text(json, 'code'),
        title: _text(json, 'title'),
        unlockCondition: _text(json, 'unlockCondition'),
        summary: _text(json, 'summary'),
        spoilerLevel: _integer(json, 'spoilerLevel'),
      );
}

class AtlasGuideCatalog {
  AtlasGuideCatalog({
    required List<AtlasGuideSecret> secrets,
    required List<AtlasDistrictGuide> districtGuides,
    required List<AtlasStoryEnding> storyEndings,
  })  : secrets = List.unmodifiable(secrets),
        districtGuides = List.unmodifiable(districtGuides),
        storyEndings = List.unmodifiable(storyEndings);

  final List<AtlasGuideSecret> secrets;
  final List<AtlasDistrictGuide> districtGuides;
  final List<AtlasStoryEnding> storyEndings;
}

String _text(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Catalog field "$key" must be a non-empty string.');
  }
  return value;
}

int _integer(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) {
    throw FormatException('Catalog field "$key" must be a non-negative integer.');
  }
  return value;
}

int _chapter(Map<String, Object?> json, String key) {
  final value = _integer(json, key);
  if (value < 1 || value > 5) {
    throw FormatException('Catalog field "$key" must be from 1 to 5.');
  }
  return value;
}

bool _boolean(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw FormatException('Catalog field "$key" must be a boolean.');
  }
  return value;
}
