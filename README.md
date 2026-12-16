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

Die Workflows erstellen die Android- und Web-Plattformverzeichnisse selbst.
Für ein dauerhaft signiertes Android-Release müssen die Repository-Secrets
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
und `ANDROID_KEY_PASSWORD` eingerichtet werden. Das Schlüsselpasswort muss den
privaten Schlüssel des angegebenen Alias entsperren; der Android-Workflow
prüft dies vor dem Build.
