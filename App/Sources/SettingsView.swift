import SwiftUI
import VyoraCore

/// Einstellungen zur Foto-Analyse: Claude-API-Schlüssel und Analyse-Modus.
/// Datenschutz, Export und Löschen liegen im Profil.
struct AnalysisSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var key = ""
    @State private var mode = AnalysisMode.current
    @State private var keyProblem: String?
    @State private var autoSave = CaptureSettings.autoSave
    private let aiStatus = AppleIntelligenceAnalyzer.status

    private var trimmedKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    SectionLabel("Erfassung")
                    Card {
                        Toggle(isOn: $autoSave) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Automatisch speichern")
                                    .font(Theme.body)
                                Text("Nur scannen: Erkennung, Gewicht, Nährwerte und Mahlzeit nach Uhrzeit passieren von selbst.")
                                    .font(Theme.footnote)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        .tint(Theme.accent)
                        .onChange(of: autoSave) { _, value in CaptureSettings.autoSave = value }
                    }
                    Text("Ist es an, öffnet „Scan“ direkt die Kamera, und eine erkannte Mahlzeit landet sofort im Tagebuch. Korrigieren kannst du danach mit „Ändern“ oder jederzeit unter „Heute“. Wird nichts Eindeutiges erkannt, öffnet sich die Prüfansicht.")
                        .font(Theme.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }

                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    SectionLabel("Auf dem iPhone")
                    Card {
                        Label(aiStatus.label,
                              systemImage: aiStatus == .available ? "checkmark.seal.fill" : "info.circle")
                            .font(Theme.subhead)
                            .foregroundStyle(aiStatus == .available ? Theme.accent : Theme.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    SectionLabel("Analyse-Modus")
                    Card(padding: Theme.Space.s) {
                        VStack(spacing: 0) {
                            ForEach(AnalysisMode.allCases, id: \.self) { option in
                                Button {
                                    mode = option
                                    AnalysisMode.current = option
                                } label: {
                                    HStack {
                                        Text(option.label)
                                            .font(Theme.body)
                                            .foregroundStyle(Theme.textPrimary)
                                        Spacer()
                                        if mode == option {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(Theme.accent)
                                                .accessibilityHidden(true)
                                        }
                                    }
                                    .padding(Theme.Space.m)
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(mode == option ? .isSelected : [])
                            }
                        }
                    }
                    Text("„Nur auf dem iPhone“ schickt nie ein Foto ins Internet. Apple Intelligence sieht das Foto, erkennt die Bestandteile und schätzt das Gewicht, die Nährwerte kommen aus der eingebauten Liste. Ohne Apple Intelligence erkennt Apples Bilderkennung das Essen gröber. Mit Claude geht das Foto mit deinem eigenen Schlüssel an Anthropic, das ist am genauesten.")
                        .font(Theme.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }

                if mode == .withInternet {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        SectionLabel("Analyse mit Internet")
                        Card {
                            VStack(alignment: .leading, spacing: Theme.Space.m) {
                                if store.hasAPIKey {
                                    Label("Schlüssel ist gespeichert", systemImage: "checkmark.seal.fill")
                                        .font(Theme.headline)
                                        .foregroundStyle(Theme.accent)
                                    Button("Schlüssel entfernen", role: .destructive) {
                                        Keychain.setAPIKey(nil)
                                        store.refreshKeyState()
                                    }
                                    .foregroundStyle(Theme.error)
                                } else {
                                    Text("Claude-API-Schlüssel")
                                        .font(Theme.headline)
                                    SecureField("sk-ant-…", text: $key)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .padding(Theme.Space.m)
                                        .background(Theme.surfaceSecondary,
                                                    in: RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
                                    if let keyProblem {
                                        Text(keyProblem)
                                            .font(Theme.footnote)
                                            .foregroundStyle(Theme.error)
                                    }
                                    Button("Schlüssel speichern") {
                                        guard ClaudeFoodRequest.isPlausibleAPIKey(trimmedKey) else {
                                            keyProblem = "Das sieht nicht wie ein Claude-API-Schlüssel aus. Er beginnt mit „sk-ant-“ und hat keine Leerzeichen."
                                            return
                                        }
                                        guard Keychain.setAPIKey(trimmedKey) else {
                                            keyProblem = "Der Schlüssel konnte nicht im Schlüsselbund gespeichert werden. Ist das iPhone entsperrt?"
                                            return
                                        }
                                        key = ""
                                        keyProblem = nil
                                        store.refreshKeyState()
                                    }
                                    .buttonStyle(PrimaryButtonStyle())
                                    .disabled(trimmedKey.isEmpty)
                                    Link("Schlüssel in der Claude Console erstellen",
                                         destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                                        .font(Theme.subhead)
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                        }
                        Text("VYORA schickt das Foto verkleinert direkt an die Claude-API von Anthropic und bekommt nur die Schätzung zurück. Der Schlüssel liegt im Schlüsselbund dieses iPhones. Kosten laufen über dein Anthropic-Konto, je Foto meist unter einem Cent bis wenige Cent.")
                            .font(Theme.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .padding(Theme.Space.l)
        }
        .vyoraScreen()
        .navigationTitle("Foto-Analyse")
        .navigationBarTitleDisplayMode(.inline)
    }
}
