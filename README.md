# ATLAS 030

Ein offline nutzbarer taktischer Open-World-Begleiter von DuKennstMich030.
Die Anwendung ist ein inoffizieller Community-Companion und steht nicht in
Verbindung mit Spieleherstellern oder Markeninhabern.

## Entwicklung

Vorausgesetzt wird Flutter 3.27 oder neuer. Plattformverzeichnisse werden bei
Bedarf lokal erzeugt und nicht versioniert:

```sh
flutter create --org com.dukennstmich030 --project-name atlas_030 --platforms=android,web .
rm -f test/widget_test.dart
python3 tool/apply_platform_bridge.py android
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

Die Kataloge liegen gebündelt unter `assets/data/`. Fortschritt und Auswahl
werden lokal gespeichert; Sicherungen können über die Zwischenablage
exportiert und importiert werden. Die Anwendung benötigt keinen Server.

Die Kernmodule unter `lib/core/companion/` sind unabhängig von der Oberfläche.
Beim Laden übernimmt Schema 9 den bisherigen Ortsfortschritt einmalig in
`builtin_atlas_030`. Eigene Weltpakete verwenden `world_pack_v1` mit den
Feldern `packId`, `title`, `author`, `version`, `attribution`, `themeAccentHex`,
`districts` (Bezirksnamen), `pins` und `safeCodes`. Die letzten beiden Listen
folgen `pins.json` und `codes.json`. Der Import ist auf 5 MiB begrenzt. Die
Prüfsumme ist FNV-1a-32 über das normalisierte, kompakte UTF-8-JSON ohne
`checksum`; sie ist keine Signatur.

Für eigene Pakete nutzt die Kartenauswahl Orte der Kategorie `stash`,
`Versteck`, `Unterschlupf` oder `safehouse` sowie Pins, deren `reward` mit
`Fahrzeug` beginnt. Das aktuelle Paketformat enthält keine Fahrzeuggeschwindigkeiten;
für diese Fahrzeuge bleibt die Fahrzeit daher unbekannt.

**Weltpakete** findest du auf Seite 2, im Profil und in den Einstellungen.
Füge JSON direkt oder aus der Zwischenablage ein. Auf Android und iOS kannst
du auch eine JSON-Datei oder ein eigenes Kartenbild (bis 3 MiB) wählen.
Das Bild liegt nur im App-Cache, im Web nur im Arbeitsspeicher. Es ist nicht
Teil des JSON-Exports. Der Standard-Atlas bleibt geschützt und wird als
Kopie mit der ID `atlas_030_copy` exportiert. Jedes Paket hat eigene Funde,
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

Orte können optional `spoilerHint` und `safeCode` enthalten. Das
**Spoiler-Schild** unten rechts auf der Karte wechselt zwischen
**Such-Kreis** (nur ein Suchbereich, kein Hinweis), **Hinweis** (exakter Pin,
Codes im Tipp maskiert) und **Exakt** (Pin, Tipp und Safe-Code). Die
Filter-Schublade blendet Kategorien einzeln aus; **Nur** zeigt mit einem Tipp
ausschließlich eine Kategorie. **Nur VERPASSBAR** zeigt verpassbare Orte, die
im Detailblatt das Abzeichen `VERPASSBAR · Kap. X` tragen.

Der einmalige Willkommensbildschirm (`atlas_onboarding_completed`) lässt
sich über **Einstellungen → Willkommen & Hinweise** erneut öffnen.

Die Tagesjagd wechselt um Mitternacht UTC. `DailyHuntEngine.restore` lädt
Aufgaben je Paket, `save` sichert sie zusammen mit dem gemeinsamen Zeitstand.
Ein früherer Kalendertag oder ein Rücksprung um mehr als fünf Minuten hält
die Wertung an. Die Trophäenwarteschlange zeigt erst nach `completeCurrent()`
das nächste Ereignis an.

Im Launcher zeigt die Karte **TÄGLICHE JAGD** unterhalb der oberen 55 % der
Szene die drei Tagesaufgaben, die Jagd-Serie und den Entdeckerrang (Rang 1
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

Weitere HD-Grafiken sind optional. Fehlt eine Datei, zeichnet die App eine
Vektorgrafik. Unterstützte Pfade (WebP):

- `assets/images/heroes/launcher_sunset.webp`, `launcher_night.webp`,
  `launcher_lagoon.webp`, `launcher_storm.webp` – die vier Launcher-Welten
- `assets/images/districts/<bezirk>.webp`, z. B. `vice_city`,
  `leonida_keys`, `grassrivers`, `port_gellhorn`, `ambrosia`, `mount_kalaga`
- `assets/images/arsenal/<id>.webp` je Fahrzeug oder Ausrüstung, ersatzweise
  je Kategorie `sports_car.webp`, `motorcycle.webp`, `offroader.webp`,
  `boat.webp` oder `tactical_gear.webp`

Der Vollbild-Launcher hat zwei wischbare Seiten. Unter **Profil & Weltstudio**
lassen sich die Begleitperson und **Bewegte Szenen (Parallax)** einstellen.
Die Leonida-Karte bündelt Orte beim Herauszoomen. Der frühere Standard-Atlas
bleibt als wählbares Weltpaket erhalten. Neue Installationen zeigen alle Kapitel an. Unter
**Story-Shield** lässt sich die Anzeige auf frühere Kapitel begrenzen.

## Creator-Werkzeuge

Der **Streamer-Clean-HUD** wird mit dem Kamerasymbol im Launcher-HUD oder in
der Kartenleiste umgeschaltet, alternativ unter **Einstellungen**. Er zeigt
`ATLAS AGENT` statt des Spielernamens und blendet die JSON-Datensicherung,
Versionsangaben sowie Herausgeber und Kontakt im Impressum aus. Die
HUD-Flächen werden nahezu deckend, Koordinaten- und Distanzanzeigen 15 %
größer. Der Schalter **9:16-Bildrahmen** zeichnet zusätzlich Eckmarken für
Hochformat-Aufnahmen, die keine Eingaben abfangen. Beide Einstellungen werden
lokal gespeichert (`atlas_streamer_hud_enabled`, `atlas_streamer_crop_guides`).

Die **9:16 Share-Card** lässt sich unter **Fortschritt**, auf Seite 2 des
Launchers, bei gefundenen Orten auf der Karte und bei Tresor-Codes öffnen. Sie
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
