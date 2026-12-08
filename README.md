# VYORA

Premium-Ernährungsbegleiter fürs iPhone: Mahlzeit scannen, den Rest erledigt die App (Erkennung, Gewicht, Nährwerte, Mahlzeit nach Uhrzeit, Speichern). Dazu Nährwerte, ein Planer mit erklärten Vorschlägen und ruhige Einblicke, ohne Druck.

Interaktiver Prototyp und Designsystem: https://claude.ai/artifact/NhWKkp9EEUgunyKmjggcMV

Grundsätze (aus dem VYORA-Handoff):

- **Ehrliche Schätzung**: Fotowerte immer mit „≈“, Kalorien auf 10 gerundet, Spanne und Sicherheit („Sicher erkannt“, „Portion geschätzt“, „Bitte prüfen“). Jede Zahl zeigt ihre Herkunft: KI-Foto, Auf dem iPhone, Datenbank oder Rezept.
- **Nur scannen**: Mit „Automatisch speichern“ (Standard, Profil > Foto-Analyse) öffnet „Scan“ direkt die Kamera, und eine erkannte Mahlzeit landet sofort im Tagebuch, mit Zeitpunkt aus dem Foto und Mahlzeittyp nach Uhrzeit. Eine Leiste bietet danach „Ändern“ und „Rückgängig“. Wird nichts Eindeutiges erkannt, öffnet sich die Prüfansicht. Ist die Einstellung aus, wird wie früher erst nach „Als Mittagessen speichern“ gespeichert.
- **Gewicht aus dem Foto**: Claude schätzt je Bestandteil Gramm plus Spanne, mit Größenvergleich (Teller, Besteck, Hand), Fläche × Höhe, Stückzahl × Stückgewicht und lesbaren Packungsangaben. Ohne Internet nimmt VYORA die eigenen üblichen Portionen der Person (Median der letzten bestätigten Mengen), sonst die Standardportion.
- **Packung lesen**: „Scan“ > „Packung: Nährwerttabelle lesen“ liest Nährwerte je 100 g, Portionsgröße und Barcode per Texterkennung auf dem iPhone, ohne Internet. Produkte mit Barcode merkt sich VYORA, beim nächsten Scan sind die Werte sofort da.
- **Genauigkeit sichtbar**: Jede Foto-Schätzung merkt sich ihre ursprüngliche Menge. Bestätigt oder korrigiert man sie („Menge stimmt“), zeigt „Einblicke“ ab 5 Fällen, wie oft die echte Menge in der Spanne lag und ob VYORA eher zu viel oder zu wenig schätzt.
- **Ruhig statt laut**: keine Streaks, keine Schuld- oder Schamsprache, keine medizinischen Versprechen. Kalorien lassen sich ausblenden; unter 18 Jahren gibt es kein Kalorienbudget.
- **Erklärbar**: Vorgaben, Vorschläge und Einblicke haben jeweils ein „Warum?“.
- **Privat**: kein Konto, keine Werbung, keine Analyse-Tools. Kamera erst, wenn man scannt. Export als JSON oder als Tabelle (CSV), Löschen mit einem Tipp.

## Bereiche

| Tab | Inhalt |
| --- | --- |
| Heute | Tagesring (gegessen und geplant), Eiweiß, Ballaststoffe, nächster sinnvoller Schritt, Zeitleiste, Schnellaktionen, Vorschlag |
| Nährwerte | Tag (filterbar nach Mahlzeit), Woche, Monat; Quellen der Werte; fehlende Tage bleiben leer statt als „0“ |
| Scan (Mitte) | Sucher mit Hinweisen, Foto oder Mediathek, manuelle Suche; danach Prüfen-Ansicht mit Mengen, Rückfrage und Speichern |
| Planer | Heute und Woche, Rezepte passend zu Ernährungsform und Ausschlüssen, Vorschläge mit Begründung, Einkaufsliste zum Teilen |
| Einblicke | Muster über die letzten Tage, jeweils mit „Warum sehe ich das?“, ausblendbar; Essenszeiten nur auf Wunsch |

