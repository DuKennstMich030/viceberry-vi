# BLNVI: Taktik-Kommando

Inoffizieller Offline-Guide von DuKennstMich030, Version 8.0.0.
Fahrzeug-, Waffen-, Börsen- und Heist-Daten sind Simulationen und keine
bestätigten Spielinhalte. Kataloge werden aus `assets/data/` geladen.

Die simulierte Versteck-Auszahlung startet beim ersten Start dieser Version.
Alle bereits als Kartenstartpunkt auswählbaren Verstecke zählen als verfügbar;
pro Versteck fallen 100 Guthaben pro Stunde an, maximal für 24 Stunden.
Bei zurückgestellter Geräteuhr wird nichts ausgezahlt. Im Store-Modus ist
die Auszahlung ebenso wie die übrigen Simulationsmodule deaktiviert.

Für lokale Prüfungen nach `flutter pub get`:
`dart run build_runner build --delete-conflicting-outputs`,
`flutter analyze --no-fatal-infos` und `flutter test`. Fonts und Sprite-Ordner
werden wie in den GitHub-Actions-Workflows vorbereitet.