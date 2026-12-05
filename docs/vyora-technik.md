# VYORA: technische Umsetzung

Stand Dezember 2026. Ziel: Version 1 als native iPhone-App (iOS 17+), dunkles Premium-Design, Foto-Schätzung mit klarer Unsicherheit.

## 1. Architektur

```
App (SwiftUI, @Observable)          VyoraCore (Swift-Paket, ohne UIKit)
├─ VyoraApp / RootView (5 Tabs)     ├─ Profile, TargetCalculator, DailyTargets
├─ TodayView, NutritionView         ├─ Meal, FoodItem, ValueSource, Confidence
├─ ScanView → CaptureFlow           ├─ DayBalance (nächster Schritt)
│   └─ MealEditor (Prüfen)          ├─ FoodAnalysis + ClaudeFoodRequest (JSON-Schema)
├─ PlannerView, RecipeSheet         ├─ OfflineEstimator + FoodCatalog
├─ InsightsView                     ├─ Planning: RecipeBook, PlannedMeal, MealSuggester
├─ ProfileView (Profil, Onboarding) └─ Insights: NutritionHistory, InsightEngine
├─ AppStore (Zustand, JSON-Datei)
├─ FoodAnalyzer (Claude), OfflineAnalyzer (Vision)
└─ Theme (Design-Tokens, Komponenten)
```

- **Rechenkern getrennt von der Oberfläche.** Alles, was rechnet oder entscheidet (Vorgaben, Rundung, Vorschläge, Einblicke), liegt in `VyoraCore` und läuft auch unter Linux. So lässt es sich bei jedem Push günstig testen.
- **Ein Zustandsobjekt.** `AppStore` hält Profil, Mahlzeiten, Pläne und Einstellungen und speichert sie als eine JSON-Datei im App-Ordner (Dateischutz „complete until first user authentication“). Fotos liegen daneben als JPEG.
- **Design-Tokens an einer Stelle.** `Theme.swift` enthält die Farben (Obsidian, Forest, Vital Green …), Abstände (4-pt-Raster), Radien und die Grundbausteine (Card, Chip, ProgressRing, NutrientBar, ConfidenceBadge, SourceBadge, Buttons).

### Abgewogene Alternativen

| Frage | Gewählt | Verworfen, weil |
| --- | --- | --- |
| Speicher | JSON-Datei | SwiftData: mehr Migrationsaufwand, für einige tausend Mahlzeiten unnötig. Wechsel später möglich, der Snapshot ist versionierbar. |
| Foto-Analyse | Claude-API mit JSON-Schema | Eigenes Modell: kein Trainingsmaterial. Foundation Models mit Bildern: erst ab iOS 27 und Xcode 27, der GitHub-Bau hat aktuell Xcode 26.6. |
| Offline | Vision-Klassifikation + eingebaute Liste | Keine Offline-Analyse: widerspricht dem Wunsch, auch ohne Netz zu erfassen. |
| Lebensmittel-Datenbank | eingebaute Liste (≈ 50 Einträge) | Open Food Facts / BLS: Lizenz- und Größenfragen, gehört in Phase 2. |
| Gesundheitsdaten | Platzhalter | HealthKit braucht Entitlement und bezahltes Entwicklerkonto. |

## 2. Datenmodell (Kern)

- `Profile`: Name, Alter, Geschlecht (auch „Keine Angabe“), Größe, Gewicht, Aktivität, Lebensstil, Ziel, **Schwerpunkt** (Balance, Energie, Eiweiß, Gewicht, Eigene Ziele), Ernährungsform, Ausschlüsse, eigener Kalorienwert, „Standardwerte genutzt“. Ältere gespeicherte Profile werden mit `decodeIfPresent` weiter gelesen.
- `Meal` mit `FoodItem`s: Gramm mit Spanne, Werte je 100 g, Sicherheit, **Herkunft** (`ValueSource`).
- `PlannedMeal`: Tag, Mahlzeit, Rezept, Portionen. Nährwerte werden aus dem Rezept berechnet, nie gespeichert.
- Einblicke werden nicht gespeichert, nur ausgeblendete IDs und gewählte Kategorien.

