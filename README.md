# ATLAS 030

Ein offline nutzbarer taktischer Open-World-Begleiter von DuKennstMich030.
Die Anwendung ist ein inoffizieller Community-Companion und steht nicht in
Verbindung mit Spieleherstellern oder Markeninhabern.

## Entwicklung

Vorausgesetzt wird Flutter 3.50 oder neuer. Plattformverzeichnisse werden bei
Bedarf lokal erzeugt und nicht versioniert:

```sh
flutter create --org com.dukennstmich030 --project-name atlas_030 --platforms=android,web .
rm -f test/widget_test.dart
python3 tool/apply_platform_bridge.py android
flutter pub get
flutter analyze
flutter test
```

**ATLAS**, **CODEX**, **CHECKLISTE** und **STUDIO** teilen einen `AtlasState`.
Die einzige mitgelieferte Welt ist `assets/data/leonida_pack.json`. Fortschritt und Auswahl
werden lokal gespeichert; Sicherungen können über die Zwischenablage
exportiert und importiert werden. Die Anwendung benötigt keinen Server.

Die Kernmodule unter `lib/core/companion/` sind unabhängig von der Oberfläche.
Beim Laden übernimmt Schema 9 den bisherigen Ortsfortschritt einmalig in
`builtin_atlas_030`. Eigene Weltpakete verwenden `world_pack_v1` mit den
Feldern `packId`, `title`, `author`, `version`, `attribution`, `themeAccentHex`,
`districts` (Bezirksnamen), `pins` und `safeCodes`. Die letzten beiden Listen
folgen dem Beispiel im mitgelieferten Paket. Der Import ist auf 5 MiB begrenzt. Die
Prüfsumme ist FNV-1a-32 über das normalisierte, kompakte UTF-8-JSON ohne
`checksum`; sie ist keine Signatur.

Die Auswahl **Unterschlupf** folgt einer strikten Positivliste
(`atlasIsSafehousePin`): Ein Ort zählt nur mit `"isSafehouse": true` oder mit
der Kategorie `safehouse` bzw. `Unterschlupf`/`Unterschlüpfe`. Die breitere
Kategorie `stash`/`Versteck` braucht immer das explizite Flag;
Unterwasser-Stationen, Schiffswracks und Yachten zählen nie als Unterschlupf.
Die Fahrzeugauswahl nutzt Pins, deren `reward` mit `Fahrzeug` beginnt. Das aktuelle Paketformat enthält keine Fahrzeuggeschwindigkeiten;
für diese Fahrzeuge bleibt die Fahrzeit daher unbekannt.

**Weltpakete** findest du im **Studio**.
Füge JSON direkt oder aus der Zwischenablage ein. Auf Android und iOS kannst
du auch eine JSON-Datei oder ein eigenes Kartenbild (bis 3 MiB) wählen.
Das Bild liegt nur im App-Cache, im Web nur im Arbeitsspeicher. Es ist nicht
Teil des JSON-Exports. Jedes Paket hat eigene Notizen, Funde,
eine eigene Route und eine eigene Tagesjagd. Ein erneuter Import derselben
ID aktualisiert das Paket. Im Streamer-Modus sind Paketnamen, Urheber,
Versionen sowie Import, Export und Löschen eigener Pakete ausgeblendet.

**Standardwelt:** `assets/data/leonida_pack.json` (`leonida_vice_city_v1`)
ist als schreibgeschütztes Weltpaket gebündelt und wird bei neuen
Installationen automatisch aktiviert. Gebündelte Pakete unter
`AppConfig.bundledWorldPackAssets` gelten als vertrauenswürdig; ihre Prüfsumme
wird neu berechnet statt verglichen. Importierte JSON-Pakete werden weiterhin
vollständig geprüft. Ein Import mit derselben ID überlagert das gebündelte
Paket; Löschen stellt das Original wieder her. Beim Start bereinigt der
`DataSanitizer` alte Einträge in `SharedPreferences`: ungültige oder doppelte
Pakete, Fortschritt, Routen und Tagesjagden unbekannter Pakete sowie
veraltete Weltthemen. Gespeicherte Orte werden strikt über `packId:itemId`
dedupliziert.

