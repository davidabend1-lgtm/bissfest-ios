import AVFoundation
import SwiftUI
import VyoraCore

/// Scan: Foto aufnehmen, aus der Mediathek wählen oder ohne Foto suchen.
/// Kamera-Zugriff wird erst hier und mit Erklärung angefragt.
struct ScanView: View {
    @Environment(AppStore.self) private var store
    var onCapture: (CaptureSource) -> Void

    @State private var cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var showManual = false
    @State private var showRepeat = false
    @State private var showPermissionInfo = false
    @State private var packageSource: PackageSource?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    Text("Scan")
                        .font(Theme.largeTitle)
                        .padding(.top, Theme.Space.l)
                        .accessibilityAddTraits(.isHeader)

                    if !store.hasAPIKey && AnalysisMode.current == .withInternet && !store.isDemo {
                        NavigationLink {
                            AnalysisSettingsView()
                        } label: {
                            HStack(alignment: .top, spacing: Theme.Space.m) {
                                Image(systemName: "key.fill")
                                    .foregroundStyle(Theme.warning)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Genaue Erkennung einrichten")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Theme.textPrimary)
                                    Text("Ohne Claude-Schlüssel erkennt das iPhone Essen nur grob und verwechselt manches. Mit Schlüssel analysiert VYORA jedes Foto genau.")
                                        .font(.footnote)
                                        .foregroundStyle(Theme.textSecondary)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Theme.textSecondary)
                                    .accessibilityHidden(true)
                            }
                            .padding(Theme.Space.l)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if cameraStatus == .denied || cameraStatus == .restricted {
                        deniedCard
                    } else {
                        guidance
                    }

                    VStack(spacing: Theme.Space.s) {
                        if CameraPicker.isAvailable && cameraStatus != .denied && cameraStatus != .restricted {
                            Button {
                                startCamera()
                            } label: {
                                Label("Foto aufnehmen", systemImage: "camera")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        Button {
                            onCapture(.library)
                        } label: {
                            Label("Foto aus der Mediathek", systemImage: "photo.on.rectangle")
                        }
                        .buttonStyle(cameraStatus == .denied || !CameraPicker.isAvailable
                                     ? AnyButtonStyle(PrimaryButtonStyle()) : AnyButtonStyle(SecondaryButtonStyle()))
                        Button {
                            showManual = true
                        } label: {
                            Label("Ohne Foto: Lebensmittel suchen", systemImage: "magnifyingglass")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button {
                            let canUseCamera = CameraPicker.isAvailable && cameraStatus != .denied && cameraStatus != .restricted
                            packageSource = canUseCamera ? .camera : .library
                        } label: {
                            Label("Packung: Nährwerttabelle lesen", systemImage: "barcode.viewfinder")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        if !store.meals.isEmpty {
                            Button {
                                showRepeat = true
                            } label: {
                                Label("Frühere Mahlzeit wiederholen", systemImage: "arrow.counterclockwise")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }

                    Text(CaptureSettings.autoSave
                         ? "Werte aus Fotos sind Schätzungen, auch das Gewicht. Erkannte Mahlzeiten werden automatisch gespeichert; korrigieren kannst du jederzeit."
                         : "Werte aus Fotos sind Schätzungen. Du prüfst jede Mahlzeit, bevor sie gespeichert wird.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, Theme.Space.xl)
                .padding(.bottom, Theme.Space.section)
            }
            .vyoraScreen()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showManual) { ManualAddView() }
            .sheet(isPresented: $showRepeat) { RepeatMealSheet() }
            .sheet(isPresented: $showPermissionInfo) { permissionSheet }
            .fullScreenCover(item: $packageSource) { source in
                PackageScanView(source: source)
                    .onDisappear { cameraStatus = AVCaptureDevice.authorizationStatus(for: .video) }
            }
            .onAppear { cameraStatus = AVCaptureDevice.authorizationStatus(for: .video) }
        }
    }

    private var guidance: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.surface)
            Circle().fill(Theme.surfaceSecondary).frame(width: 200, height: 200)
            Circle().fill(Theme.background.opacity(0.35)).frame(width: 150, height: 150)
            ViewfinderCorners()
                .stroke(Theme.pearl, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .padding(28)
            VStack {
                Spacer()
                Text("Ganzen Teller ins Bild, gutes Licht")
                    .font(.subheadline.weight(.medium))
                    .padding(.bottom, 18)
            }
        }
        .frame(height: 320)
        .accessibilityElement()
        .accessibilityLabel("Tipp: Halte den ganzen Teller ins Bild und sorge für gutes Licht.")
    }

    private var deniedCard: some View {
        Card(padding: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text("Ohne Kamera weiter").font(Theme.title)
                Text("Kein Problem. Wähle ein Foto aus der Mediathek oder suche Lebensmittel. Die Kamera kannst du jederzeit in den iOS-Einstellungen erlauben.")
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("iOS-Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            }
        }
    }

    private var permissionSheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Image(systemName: "camera")
                .font(.title)
                .foregroundStyle(Theme.accent)
                .frame(width: 64, height: 64)
                .background(Theme.surface, in: Circle())
                .accessibilityHidden(true)
            Text("Kamera für Mahlzeitenfotos").font(Theme.title)
            Text("VYORA nutzt die Kamera nur, wenn du eine Mahlzeit fotografierst. Das Foto wird für die Schätzung analysiert und bleibt auf deinem iPhone.")
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Weiter") {
                showPermissionInfo = false
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    Task { @MainActor in
                        cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
                        if granted { onCapture(.camera) }
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Jetzt nicht") { showPermissionInfo = false }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(Theme.Space.xxl)
        .vyoraScreen()
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.background)
    }

    private func startCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined: showPermissionInfo = true
        case .authorized: onCapture(.camera)
        default: cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        }
    }
}

/// Vier Ecken eines Suchers.
struct ViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let l: CGFloat = 28
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + l)); p.addLine(to: CGPoint(x: rect.minX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        p.move(to: CGPoint(x: rect.minX + l, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        return p
    }
}

/// Typ-gelöschter Button-Stil, um zwischen Haupt- und Zweitaktion zu wechseln.
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        make = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
