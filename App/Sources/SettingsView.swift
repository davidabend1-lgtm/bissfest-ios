import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var confirmDelete = false
    @State private var mode = AnalysisMode.current

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if store.hasAPIKey {
                        Label("Schlüssel ist gespeichert", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Theme.basil)
                        Button("Schlüssel entfernen", role: .destructive) {
                            Keychain.setAPIKey(nil)
                            store.refreshKeyState()
                        }
                    } else {
                        SecureField("sk-ant-…", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Speichern") {
                            Keychain.setAPIKey(key.trimmingCharacters(in: .whitespacesAndNewlines))
                            key = ""
                            store.refreshKeyState()
                        }
                        .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                        Link("Schlüssel in der Claude Console erstellen",
                             destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                    }
                } header: {
                    Text("Foto-Analyse (Claude-API)")
                } footer: {
                    Text("Bissfest schickt jedes Foto verkleinert direkt an die Claude-API von Anthropic und bekommt nur die Nährwert-Schätzung zurück. Der Schlüssel liegt im Schlüsselbund dieses iPhones. Kosten laufen über dein Anthropic-Konto, je Foto meist unter einem Cent bis wenige Cent.")
                }

                Section {
                    Picker("Analyse", selection: $mode) {
                        ForEach(AnalysisMode.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .onChange(of: mode) { _, new in AnalysisMode.current = new }
                } header: {
                    Text("Foto-Analyse ohne Internet")
                } footer: {
                    Text("Ohne Internet erkennt Apples Bilderkennung auf dem iPhone, was auf dem Teller ist, und Bissfest nimmt übliche Portionen aus der eingebauten Liste. Das ist gröber als die Analyse mit Internet. Im Modus „Genau mit Internet“ werden solche Fotos später automatisch genauer geschätzt. „Nur auf dem iPhone“ schickt nie ein Foto ins Internet.")
                }

                Section("Datenschutz") {
                    Label("Kein Konto, keine Werbung, keine Analyse-Tools", systemImage: "hand.raised.fill")
                    Label("Mahlzeiten und Fotos bleiben auf diesem iPhone", systemImage: "iphone")
                    Button("Alle Daten löschen", role: .destructive) { confirmDelete = true }
                }

                Section {
                    Text("Bissfest schätzt. Fotos zeigen nicht alles (Öl, Zucker, Füllungen). Für Diabetes, Nierenerkrankungen, Schwangerschaft, Essstörungen oder Kinder bitte Vorgaben mit Ärztin, Arzt oder Ernährungsfachkraft absprechen.")
                        .font(.footnote)
                } header: {
                    Text("Wichtig")
                }
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
            .confirmationDialog("Alle Mahlzeiten, Fotos und das Profil löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Alles löschen", role: .destructive) {
                    store.deleteAll()
                    dismiss()
                }
            }
        }
    }
}
