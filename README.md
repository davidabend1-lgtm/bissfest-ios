# Bissfest

iPhone-App: Essen fotografieren, Kalorien und Nährwerte sehen, mit nachvollziehbaren Tagesvorgaben für Alltag, Sport und ab 65.

Was Bissfest anders macht:

- **Ehrliche Schätzung**: zu jeder Mahlzeit eine Spanne („wahrscheinlich 560–720 kcal“) und ein Sicherheits-Etikett statt einer scheingenauen Zahl.
- **Eine gezielte Rückfrage**: die Analyse fragt nach dem, was die Schätzung am meisten verbessert (meist verstecktes Öl, Butter, Sahne). Ein Tipp, fertig.
- **Vorgaben mit Begründung**: Alltag, Ab 65, Kraftsport, Ausdauersport, jeweils mit Ziel Abnehmen / Halten / Aufbauen. „Warum diese Zahlen?“ zeigt jeden Rechenschritt und die Quellen.
- **Tagesbalance statt Schuldgefühl**: Punkte für gute Versorgung (Eiweiß, Ballaststoffe, Energie im Zielbereich) und ein konkreter nächster Schritt.
- **Privat**: kein Konto, keine Werbung, keine Analyse-Tools. Mahlzeiten und Fotos bleiben auf dem iPhone.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `Packages/BissfestCore` | Rechenkern als Swift-Paket, ohne iOS: Tagesvorgaben, Mahlzeiten und Spannen, Tagesbalance, Lebensmittel-Liste, Anfrage an und Antwort von der Claude-API. Mit Tests. |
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

Den API-Schlüssel trägt man in der App ein (Ich > Einstellungen); er liegt im Schlüsselbund.

### Ohne Internet

- Ohne Internet (oder ohne Schlüssel) erkennt Apples Bilderkennung auf dem iPhone (`VNClassifyImageRequest`, Vision), was auf dem Foto ist. `OfflineEstimator` ordnet die Begriffe der eingebauten Liste (rund 45 Lebensmittel) mit üblicher Portion zu, mit weiter Spanne (±40 %) und Sicherheit höchstens „ungefähr“.
- Solche Mahlzeiten sind als „wartet auf Internet“ markiert. Sobald das iPhone wieder online ist (oder die App geöffnet wird), schätzt Bissfest sie automatisch mit Claude genauer. „Schätzung so lassen“ beendet das.
- Einstellung „Nur auf dem iPhone“: nie ein Foto ins Internet, immer die grobe Schätzung.
- Später (iOS 27, Geräte mit Apple Intelligence): Apples Sprachmodell auf dem Gerät versteht seit WWDC 2026 auch Bilder (Foundation Models, `Attachment`). Damit ginge eine deutlich bessere Offline-Analyse. Die GitHub-Bau-Rechner haben aktuell nur Xcode 26.6, daher noch nicht eingebaut.

Für einen App-Store-Start gehört der Schlüssel nicht in die App, sondern auf einen kleinen eigenen Server, der die Anfragen weiterreicht (siehe Konzept).

## Ohne Mac aufs iPhone

Wie bei FotoNest: GitHub baut eine `.ipa`, Installation unter Windows mit Sideloadly und kostenloser Apple-ID. Anleitung: [docs/iphone-ohne-mac.md](docs/iphone-ohne-mac.md). Die Datei liegt nach jedem Stand auf `main` im Release „Testversion“ (oder Actions > Testversion (.ipa) > Run workflow).

## Auf dem Mac

1. `brew install xcodegen`, im Projektordner `xcodegen` ausführen.
2. `Bissfest.xcodeproj` öffnen, unter Signing & Capabilities das eigene Team wählen, auf dem iPhone starten.

## Tests und Vorführmodus

- Rechenkern: `cd Packages/BissfestCore && swift test` (läuft bei jedem Push unter Linux).
- Bei Pull Requests baut GitHub die App im Simulator und legt Bildschirmfotos (hell und dunkel) im Zweig `screenshots` ab.
- Startargument `-demoScreen today|result|week|profile|onboarding` zeigt Beispieldaten (nur Debug-Builds).
