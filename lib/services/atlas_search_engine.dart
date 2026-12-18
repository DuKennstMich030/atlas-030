import '../models/atlas_pin.dart';
import '../models/atlas_spoiler.dart';
import 'atlas_repository.dart';

class AtlasSearchResult {
  const AtlasSearchResult({
    required this.visiblePins,
    required this.hiddenCount,
  });

  final List<AtlasPin> visiblePins;
  final int hiddenCount;
}

class AtlasSearchEntry {
  const AtlasSearchEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.chapterMin,
    required this.searchableText,
    required this.item,
  });

  final String id;
  final String kind;
  final String title;
  final int chapterMin;
  final String searchableText;
  final Object item;
}

class AtlasSearchIndex {
  AtlasSearchIndex(Iterable<AtlasSearchEntry> entries)
      : entries = List.unmodifiable(entries);

  final List<AtlasSearchEntry> entries;
}

class AtlasCatalogSearchResult {
  AtlasCatalogSearchResult({
    required Iterable<AtlasSearchEntry> visibleEntries,
    required this.hiddenCount,
  }) : visibleEntries = List.unmodifiable(visibleEntries);

  final List<AtlasSearchEntry> visibleEntries;
  final int hiddenCount;
}

class AtlasSearchEngine {
  const AtlasSearchEngine();

