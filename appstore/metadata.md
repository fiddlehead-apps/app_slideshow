# App Store Connect – Sola Diashow / Sola Slideshow

Texte zum Einfügen in App Store Connect. Zeichenlimits sind geprüft (Name/Untertitel 30, Werbetext 170, Keywords 100 Bytes, Beschreibung 4000).

## Allgemein

| Feld | Wert |
| --- | --- |
| Bundle-ID | `eu.fiddlehead.sola.slideshow` |
| SKU | `eu.fiddlehead.sola.slideshow` |
| Plattformen | iPhone, iPad, Mac (Mac Catalyst – im Mac App Store als eigene Plattform in derselben App) |
| Primärsprache | Deutsch (weitere: Englisch) |
| Kategorie | Foto und Video (Photo & Video) |
| Zweite Kategorie | Lifestyle |
| Preis | Kostenlos |
| Copyright | 2026 Christoph Schneider |
| Support-URL | https://fiddlehead.eu/sola-slideshow/support/ |
| Marketing-URL | https://fiddlehead.eu/sola-slideshow/ |
| Datenschutz-URL | https://fiddlehead.eu/sola-slideshow/privacy/ |
| Verschlüsselung | Im Info.plist erledigt (`ITSAppUsesNonExemptEncryption = NO`) |

## App-Datenschutz

Datenschutzangaben: „Daten werden nicht erfasst“ („Data Not Collected“). Die App schickt nichts an eigene Server; iCloud-Sync (nur wenn eingeschaltet) läuft über die private iCloud-Datenbank der Nutzerin bzw. des Nutzers, darauf hast du keinen Zugriff – das zählt bei Apple nicht als Datenerfassung durch dich.

## Altersfreigabe

Alle Fragen „Nein/Keine“ → 4+. Die App zeigt nur Bilder, die die Nutzerin bzw. der Nutzer selbst auswählt.

## Texte, Screenshots, Prüfungshinweise

Die Texte liegen als einzelne Dateien im fastlane-Format, eine Datei pro Feld und Sprache. Sie sind die einzige Quelle: hier ändern, dann hochladen. `fastlane check` prüft die Zeichenlimits und die Screenshots (Größe, kein Alphakanal).

| Was | Datei |
| --- | --- |
| Name (30 Zeichen) | `metadata/<sprache>/name.txt` |
| Untertitel (30) | `metadata/<sprache>/subtitle.txt` |
| Werbetext (170) | `metadata/<sprache>/promotional_text.txt` |
| Keywords (100 Bytes) | `metadata/<sprache>/keywords.txt` |
| Beschreibung (4000) | `metadata/<sprache>/description.txt` |
| Support-, Marketing-, Datenschutz-URL | `metadata/<sprache>/support_url.txt`, `marketing_url.txt`, `privacy_url.txt` |
| Neu in dieser Version (ab 1.1) | `metadata/<sprache>/release_notes.txt` (anlegen) |
| Copyright, Kategorien, Rechte an Inhalten | `metadata/copyright.txt`, `primary_category.txt`, `secondary_category.txt`, `content_rights.txt` |
| Altersfreigabe (alles „Keine“/„Nein“ → 4+) | `metadata/age_rating.json` |
| Hinweise für die Prüfung | `metadata/review_information/notes.txt` |
| Kontakt für die Prüfung | `metadata/review_information/first_name.txt`, `last_name.txt`, `email_address.txt`; die Telefonnummer steht bewusst nicht im Repo (öffentlich), sondern in `ASC_REVIEW_PHONE` |

`<sprache>` ist `de-DE` (Primärsprache, „Sola Diashow“) oder `en-US` („Sola Slideshow“). iOS- und Mac-Version bekommen dieselben Texte.

### Screenshots

- iPhone und iPad: `screenshots/<sprache>/`, je Gerät in der Reihenfolge der Dateinamen. Größen: iPhone 6,9" (1320 × 2868), iPad 13" (2064 × 2752).
- Mac: `screenshots-mac/<sprache>/` (2880 × 1800). Eigener Ordner, weil fastlane sonst versucht, sie in die iOS-Version zu laden.

