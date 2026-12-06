# Sicherheit

Bitte Sicherheitslücken **nicht** als öffentliches Issue melden, sondern privat über
GitHub: Reiter **Security** → **Report a vulnerability**.

## Was VYORA schützt

- **API-Schlüssel**: nur im iOS-Schlüsselbund, nur auf diesem Gerät, nicht in Backups,
  nie im Code oder in diesem Repository.
- **Daten**: Profil, Mahlzeiten und Fotos bleiben auf dem iPhone, mit iOS-Dateischutz
  verschlüsselt. Kein Konto, keine Tracking- oder Analyse-Dienste.
- **Netzwerk**: nur HTTPS (App Transport Security ohne Ausnahmen), ausschließlich zu
  `api.anthropic.com`, ohne Zwischenspeicher und ohne Weiterleitungen.
- **Bau**: GitHub Actions mit minimalen Rechten, Actions auf feste Versionen (SHA)
  festgelegt, kein `pull_request_target`; Pull Requests aus Forks bekommen keine
  Schreibrechte und veröffentlichen nichts.
- **Testversion**: Die `.ipa` im Release „Testversion“ kommt mit SHA-256-Prüfsumme und
  einem Herkunftsnachweis von GitHub. Prüfen mit
  `gh attestation verify VYORA.ipa -R davidabend1-lgtm/bissfest-ios`.