  AtlasSearchIndex buildIndex(AtlasCatalog catalog) {
    final entries = <AtlasSearchEntry>[];
    for (var index = 0; index < catalog.chapters.length; index++) {
      final chapter = catalog.chapters[index];
      entries.add(
        AtlasSearchEntry(
          id: chapter.id.toString(),
          kind: 'chapter',
          title: chapter.title,
          chapterMin: index + 1,
          searchableText: _join([
            chapter.id,
            chapter.code,
            chapter.title,
            chapter.summary,
            'kapitel chapter ${index + 1}',
          ]),
          item: chapter,
        ),
      );
    }

    entries.addAll(catalog.pins.map((pin) => AtlasSearchEntry(
          id: pin.id,
          kind: 'pin',
          title: pin.publicTitle,
          chapterMin: pin.chapterMin,
          searchableText: _join([
            pin.id,
            pin.publicTitle,
            pin.district,
            pin.category,
            pin.categoryLabel,
            pin.subtype,
            ...pin.searchAliases,
            atlasMaskSecretCodes(pin.tip, safeCode: pin.safeCode),
            atlasMaskSecretCodes(pin.reward, safeCode: pin.safeCode),
            if (pin.missable) 'missable optional missbar verpassbar',
            'pin marker markierung punkt ort location',
          ]),
          item: pin,
        )));
    entries.addAll(catalog.codes.map((code) => AtlasSearchEntry(
          id: code.id,
          kind: 'code',
          title: code.title,
          chapterMin: code.chapterMin,
          searchableText: _join([
            code.id,
            code.title,
            code.district,
            code.hint,
            ...code.searchAliases,
            'code kode',
          ]),
          item: code,
        )));
    entries.addAll(catalog.vehicles.map((vehicle) => AtlasSearchEntry(
          id: vehicle.id,
          kind: 'vehicle',
          title: vehicle.name,
          chapterMin: vehicle.chapterMin,
          searchableText: _join([
            vehicle.id,
            vehicle.name,
            vehicle.category,
            '${vehicle.speed} ${vehicle.acceleration} ${vehicle.handling} '
                '${vehicle.topSpeedKmh}',
            'fahrzeug fahrzeuge vehicle auto wagen car',
          ]),
          item: vehicle,
        )));
    entries.addAll(catalog.gear.map((gear) => AtlasSearchEntry(
          id: gear.id,
          kind: 'gear',
          title: gear.name,
          chapterMin: gear.chapterMin,
          searchableText: _join([
            gear.id,
            gear.name,
            gear.category,
            gear.note,
            '${gear.power} ${gear.control} ${gear.mobility}',
            'ausruestung gear equipment',
          ]),
          item: gear,
        )));
    entries.addAll(catalog.safehouses.map((safehouse) => AtlasSearchEntry(
          id: safehouse.id,
          kind: 'safehouse',
          title: safehouse.name,
          chapterMin: safehouse.chapterMin,
          searchableText: _join([
            safehouse.id,
            safehouse.name,
            safehouse.district,
            safehouse.perk,
            'safehouse safehaus versteck unterschlupf',
          ]),
          item: safehouse,
        )));
    entries.addAll(catalog.contracts.map((contract) => AtlasSearchEntry(
          id: contract.id,
          kind: 'contract',
          title: contract.title,
          chapterMin: contract.chapterMin,
          searchableText: _join([
            contract.id,
            contract.title,
            contract.district,
            '${contract.xp}',
            'auftrag contract mission vertrag',
          ]),
          item: contract,
        )));
    entries.addAll(catalog.characters.map((character) => AtlasSearchEntry(
          id: character.id,
          kind: 'character',
          title: character.name,
          chapterMin: character.chapterMin,
          searchableText: _join([
            character.id,
            character.name,
            character.faction,
            character.district,
            character.role,
            character.bio,
          ]),
          item: character,
        )));
    entries.addAll(catalog.worldEntries.map((entry) => AtlasSearchEntry(
          id: entry.id,
          kind: entry.domain,
          title: entry.name,
          chapterMin: entry.chapterMin,
          searchableText: _join([
            entry.id,
            entry.domain,
            entry.name,
            entry.district,
            entry.category,
            entry.summary,
            entry.statA,
            entry.statB,
          ]),
          item: entry,
        )));
    entries.addAll(catalog.trophies.map((trophy) => AtlasSearchEntry(
          id: trophy.id,
          kind: 'trophy',
          title: trophy.title,
          chapterMin: trophy.chapterMin,
          searchableText: _join([
            trophy.id,
            trophy.title,
            trophy.tier,
            trophy.description,
            if (trophy.missable) 'missbar verpassbar',
          ]),
          item: trophy,
        )));
    entries.addAll(catalog.collectibleSets.map((set) => AtlasSearchEntry(
          id: set.id,
          kind: 'collectible',
          title: set.title,
          chapterMin: set.chapterMin,
          searchableText: _join([set.id, set.title, set.district, 'sammelset']),
          item: set,
        )));
    entries.addAll(catalog.wildlife.map((item) => AtlasSearchEntry(
          id: item.id,
          kind: 'wildlife',
          title: item.species,
          chapterMin: item.chapterMin,
          searchableText: _join([
            item.id,
            item.species,
            item.habitat,
            item.district,
            item.rarity,
          ]),
          item: item,
        )));
    entries.addAll(catalog.guide.secrets.map((secret) => AtlasSearchEntry(
          id: secret.id,
          kind: 'secret',
          title: secret.title,
          chapterMin: secret.chapterMin,
          searchableText: _join([
            secret.id,
            secret.title,
            secret.district,
            secret.timeWindow,
            secret.walkthrough,
            if (secret.missable) 'missbar verpassbar',
          ]),
          item: secret,
        )));
    entries.addAll(catalog.guide.districtGuides.map((guide) => AtlasSearchEntry(
          id: 'district-${guide.district}',
          kind: 'district_guide',
          title: guide.district,
          chapterMin: 1,
          searchableText: _join([
            guide.district,
            guide.tagline,
            guide.tacticalTip,
            ...guide.highlights,
          ]),
          item: guide,
        )));
    entries.addAll(catalog.guide.storyEndings.map((ending) => AtlasSearchEntry(
          id: ending.id,
          kind: 'story_ending',
          title: ending.title,
          chapterMin: ending.spoilerLevel,
          searchableText: _join([
            ending.id,
            ending.code,
            ending.title,
            ending.unlockCondition,
            ending.summary,
          ]),
          item: ending,
        )));
    return AtlasSearchIndex(entries);
  }

