import SwiftUI
import UIKit
import VyoraCore

/// VYORA-Designsystem: Farben, Schrift, Abstände und Bausteine an einem Ort.
///
/// Dunkel, ruhig, präzise. Vital Green ist der einzige Akzent und steht für Fortschritt.
/// Status nie nur über Farbe: immer mit Text oder Symbol. Version 1 ist bewusst nur dunkel.
enum Theme {
    // MARK: Farb-Tokens (Handoff „Brand & Design System“)
    static let obsidian = Color(hex: 0x0B0D0C)
    static let forest = Color(hex: 0x19221C)
    static let forestLight = Color(hex: 0x26342B)
    static let vitalGreen = Color(hex: 0xB5E48C)
    static let pearl = Color(hex: 0xE9EEE9)
    static let muted = Color(hex: 0xA7B2AA)
    static let divider = Color(hex: 0x303A33)
    static let warning = Color(hex: 0xE9B86A)
    static let error = Color(hex: 0xE17C78)
    /// Ergänzt: geplante Werte im Tagesring.
    static let planned = Color(hex: 0x5E7D63)

    // MARK: Semantische Tokens
    static let background = obsidian
    static let surface = forest
    static let surfaceSecondary = forestLight
    static let textPrimary = pearl
    static let textSecondary = muted
    static let accent = vitalGreen
    static let onAccent = obsidian

    // MARK: Abstände (4-pt-Raster) und Radien
    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let section: CGFloat = 32
    }

    enum Radius {
        static let segment: CGFloat = 9
        static let button: CGFloat = 14
        static let primary: CGFloat = 16
        static let card: CGFloat = 20
        static let sheet: CGFloat = 24
    }

    // MARK: Schrift (SF Pro, Dynamic Type über Text-Styles)
    static let largeTitle = Font.largeTitle.weight(.bold)
    static let title = Font.title2.weight(.bold)
    static let headline = Font.headline
    static let body = Font.body
    static let subhead = Font.subheadline
    static let footnote = Font.footnote
    static let caption = Font.caption

    /// Große Werte: SF Pro Display über den Text-Style, mit tabellarischen Ziffern.
    static func value(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .default).weight(.bold).monospacedDigit()
    }

    static func color(for confidence: Confidence) -> Color {
        switch confidence {
        case .high: vitalGreen
        case .medium: muted
        case .low: warning
        }
    }

    static func symbol(for confidence: Confidence) -> String {
        switch confidence {
        case .high: "checkmark.circle.fill"
        case .medium: "circle.dashed"
        case .low: "exclamationmark.triangle.fill"
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Bausteine

/// Ruhige Karte ohne Schatten: Tiefe nur über Flächenstufen.
struct Card<Content: View>: View {
    var padding: CGFloat = Theme.Space.l
    var background: Color = Theme.surface
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

/// Kleine Überschrift in Großbuchstaben.
struct SectionLabel: View {
    var text: String
    var color: Color = Theme.textSecondary

    init(_ text: String, color: Color = Theme.textSecondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(color)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Tagesring: gegessen (Vital Green) und geplant (gedämpft). Mit Textbeschreibung für VoiceOver.
struct ProgressRing: View {
    var progress: Double
    var planned: Double = 0
    var lineWidth: CGFloat = 12
    var accessibilityText: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = min(max(progress, 0), 1)
        let q = min(max(planned, 0), 1 - p)
        ZStack {
            Circle().stroke(Theme.surfaceSecondary, lineWidth: lineWidth)
            Circle()
                .trim(from: p, to: p + q)
                .stroke(Theme.planned, style: StrokeStyle(lineWidth: lineWidth))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: 0, to: p)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: progress)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }
}

/// Nährstoff: Name, Wert von Richtwert, Balken.
struct NutrientBar: View {
    var title: String
    var value: Double
    var target: Double
    var unit: String = "g"
    var note: String?

    private var progress: Double { target > 0 ? min(value / target, 1) : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                Text("≈ \(Format.amount(value, unit: unit))")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                Text("/ \(Format.amount(target, unit: unit, approx: false))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceSecondary)
                    Capsule().fill(Theme.accent).frame(width: max(progress > 0 ? 6 : 0, geo.size.width * progress))
                }
            }
            .frame(height: 8)
            if let note {
                Text(note).font(.caption).foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): etwa \(Format.amount(value, unit: unit)) von \(Format.amount(target, unit: unit, approx: false))")
    }
}

/// Sicherheit einer Schätzung: Symbol + Text, nie nur Farbe.
struct ConfidenceBadge: View {
    var confidence: Confidence

    var body: some View {
        Label(confidence.label, systemImage: Theme.symbol(for: confidence))
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.color(for: confidence))
            .labelStyle(.titleAndIcon)
    }
}

/// Herkunft eines Werts (geschätzt, Datenbank, Rezept).
struct SourceBadge: View {
    var source: ValueSource

    var body: some View {
        Text(source.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .foregroundStyle(source.isEstimate ? Theme.warning : Theme.textSecondary)
            .accessibilityLabel("Quelle: \(source.label)")
    }
}

/// Auswahl-Chip mit Häkchen, wenn ausgewählt.
struct Chip: View {
    var title: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(selected ? Theme.accent : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(selected ? Theme.accent : Theme.divider, lineWidth: 1))
            .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Chips, die umbrechen.
struct ChipFlow<Item: Hashable>: View {
    var items: [Item]
    var title: (Item) -> String
    var isSelected: (Item) -> Bool
    var onTap: (Item) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Chip(title: title(item), selected: isSelected(item)) { onTap(item) }
            }
        }
    }
}