## 3. KI-Schätzung und Unsicherheit

1. Foto wird auf 1024 px verkleinert und an `claude-opus-5-5` geschickt (strukturierte Ausgabe per JSON-Schema).
2. Zurück kommen Bestandteile mit Gramm-Spanne, Werten je 100 g, Sicherheit und höchstens einer Rückfrage.
3. Der Systemprompt verbietet Allergen-Aussagen und exakte Grammangaben als Tatsache.
4. Die App rechnet selbst weiter: Mengen-Regler ändern sofort alle Werte. Anzeige immer mit „≈“, kcal auf 10 gerundet.
5. **Nichts wird ohne Bestätigung gespeichert.** Verwerfen ist jederzeit möglich.
6. Ohne Netz: Vision erkennt Begriffe, `OfflineEstimator` nimmt übliche Portionen (±40 %, Sicherheit höchstens „Portion geschätzt“). Die Mahlzeit wird später automatisch mit Claude nachgeschätzt, außer im Modus „Nur auf dem iPhone“.

## 4. Datenschutz

- Kein Konto, kein Tracking, keine Werbe- oder Analyse-SDKs. `PrivacyInfo.xcprivacy` ist im Bundle.
- Kamera-Erlaubnis erst beim ersten Scan, mit eigener Erklärung davor. Bei Ablehnung: Hinweis mit Link in die Einstellungen und manuelle Suche als Ausweg.
- Foto verlässt das Gerät nur zur Analyse und nur im Modus mit Internet.
- Export aller Daten als JSON (Teilen-Menü), Löschen aller Daten mit Bestätigung.
- **Vor dem App Store:** der API-Schlüssel darf nicht in der App liegen. Ein kleiner eigener Server (z. B. Cloudflare Worker) reicht Anfragen weiter, begrenzt pro Gerät (App Attest) und speichert keine Fotos.

## 5. Verantwortung

- Unter 18: kein Kalorienbudget, Fokus auf Ausgewogenheit.
- Untergrenzen für Kalorien (je nach Geschlecht 1.200 bis 1.500 kcal), auch bei eigenem Ziel.
- Keine medizinischen Aussagen; Hinweis auf Fachleute bei Erkrankungen, Schwangerschaft, Essstörungen.
- Sprache ohne Wertung („über dem Ziel“ statt „zu viel“), keine Streaks.

## 6. Barrierefreiheit

- Dynamic Type überall, Zahlen mit `monospacedDigit`.
- Kontraste auf Obsidian: Pearl 16,6 : 1, Muted 8,9 : 1, Vital Green 13,4 : 1, Warning 10,7 : 1, Error 6,8 : 1.
- Ring und Balken haben Textbeschreibungen für VoiceOver; Farbe trägt nie allein Bedeutung (Sicherheit hat Symbol und Text).
- Tippflächen mindestens 44 pt.

## 7. Tests und Bau

| Ebene | Was | Wo |
| --- | --- | --- |
| Rechenkern | Vorgaben, Rundung, Analyse-JSON, Offline-Schätzung, Rezepte, Diät-Filter, Vorschläge, Einblicke, alte Profile | `swift test`, Linux bei jedem Push |
| App-Bau | Kompiliert die ganze App | macOS-Runner, nur bei Pull Requests (Mac-Minuten zählen 10-fach) |
| Bildschirmfotos | 7 Demo-Bildschirme im Simulator | gleicher Lauf, Zweig `screenshots` |
| Testversion | `.ipa` für Sideloadly | bei jedem Stand auf `main` |

Noch offen: UI-Tests (XCUITest) für den Scan-Ablauf, Snapshot-Tests der Komponenten.

## 8. Release-Plan

1. **Jetzt:** Testversion per Sideloadly, eigener Schlüssel.
2. **Vor TestFlight:** bezahltes Entwicklerkonto, Proxy-Server, HealthKit (Gewicht lesen, Energie schreiben), Lokalisierung Englisch.
3. **App Store:** Datenschutz-Angaben („Daten nicht mit dir verknüpft“), Altersfreigabe 4+, Hinweis „keine medizinische Beratung“ in der Beschreibung.
