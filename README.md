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

HD-Grafiken sind optional. Fehlt eine Datei, zeichnet die App die
Vektorgrafik. Unterstützte Pfade (WebP):

- `assets/images/world_map_hd.webp` – Kartengrundlage im Weltraster 1000 × 1000
- `assets/images/heroes/launcher_sunset.webp`, `launcher_night.webp`,
  `launcher_lagoon.webp`, `launcher_storm.webp` – die vier Launcher-Welten
- `assets/images/districts/<bezirk>.webp` mit `nordhafen`, `altstadt_kai`,
  `korallenbucht`, `industrie_pier`, `lagunen_insel`, `suedkap`
- `assets/images/arsenal/<id>.webp` je Fahrzeug oder Ausrüstung, ersatzweise
  je Kategorie `sports_car.webp`, `motorcycle.webp`, `offroader.webp`,
  `boat.webp` oder `tactical_gear.webp`

Der Vollbild-Launcher hat zwei wischbare Seiten. Unter **Profil & Weltstudio**
lassen sich die Begleitperson und **Bewegte Szenen (Parallax)** einstellen.
Die Küstenkarte enthält 90 Orte in sechs Bezirken und bündelt sie beim
Herauszoomen. Neue Installationen zeigen alle Kapitel an. Unter
**Story-Shield** lässt sich die Anzeige auf frühere Kapitel begrenzen.

Die Workflows erstellen die Android- und Web-Plattformverzeichnisse selbst.
Für ein dauerhaft signiertes Android-Release können die entsprechenden
Repository-Secrets für den Keystore eingerichtet werden.