Entstanden im Simulator (iPhone 18 Pro Max, iPad Pro 13" M5) mit Demodaten: Debug-Build mit dem Startargument `-demoData YES` (siehe `DemoData.swift`; im Release-Build nicht enthalten). Die Bilder dafür vorher nach `Documents/Demo/{Abend,Sommer,Landschaften}` im App-Container des Simulators kopieren; die Diashows werden als Ordner angelegt. `-demoScreen settings` öffnet zusätzlich die oberste Diashow mit ihren Einstellungen (`iphone-3`), `-demoScreen play` spielt sie nur ab. Mac: Debug-Build mit `-demoData YES -demoFolder <ordner mit Abend, Sommer, Landschaften>` und `-demoWindow 720x830` (Fenstergröße in Punkten). Sprache mit `-AppleLanguages (en)` bzw. `(de)`; für die Statusleiste des iPads die Systemsprache des Simulators passend einstellen, Uhrzeit mit `xcrun simctl status_bar … override --time 09:41`. Alle Namen und Bilder sind erfunden.

Der Simulator speichert PNGs mit Alphakanal, den App Store Connect ablehnt: danach `swift tools/noalpha.swift appstore/screenshots*/*/*.png`.

Stand der Screenshots: `iphone-1`, `iphone-3`, `ipad-1` und die Mac-Screenshots vom 5.12.2026; `iphone-2` und `ipad-2` zeigen nur ein Bild und sind vom 28.10.2026.

### Hochladen mit fastlane

Einmalig: API-Schlüssel (Rolle „App Manager“) nach `~/.appstoreconnect/`, nie ins Repo; in `~/.zshrc` `ASC_KEY_ID`, `ASC_ISSUER_ID` und `ASC_REVIEW_PHONE` (siehe `fastlane/Fastfile`). Dann im Repo:

```bash
fastlane metadata                       # iPhone/iPad: Texte, Screenshots, Altersfreigabe, Prüfungshinweise
fastlane metadata platform:mac          # dasselbe für die Mac-Version
fastlane metadata screenshots:false     # nur Texte
fastlane build                          # ./build.sh --testflight (iPhone/iPad und Mac)
fastlane select_build build:<nummer>                # Build der iOS-Version zuweisen
fastlane select_build build:<nummer> platform:mac   # Build der Mac-Version zuweisen
fastlane status                         # Versionen, Zustand, zugewiesener Build, letzte Uploads
```

Nichts davon reicht zur Prüfung ein. `fastlane pricing` setzt einmalig „kostenlos, alle Länder“. Nicht über die API: App-Datenschutz („Daten werden nicht erfasst“) – der bleibt in App Store Connect.

## Vor dem Einreichen

Erledigt (5.12.2026):

- [x] Texte, Kategorien, Copyright, Altersfreigabe, Rechte an Inhalten, Prüfungshinweise und Screenshots für iOS und Mac, Deutsch und Englisch (`fastlane metadata`, `fastlane metadata platform:mac`). Veröffentlichung: manuell.
- [x] Build **1.0 (202611301234)** für iOS und Mac zugewiesen. Gebaut aus `49b3143` (PR #4); seitdem hat sich nur Debug-Code für Screenshots geändert.
- [x] Datenschutzerklärung auf fiddlehead.eu mit Anschrift.
- [x] Preise und Verfügbarkeit: kostenlos (Basisland Deutschland), alle 175 Länder und Regionen, neue automatisch (über die API, wie bei Sola Geburtstage).

Noch in App Store Connect:

1. **App-Datenschutz:** „Daten werden nicht erfasst“ → Veröffentlichen.
2. **CloudKit-Schema auf Production deployen** (CloudKit Console → `iCloud.eu.fiddlehead.sola.slideshow` → Deploy Schema Changes), falls noch nicht geschehen. Sonst kann der iCloud-Sync im App-Store-Build nichts speichern.
3. In TestFlight kurz prüfen (iPhone und Mac), dann iOS- und Mac-Version „Zur Prüfung hinzufügen“.

Nach der Freigabe: App-Store-Link auf fiddlehead.eu eintragen (`appstore:` in `_data/apps.yml`, Eintrag `sola-slideshow`) und `git tag v1.0 49b3143 && git push origin v1.0`.