Die Karte belegt den Großteil des Bildschirms. Oben links zeigt die Pille
`X / Y ENTDECKT` denselben Stand wie die **Checkliste**; oben rechts öffnet
`🛡 Kap. X` die Story-Shield-Kapitelwahl. Das **Radar** unten ist zunächst
eine Zeile mit dem nächsten Ziel und seiner Entfernung; **Route & Filter**
klappt Unterschlupf, Fahrzeug, Route und Kartenfilter aus (180 ms). Das
Augensymbol in der Kartenleiste blendet erledigte Orte aus. **Entdeckt**
markiert lautlos mit einem kurzen Haptik-Klick, ohne Hinweisleiste.
`VERPASSBAR`-Orte tragen eine karmin-bernsteinfarbene Raute, der gewählte
Such-Kreis pulsiert golden.

Die untere Navigation (`ATLAS | CODEX | CHECKLISTE | STUDIO`) ist eine
undurchsichtige Leiste in `#070609` mit 1 px Oberkante `#2A2218`. Listen
halten unten `MediaQuery.paddingOf(context).bottom + 84` frei
(`atlasNavScrollPadding`).

Orte können optional `spoilerHint` und `safeCode` enthalten. Das
**Spoiler-Schild** unten rechts auf der Karte wechselt zwischen
**Such-Kreis** (nur ein Suchbereich, kein Hinweis), **Hinweis** (exakter Pin,
Codes im Tipp maskiert) und **Exakt** (Pin, Tipp und Safe-Code). Die
Filter-Schublade blendet Kategorien einzeln aus; **Nur** zeigt mit einem Tipp
ausschließlich eine Kategorie. **Nur VERPASSBAR** zeigt verpassbare Orte, die
im Detailblatt das Abzeichen `VERPASSBAR · Kap. X` tragen.

Der einmalige Willkommensbildschirm (`atlas_onboarding_completed`) lässt
sich über **Studio → Willkommen & Hinweise** erneut öffnen.

Die Tagesjagd wechselt um Mitternacht UTC. `DailyHuntEngine.restore` lädt
Aufgaben je Paket, `save` sichert sie zusammen mit dem gemeinsamen Zeitstand.
Ein früherer Kalendertag oder ein Rücksprung um mehr als fünf Minuten hält
die Wertung an. Die Trophäenwarteschlange zeigt erst nach `completeCurrent()`
das nächste Ereignis an.

Die **Checkliste** zeigt die drei Tagesaufgaben, die Jagd-Serie und den Entdeckerrang (Rang 1
bis 50, 500 XP je Rang). Ein Tipp auf eine Aufgabe öffnet die Karte mit dem
passenden Bezirks- oder Kategoriefilter. Freigeschaltete Trophäen erscheinen
nacheinander als Banner am oberen Rand; Tippen oder Wischen nach oben blendet
das aktuelle Banner sofort aus.

Die Karte ist allein `assets/images/world_map_hd.jpg` (2048 × 2048 px) und
wird 1:1 als quadratische Basiskarte gezeichnet. Darüber liegen nur invers
skalierte Kategorie-Symbole. Ein Ortsname erscheint nur für den Ort unter dem
Fadenkreuz oder den zuletzt angetippten Ort. Beim Verschieben übernimmt wieder
das Fadenkreuz. Bis zum Zoom 1,6× zeigt die Karte die Regionen VICE CITY,
LEONIDA KEYS, GRASSRIVERS, PORT GELLHORN, AMBROSIA und MOUNT KALAGA; bis 2,0×
werden sie ausgeblendet. Überlappende Namen fallen über ein 2D-Kollisionsraster
weg.