  /// Index only entries belonging to an installed world, not the standard
  /// world's unrelated codex and story data.
  AtlasSearchIndex buildWorldPackIndex(AtlasCatalog catalog) {
    final full = buildIndex(catalog);
    return AtlasSearchIndex(full.entries.where(
      (entry) => entry.kind == 'pin' || entry.kind == 'code',
    ));
  }

  AtlasCatalogSearchResult searchAll({
    required AtlasSearchIndex index,
    required String query,
    required int activeChapter,
  }) {
    final tokens = _tokens(query);
    final visible = <AtlasSearchEntry>[];
    var hiddenCount = 0;
    for (final entry in index.entries) {
      if (tokens.isNotEmpty && !_matchesTokens(
        '${entry.searchableText} chapter ${entry.chapterMin} '
        'kapitel ${entry.chapterMin}',
        tokens,
      )) {
        continue;
      }
      if (entry.chapterMin > activeChapter) {
        hiddenCount++;
      } else {
        visible.add(entry);
      }
    }
    return AtlasCatalogSearchResult(
      visibleEntries: visible,
      hiddenCount: hiddenCount,
    );
  }

  AtlasSearchResult search({
    required Iterable<AtlasPin> pins,
    required String query,
    required int activeChapter,
    String? category,
    String? district,
    Set<String> excludedCategories = const {},
    bool missableOnly = false,
  }) {
    final tokens = _tokens(query);
    final categoryFilter = _normalize(category ?? '');
    final excluded = excludedCategories.map(_normalize).toSet();
    final districtFilter = _normalize(district ?? '');
    final visible = <AtlasPin>[];
    var hiddenCount = 0;

    for (final pin in pins) {
      final key = _normalize(pin.taxonomyKey);
      if ((categoryFilter.isNotEmpty && key != categoryFilter) ||
          excluded.contains(key) ||
          (missableOnly && !pin.missable)) {
        continue;
      }
      if (districtFilter.isNotEmpty &&
          _normalize(pin.district) != districtFilter) {
        continue;
      }
      if (tokens.isNotEmpty && !_matchesTokens(_join([
        pin.id,
        pin.publicTitle,
        pin.district,
        pin.category,
        pin.categoryLabel,
        pin.subtype,
        ...pin.searchAliases,
        atlasMaskSecretCodes(pin.tip, safeCode: pin.safeCode),
        atlasMaskSecretCodes(pin.reward, safeCode: pin.safeCode),
        if (pin.missable) 'missable optional missbar verpassbar',
        'pin marker markierung punkt ort location',
        'chapter ${pin.chapterMin} kapitel ${pin.chapterMin}',
      ]), tokens)) {
        continue;
      }

      if (pin.chapterMin > activeChapter) {
        hiddenCount++;
      } else {
        visible.add(pin);
      }
    }

    return AtlasSearchResult(
      visiblePins: List.unmodifiable(visible),
      hiddenCount: hiddenCount,
    );
  }

  Iterable<String> _tokens(String query) =>
      _normalize(query).split(' ').where((token) => token.isNotEmpty);

  String _join(Iterable<Object?> fields) => fields.join(' ');