/// Einfaches Umbruch-Layout für Chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Hauptaktion: Vital Green, dunkle Schrift.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.accent.opacity(isEnabled ? 1 : 0.4),
                        in: RoundedRectangle(cornerRadius: Theme.Radius.primary, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Zweitaktion: Forest Light.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.surfaceSecondary, in: RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Runder Symbol-Knopf (44 pt).
struct IconCircleButton: View {
    var systemImage: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: Circle())
                .foregroundStyle(Theme.textPrimary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// VYORA-Zeichen: V aus Strich und Blatt, im offenen Fortschrittsbogen.
struct VyoraMark: View {
    var size: CGFloat = 96
    var showArc = true

    var body: some View {
        Canvas { ctx, canvasSize in
            let s = canvasSize.width / 64
            if showArc {
                var track = Path()
                track.addEllipse(in: CGRect(x: 5 * s, y: 5 * s, width: 54 * s, height: 54 * s))
                ctx.stroke(track, with: .color(Theme.surfaceSecondary), lineWidth: 3.5 * s)
                var arc = Path()
                arc.addArc(center: CGPoint(x: 32 * s, y: 32 * s), radius: 27 * s,
                           startAngle: .degrees(135), endAngle: .degrees(45), clockwise: false)
                ctx.stroke(arc, with: .color(Theme.accent.opacity(0.45)),
                           style: StrokeStyle(lineWidth: 3.5 * s, lineCap: .round))
            }
            var stem = Path()
            stem.move(to: CGPoint(x: 19 * s, y: 21 * s))
            stem.addLine(to: CGPoint(x: 31 * s, y: 45 * s))
            ctx.stroke(stem, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 5 * s, lineCap: .round))
            var leaf = Path()
            leaf.move(to: CGPoint(x: 31 * s, y: 45 * s))
            leaf.addCurve(to: CGPoint(x: 46 * s, y: 18 * s), control1: CGPoint(x: 31 * s, y: 31 * s),
                          control2: CGPoint(x: 36 * s, y: 22 * s))
            leaf.addCurve(to: CGPoint(x: 31 * s, y: 45 * s), control1: CGPoint(x: 47 * s, y: 31 * s),
                          control2: CGPoint(x: 41 * s, y: 41 * s))
            ctx.fill(leaf, with: .color(Theme.accent))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Zahlen ehrlich runden: kcal auf 10, Gramm auf 1, mit „≈“ für Schätzungen.
enum Format {
    static let locale = Locale(identifier: "de_DE")

    static func kcal(_ value: Double) -> String {
        Int((value / 10).rounded() * 10).formatted(.number.locale(locale))
    }

    static func amount(_ value: Double, unit: String, approx: Bool = true) -> String {
        if unit == "kcal" { return "\(kcal(value)) kcal" }
        return "\(Int(value.rounded()).formatted(.number.locale(locale))) \(unit)"
    }

    static func grams(_ value: Double) -> String { "\(Int(value.rounded())) g" }
}

extension View {
    /// Standard-Hintergrund für Bildschirme.
    func vyoraScreen() -> some View {
        background(Theme.background.ignoresSafeArea())
            .foregroundStyle(Theme.textPrimary)
    }
}