Codex-Kopf, Willkommensbildschirm und 9:16-Share-Card zeigen
`assets/images/home_bg_2027_v2.jpg` unter dunklen Verläufen; fehlt die Datei,
folgen `assets/images/heroes/home_bg_2027.jpg` und ein Verlauf. Die
Creator-Karte im Studio zeigt `assets/images/creator_m_2027.png` und sonst
das ATLAS-Emblem. Das Launcher-Icon stammt aus
`assets/images/app_icon_2027.png` (Android-`mipmap-*`, adaptiver Vordergrund
`assets/images/icon/app_icon_2027_foreground.png` auf `#070609`, iOS sowie
`web/icons/` und `favicon.png`). Vor `dart run flutter_launcher_icons` prüft
`python3 tool/check_brand_assets.py` Existenz und PNG-/JPEG-Kopfbytes und
bricht bei fehlenden Dateien oder `.png.jpg`-Duplikaten ab. Bezirksvorschauen zeigen Ausschnitte der aktiven Karte.
Der **Story-Shield** im Codex begrenzt die Anzeige auf Kapitel 1–5.
**Auf Karte zeigen** setzt Kartenfilter zurück und öffnet den Ort.
Bei festen Codes oder Code-Pools prüft **Tresor knacken** die Eingabe lokal.
Bei variablen Kombinationen markierst du den Fund im Detailblatt über
**Entdeckt**. Erneutes Tippen hebt die Markierung auf.

## Creator-Werkzeuge

Der **Streamer-Clean-HUD** wird mit dem Kamerasymbol auf der Karte oder im
Studio umgeschaltet. Er zeigt
`ATLAS AGENT` statt des Spielernamens und blendet die JSON-Datensicherung,
Versionsangaben, Notizen, Codes und Kontakt im Impressum aus. Die Karte
blendet die Bedienelemente bis auf den Kameraschalter aus.
Der Schalter **9:16-Hilfslinien** zeichnet zusätzlich Eckmarken für
Hochformat-Aufnahmen, die keine Eingaben abfangen. Beide Einstellungen werden
lokal gespeichert (`atlas_streamer_hud_enabled`, `atlas_streamer_crop_guides`).

Die **9:16 Share-Card** lässt sich in der **Checkliste**, bei gefundenen
Orten auf der Karte und bei aufgedeckten Tresor-Codes öffnen. Sie
zeigt entweder den Gesamtfortschritt mit Entdeckerrang, Lieblingsbezirk (der
Bezirk mit den meisten Funden) und Jagd-Serie oder einen einzelnen Fundort.
Die Karte ist 360 × 640 dp groß und wird mit dreifacher Pixeldichte als PNG
mit 1080 × 1920 px exportiert. Die Bereiche 0–222 px oben und 1560–1920 px
unten bleiben für die Bedienelemente der Videoplattformen frei. Die Vorschau
kann diese Safe-Zones einblenden; im Export erscheinen sie nicht.

Geteilt wird ohne zusätzliche Pakete über den Kanal
`com.dukennstmich030.atlas030/platform_bridge`. Android öffnet
`Intent.ACTION_SEND` mit einem `FileProvider`, iOS einen
`UIActivityViewController`. Ohne nativen Handler, etwa im Web oder in Tests,
landet eine Textzusammenfassung in der Zwischenablage. Die nativen Teile
liegen unter `native/` und werden nach `flutter create` eingespielt:

```sh
python3 tool/apply_platform_bridge.py android
python3 tool/apply_platform_bridge.py ios  # nach flutter create --platforms=ios
```

## Workflows

Die Workflows erstellen die Plattformverzeichnisse selbst und spielen die
Share-Brücke ein. Für ein dauerhaft signiertes Android-Release können die
entsprechenden Repository-Secrets für den Keystore eingerichtet werden.

Die Web-Version wird über GitHub Pages veröffentlicht (`contents: read`,
`pages: write`, `id-token: write`). Dazu muss unter *Settings → Pages* die
Quelle **GitHub Actions** gewählt sein. Solange Pages nicht eingerichtet ist,
lädt der Workflow den Web-Build als Artefakt `atlas-030-web` hoch, statt
fehlzuschlagen.