Profil (oben rechts auf Heute): Schwerpunkt, Ziel, Körperdaten (überspringbar), Ernährungsform, Ausschlüsse, Foto-Analyse, Export, Löschen.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `Packages/VyoraCore` | Rechenkern als Swift-Paket, ohne iOS: Profil, Tagesvorgaben, Mahlzeiten mit Spannen und Herkunft, Tagesbalance, Lebensmittel-Liste, Rezepte und Vorschläge, Einblicke, Anfrage an und Antwort von der Claude-API. Mit Tests. |
| `docs/` | Technik ([vyora-technik.md](docs/vyora-technik.md)), Produkt und Tests ([vyora-produkt.md](docs/vyora-produkt.md)), Icon-Vorlage (`docs/brand`), Installation ohne Mac |
| `App/Sources` | Die iOS-App (SwiftUI, ab iOS 17). |
| `project.yml` | Beschreibung des Xcode-Projekts für [XcodeGen](https://github.com/yonaskolb/XcodeGen). |

## Tagesvorgaben

| Schritt | Formel |
| --- | --- |
| Grundumsatz | Mifflin-St Jeor: 10 × kg + 6,25 × cm − 5 × Alter, +5 (Mann) bzw. −161 (Frau) |
| Gesamtumsatz | Grundumsatz × PAL 1,4 / 1,6 / 1,8 / 2,0 (DGE) |
| Abnehmen | −20 %, höchstens −500 kcal; ab 65 sanfter: −10 %, höchstens −300 kcal; nie unter Grundumsatz bzw. 1.200 / 1.500 kcal; bei BMI < 18,5 kein Defizit |
| Aufbauen | +10 %, höchstens +300 kcal |
| Eiweiß (g/kg) | Alltag 0,8 · Ab 65 1,0 · Ausdauer 1,4 · Kraft 1,8; beim Abnehmen höher; bei BMI > 30 mit Gewicht bei BMI 25 |
| Fett | 30 % der Energie (Ausdauer 25 %) |
| Kohlenhydrate | der Rest |
| Ballaststoffe | mindestens 30 g |

Quellen: Mifflin et al. 1990; DGE-Referenzwerte; ISSN-Positionspapier „Protein and exercise“ (2017); Morton et al. 2018. Kinder, Schwangerschaft und Erkrankungen sind bewusst nicht abgedeckt, die App weist darauf hin.

## Foto-Analyse

Das Foto wird auf 1024 px verkleinert und direkt an die Claude-API (Modell `claude-opus-5-5`, strukturierte JSON-Ausgabe) geschickt. Zurück kommen Bestandteile mit Gramm-Spanne, Nährwerten je 100 g, Sicherheit und höchstens einer Rückfrage. Die App rechnet alles Weitere selbst, daher ändern sich Kalorien sofort, wenn man den Mengen-Regler bewegt.

Den API-Schlüssel trägt man in der App ein (Profil > Foto-Analyse); er liegt im Schlüsselbund.

### Ohne Internet (Standard)

Standard ist „Nur auf dem iPhone“: Kein Foto verlässt das Gerät.

1. **Apple Intelligence** (iOS 27, iPhone 15 Pro oder neuer): `AppleIntelligenceAnalyzer` gibt das Foto mit den Begriffen der Bilderkennung als Hinweis an Apples Sprachmodell auf dem Gerät (Foundation Models, `Attachment`, geführte Ausgabe `@Generable`). Es nennt Bestandteile mit Gewicht. `OnDeviceAnalysis` (Rechenkern) nimmt die Nährwerte je 100 g aus der eingebauten Liste, wo `FoodMatcher` den Namen zuordnen kann (deutsche Zusammensetzungen wie „Rinderhack“ → „hack“), begrenzt Mengen auf ¼ bis 4 Portionen, mischt persönliche Portionen ein und prüft unbekannte Nährwerte (Energie gegen Makros).
2. **Rückfall Bilderkennung** (alle iPhones): `VNClassifyImageRequest` auf dem ganzen Foto und dem auffälligsten Ausschnitt (meist der Teller). `OfflineEstimator` ordnet die Begriffe der eingebauten Liste (rund 165 Lebensmittel und Gerichte) mit persönlicher oder üblicher Portion zu, mit weiter Spanne.

Freiwillig lässt sich unter Profil > Foto-Analyse „Zusätzlich mit Claude“ wählen (eigener API-Schlüssel). Dann gehen Fotos an die Claude-API, und offline geschätzte Mahlzeiten werden später automatisch genauer geschätzt.

Gebaut wird mit Xcode 27 (`runs-on: xcode-27`), FoundationModels ist schwach gelinkt.

Für einen App-Store-Start gehört der Schlüssel nicht in die App, sondern auf einen kleinen eigenen Server, der die Anfragen weiterreicht (siehe Konzept).

## Ohne Mac aufs iPhone

Wie bei FotoNest: GitHub baut eine `.ipa`, Installation unter Windows mit Sideloadly und kostenloser Apple-ID. Anleitung: [docs/iphone-ohne-mac.md](docs/iphone-ohne-mac.md). Die Datei liegt nach jedem Stand auf `main` im Release „Testversion“ (oder Actions > Testversion (.ipa) > Run workflow).

## Auf dem Mac

1. `brew install xcodegen`, im Projektordner `xcodegen` ausführen.
2. `VYORA.xcodeproj` öffnen, unter Signing & Capabilities das eigene Team wählen, auf dem iPhone starten.

## Tests und Vorführmodus

- Rechenkern: `cd Packages/VyoraCore && swift test` (läuft bei jedem Push unter Linux).
- Bei Pull Requests baut GitHub die App im Simulator und legt Bildschirmfotos im Zweig `screenshots` ab (VYORA ist in Version 1 nur dunkel).
- Startargument `-demoScreen today|result|nutrition|scan|planner|plannerweek|insights|onboarding` zeigt Beispieldaten (nur Debug-Builds).
