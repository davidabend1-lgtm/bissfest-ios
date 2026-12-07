# VYORA ohne Mac testen (Windows-PC + kostenlose Apple-ID)

So kommt VYORA auf dein iPhone, ohne Mac und ohne bezahltes Entwicklerkonto. GitHub baut die App, du installierst sie mit dem Gratis-Programm **Sideloadly** und deiner normalen Apple-ID.

## Was du wissen solltest

| Punkt | Mit kostenloser Apple-ID |
| --- | --- |
| Laufzeit | Die App startet **7 Tage** lang. Danach einfach erneut mit Sideloadly installieren. Einstellungen und Warteschlange bleiben erhalten. |
| Anzahl Apps | Höchstens 3 selbst installierte Apps gleichzeitig, höchstens 10 neue App-IDs pro 7 Tage. |
| Kamera und Fotos | Funktioniert, iOS fragt wie gewohnt nach. |
| Foto-Analyse | Funktioniert mit eigenem Claude-API-Schlüssel (Einstellungen in der App). |
| Daten | Mahlzeiten und Profil bleiben beim Erneuern erhalten. |

## Einmalig: PC vorbereiten

1. **iTunes und iCloud in der Web-Version** installieren, nicht aus dem Microsoft Store. Falls die Store-Versionen schon drauf sind, zuerst deinstallieren. Die richtigen Download-Links stehen auf [sideloadly.io](https://sideloadly.io).
2. **Sideloadly** von [sideloadly.io](https://sideloadly.io) herunterladen und installieren.
3. iPhone per Kabel anschließen, entsperren und bei „Diesem Computer vertrauen?“ auf **Vertrauen** tippen.

## Einmalig: iPhone vorbereiten

1. **Einstellungen > Datenschutz & Sicherheit > Entwicklermodus** einschalten. Das iPhone startet neu, danach „Einschalten“ bestätigen.
   (Der Schalter erscheint oft erst, nachdem Sideloadly einmal versucht hat, eine App zu installieren. Dann Schritt 3 unten machen und hierher zurückkommen.)

## App herunterladen

1. Auf GitHub im Repository rechts auf **Releases** und dort **Testversion** öffnen.
2. **VYORA.ipa** herunterladen. Dort liegt immer der neueste Stand von `main`.

**Sicherheit:** Die .ipa nur von dort laden, nie aus anderen Quellen. Wer prüfen will, dass die Datei
unverändert ist: In Windows im Ordner mit der Datei die Eingabeaufforderung öffnen und
`certutil -hashfile VYORA.ipa SHA256` eingeben. Die Zahl muss mit der Prüfsumme im Release-Text
(und in `VYORA.ipa.sha256`) übereinstimmen.

(Alternativ: **Actions > Testversion (.ipa)** > neuester Lauf > Artefakt **VYORA-ipa**. Das ist eine ZIP-Datei, darin liegt die .ipa.)

## Installieren

1. Sideloadly öffnen. Oben sollte dein iPhone stehen.
2. Die Datei **VYORA.ipa** in das Sideloadly-Fenster ziehen.
3. Bei **Apple account** deine Apple-ID eintragen und auf **Start** klicken. Passwort eingeben, bei Zwei-Faktor-Code den Code vom iPhone eintragen.
   Sideloadly meldet sich damit bei Apple an, um die App für dein Gerät zu signieren. Wer vorsichtig ist, legt dafür eine zweite, kostenlose Apple-ID an.
4. Warten bis „Done“ erscheint.
5. Auf dem iPhone: **Einstellungen > Allgemein > VPN und Geräteverwaltung**, deine Apple-ID antippen und **Vertrauen**.
6. VYORA öffnen, Profil anlegen, unter **Profil > Foto-Analyse** (Symbol oben rechts auf „Heute“) den Claude-API-Schlüssel eintragen.

## Nach 7 Tagen erneuern

- iPhone anschließen, in Sideloadly dieselbe .ipa (oder eine neuere) mit **derselben Apple-ID** installieren. Die Daten in der App bleiben erhalten.
- Bequemer: In Sideloadly die automatische Erneuerung („Sideloadly Daemon“) einschalten. Dann erneuert der PC die App selbst, wenn das iPhone im selben WLAN oder am Kabel ist und der PC läuft.

## Testen

- **Foto**: „Essen fotografieren“, Teller aufnehmen. Nach wenigen Sekunden erscheinen Bestandteile, Mengen und eine Kalorien-Spanne. Rückfrage beantworten, Mengen mit dem Regler anpassen, speichern.
- **Ohne Foto**: Knopf links neben „Essen fotografieren“, Lebensmittel aus der Liste wählen.
- **Profil**: Unter „Ich“ Lebensphase (Alltag, Ab 65, Kraft, Ausdauer) und Ziel ändern, „Warum diese Zahlen?“ aufklappen.

## Häufige Probleme

| Meldung | Lösung |
| --- | --- |
| iPhone wird nicht erkannt, `NP_E_CONN_FAILED`, `AFC_E_MUX_ERROR` | iTunes aus dem Microsoft Store deinstallieren und die Web-Version installieren. Kabel und „Vertrauen“ prüfen. |
| „Maximum number of apps“ | Eine andere selbst installierte App löschen (höchstens 3). |
| „You can create up to 10 App IDs every 7 days“ | Ein paar Tage warten oder dieselbe Bundle-ID weiterverwenden (nicht ändern). |
| App startet nicht mehr / ist ausgegraut | Die 7 Tage sind um: erneut installieren. |
| „Nicht vertrauenswürdiger Entwickler“ | Schritt 5 unter „Installieren“. |