  bool _matchesTokens(String searchableText, Iterable<String> tokens) {
    final searchable = _normalize(searchableText);
    final words = searchable.split(' ').toSet();

    for (final token in tokens) {
      final alternatives = _synonyms[token] ?? {token};
      if (!alternatives.any((term) {
        final normalized = _normalize(term);
        return normalized.split(' ').every(
              (word) => words.any(
                (candidate) =>
                    candidate == word ||
                    candidate.contains(word),
              ),
            );
      })) {
        return false;
      }
    }
    return true;
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static const Map<String, Set<String>> _synonyms = {
    'waffen': {'waffe', 'weapon'},
    'waffe': {'waffe', 'weapon'},
    'figuren': {'charakter', 'character'},
    'charaktere': {'charakter', 'character'},
    'person': {'charakter', 'character'},
    'tiere': {'tierwelt', 'wildlife'},
    'tresore': {'tresor', 'safe'},
    'auftrag': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'auftraege': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'contract': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'mission': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'vertrag': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'vertraege': {'auftrag', 'contract', 'mission', 'job', 'vertrag'},
    'safehouse': {
      'safehouse',
      'safe house',
      'safehaus',
      'versteck',
      'unterschlupf',
      'haus',
    },
    'safehaus': {
      'safehouse',
      'safe house',
      'safehaus',
      'versteck',
      'unterschlupf',
      'haus',
    },
    'versteck': {
      'safehouse',
      'safe house',
      'safehaus',
      'versteck',
      'unterschlupf',
      'haus',
    },
    'unterschlupf': {
      'safehouse',
      'safe house',
      'safehaus',
      'versteck',
      'unterschlupf',
      'haus',
    },
    'safehaeuser': {
      'safehouse',
      'safe house',
      'safehaus',
      'versteck',
      'unterschlupf',
      'haus',
    },
    'fahrzeug': {'fahrzeug', 'vehicle', 'auto', 'wagen', 'car'},
    'fahrzeuge': {'fahrzeug', 'vehicle', 'auto', 'wagen', 'car'},
    'vehicle': {'fahrzeug', 'vehicle', 'auto', 'wagen', 'car'},
    'auto': {'fahrzeug', 'vehicle', 'auto', 'wagen', 'car'},
    'wagen': {'fahrzeug', 'vehicle', 'auto', 'wagen', 'car'},
    'ausruestung': {'ausruestung', 'gear', 'equipment', 'ausstattung'},
    'gear': {'ausruestung', 'gear', 'equipment', 'ausstattung'},
    'equipment': {'ausruestung', 'gear', 'equipment', 'ausstattung'},
    'ausstattungen': {'ausruestung', 'gear', 'equipment', 'ausstattung'},
    'kapitel': {'kapitel', 'chapter', 'abschnitt'},
    'chapter': {'kapitel', 'chapter', 'abschnitt'},
    'bezirk': {'bezirk', 'district', 'gebiet', 'viertel'},
    'district': {'bezirk', 'district', 'gebiet', 'viertel'},
    'landmark': {
      'landmark',
      'sehenswuerdigkeit',
      'wahrzeichen',
      'aussichtspunkt',
    },
    'sehenswuerdigkeit': {
      'landmark',
      'sehenswuerdigkeit',
      'wahrzeichen',
      'aussichtspunkt',
    },
    'vendor': {'vendor', 'haendler', 'laden', 'geschaeft', 'shop'},
    'haendler': {'vendor', 'haendler', 'laden', 'geschaeft', 'shop'},
    'cache': {'cache', 'fund', 'fundort', 'versteck', 'sammelobjekt'},
    'fund': {'cache', 'fund', 'fundort', 'versteck', 'sammelobjekt'},
    'signal': {'signal', 'hinweis', 'zeichen', 'beacon'},
    'hinweis': {'signal', 'hinweis', 'zeichen', 'beacon'},
    'route': {'route', 'weg', 'pfad', 'strecke'},
    'weg': {'route', 'weg', 'pfad', 'strecke'},
    'innenraum': {'interior', 'innenraum', 'innenbereich', 'gebaeude'},
    'interior': {'interior', 'innenraum', 'innenbereich', 'gebaeude'},
    'sued': {'sued', 'south'},
    'south': {'sued', 'south'},
    'nord': {'nord', 'north'},
    'north': {'nord', 'north'},
    'ost': {'ost', 'east'},
    'east': {'ost', 'east'},
    'west': {'west'},
    'code': {'code', 'cheat', 'kode', 'cheatcode'},
    'cheat': {'code', 'cheat', 'kode', 'cheatcode'},
    'pin': {'pin', 'marker', 'markierung', 'punkt', 'ort', 'location'},
    'marker': {'pin', 'marker', 'markierung', 'punkt', 'ort', 'location'},
    'sammler': {'sammler', 'collectible', 'sammelobjekt', 'fundstueck'},
    'sammelobjekt': {'sammler', 'collectible', 'sammelobjekt', 'fundstueck'},
  };
}
