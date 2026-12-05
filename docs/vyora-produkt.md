# VYORA: Produkt, Abnahme und Tests

## Positionierung

VYORA ist ein ruhiger Ernährungsbegleiter für Erwachsene, die bewusster essen wollen, ohne Kalorien-Druck. Kern ist der schnelle Foto-Scan mit ehrlicher Unsicherheit, ergänzt um Planung und erklärte Einblicke.

**Abgrenzung:** gegenüber Zähl-Apps (MyFitnessPal, Yazio) kein Druck, keine Streaks, Kalorien optional; gegenüber reinen KI-Scannern (Cal AI) transparente Herkunft jeder Zahl und Bestätigung vor dem Speichern.

## Marktvergleich (Stand Dezember 2026)

| Muster im Markt | Beispiele | VYORA |
| --- | --- | --- |
| Foto-Scan als Hauptweg | Cal AI, Lose It!, MyFitnessPal | Scan in der Mitte der Tab-Leiste, aber Suche und „Wiederholen“ gleichwertig daneben, nicht erst nach einem Fehlschlag. |
| Erkannte Bestandteile mit Gramm, Entfernen, Ergänzen, dann Bestätigen | BitePal, Cal AI („Fix Issue“) | Gleich, plus Spanne, Sicherheit und Herkunft je Bestandteil. |
| Budget als Rechnung („Ziel − Essen = übrig“) | MyFitnessPal | Ring mit gegessen und geplant, „Nach Plan noch ≈ … kcal“; Kalorien abschaltbar. |
| Streaks und Gewichtsprognosen | FatSecret, WeightBuddy, MyFitnessPal | Bewusst nicht: erfasste Tage ohne Serie, keine Prognose. |
| Getrennte Einwilligungen | FatSecret | Kamera erst beim Scan, Apple Health später einzeln. |

**Genauigkeit:** Eine NIH-geförderte Studie (NUTRITION 2026, 102 Laborgerichte) fand, dass Foto-Funktionen von Cal AI, Lose It!, MyFitnessPal und Appediet die Energie im Mittel um etwa ein Drittel unterschätzen, Fett um rund 30 g je Mahlzeit. Folgen für VYORA:

- Der Analyse-Prompt führt Zubereitungsfett als eigenen Bestandteil und lässt die Spanne nach oben offen.
- Die Prüfen-Ansicht bietet „+ 1 TL Öl / + 1 EL Öl / + Butter“ mit einem Tipp an, wenn kein Fett erkannt wurde.
- Die Rückfrage zielt zuerst auf verstecktes Fett.
- Werte bleiben als „≈“ gekennzeichnet; VYORA verspricht keine Genauigkeit.

Quellen: [Healio, 4.8.2026](https://www.healio.com/news/primary-care/20260804/ai-photobased-calorietracking-tools-underestimate-them-by-33), [Screensdesign: Calorie tracker app design](https://screensdesign.com/articles/calorie-tracker-app-design/).

## MVP: Abnahmekriterien

| Bereich | Kriterium |
| --- | --- |
| Onboarding | In unter 60 Sekunden fertig; Körperdaten überspringbar; Schwerpunkt wählbar; Ernährungsform und Ausschlüsse erfassbar. |
| Scan | Kamera-Erlaubnis erst beim ersten Scan, mit Erklärung davor. Abgelehnt: klarer Ausweg (Einstellungen, Mediathek, Suche). |
| Analyse | Ergebnis mit „≈“, kcal auf 10 gerundet, Sicherheit je Bestandteil, Herkunft sichtbar. Höchstens eine Rückfrage. |
| Prüfen | Menge ändern (±10 g, Regler), Bestandteil entfernen oder ergänzen, Mahlzeit wählen. Speichern nur per Bestätigung, Verwerfen jederzeit. |
| Verwerfen | Verwerfen fragt einmal nach, damit keine geprüfte Schätzung versehentlich verloren geht. |
| Fehler | Kein Netz: Offline-Schätzung mit Hinweis, später automatisch genauer. Kein Essen erkannt: freundlicher Hinweis und manuelle Suche. |
| Heute | Tagesring gegessen / geplant, Eiweiß und Ballaststoffe, ein nächster Schritt, Zeitleiste. Leerer Tag ohne Wertung. |
| Nährwerte | Tag, Woche, Monat; fehlende Tage leer statt „0“; Textzusammenfassung für VoiceOver. |
| Planer | Rezepte nur passend zu Ernährungsform und Ausschlüssen; jeder Vorschlag mit Begründung; einplanen, tauschen, als gegessen speichern. |
| Einblicke | Nur mit genug Daten; jeweils „Warum sehe ich das?“; ausblendbar; Kategorien abschaltbar; Essenszeiten nur auf Wunsch. |
| Verantwortung | Kalorien ausblendbar; unter 18 kein Kalorienbudget; keine Scham-Sprache; keine medizinischen Aussagen. |
| Daten | Export als JSON; alles löschen mit Bestätigung; kein Konto. |
| Barrierefreiheit | Dynamic Type bis AX-Größen ohne abgeschnittene Zahlen; VoiceOver liest Ring, Balken und Sicherheit sinnvoll vor; Kontrast ≥ 4,5 : 1. |

## Usability-Test (5 Personen, je 30 Minuten)

**Teilnehmende:** 2 Personen, die schon Kalorien zählen; 2, die es abgebrochen haben; 1 Person über 60. Eigene iPhones, Testversion per Sideloadly oder TestFlight.

**Aufgaben**

1. Richte VYORA für dich ein. *(Zeit, Abbrüche, wird „Überspringen“ verstanden?)*
2. Fotografiere dein nächstes Essen und speichere es. *(Wird die Spanne verstanden? Wird vor dem Speichern geprüft?)*
3. Die Analyse hat die Portion zu groß geschätzt. Korrigiere sie. *(Findet man ±10 g und den Regler?)*
4. Was fehlt dir heute noch? *(Wird der nächste Schritt gelesen und verstanden?)*
5. Plane ein Abendessen für morgen, das zu dir passt. *(Wird die Begründung bemerkt?)*
6. Blende die Kalorien aus. *(Auffindbarkeit im Profil)*
7. Warum zeigt dir VYORA diesen Einblick? *(„Warum?“ gefunden?)*

**Nachgespräch:** Wie hat sich die App angefühlt (Druck oder Ruhe)? Wie sehr vertraust du den Zahlen und warum? Was würdest du vermissen?

**Erfolg:** 4 von 5 schaffen Aufgaben 1–3 ohne Hilfe; niemand speichert versehentlich; mindestens 3 von 5 beschreiben die Schätzung als „ehrlich“ oder „nachvollziehbar“.

## Kennzahlen nach dem Start

- Anteil Scans, die gespeichert werden (Ziel > 70 %), und Anteil mit Korrektur (zeigt Schätzqualität).
- Tage mit mindestens einem Eintrag pro Woche (statt Streaks).
- Abbruch im Onboarding je Schritt.
- Nur als Zähler auf dem Gerät oder mit ausdrücklicher Zustimmung; Version 1 erhebt keine Nutzungsdaten.
