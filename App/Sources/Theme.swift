import BissfestCore
import SwiftUI
import UIKit

/// Farben, Schriften und Bausteine von Bissfest an einem Ort.
///
/// Idee: warmes "Küchenpapier" statt kaltem Fitness-Grau, Tomate als Akzent,
/// große runde Zahlen, Überschriften in Serifenschrift wie in einem Kochbuch.
enum Theme {
    static let tomato = Color(light: 0xFF5A36, dark: 0xFF6B4A)
    static let saffron = Color(light: 0xFFAE1F, dark: 0xFFBE45)
    static let basil = Color(light: 0x1F9D5B, dark: 0x3CCB7F)
    static let plum = Color(light: 0x7353E8, dark: 0x9B82FF)
    static let teal = Color(light: 0x0E9893, dark: 0x2CC3BD)
    static let ink = Color(light: 0x1D1A24, dark: 0xF4EFE8)

    static let paper = Color(light: 0xFAF5EC, dark: 0x121016)
    static let card = Color(light: 0xFFFFFF, dark: 0x1E1B25)
    static let track = Color(light: 0xEFE7DA, dark: 0x2C2834)
    static let softText = Color(light: 0x6E6577, dark: 0xA79FB0)

    static let protein = basil
    static let carbs = saffron
    static let fat = plum
    static let fiber = teal

    static let energyGradient = AngularGradient(
        colors: [saffron, tomato, Color(light: 0xE0306A, dark: 0xFF4F87), saffron],
        center: .center)

    static let heroGradient = LinearGradient(
        colors: [tomato, Color(light: 0xE0306A, dark: 0xD93A73)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func number(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static func color(for confidence: Confidence) -> Color {
        switch confidence {
        case .high: basil
        case .medium: saffron
        case .low: tomato
        }
    }
}

extension Color {
    /// Farbe mit eigenem Wert für hellen und dunklen Modus (Hex 0xRRGGBB).
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                           green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255,
                           alpha: 1)
        })
    }
}

/// Weiße bzw. dunkle Karte mit weichem Schatten.
struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: Color.black.opacity(0.05), radius: 14, y: 6)
    }
}

/// Ring mit Fortschritt; über 100 % läuft eine zweite Runde in Pflaume darüber.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 22
    var gradient: AngularGradient = Theme.energyGradient

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if progress > 1 {
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(Theme.plum.opacity(0.85), style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .animation(.spring(duration: 0.8), value: progress)
    }
}

/// Balken für einen Nährstoff: Name, Gramm von Ziel, Füllstand.
struct MacroBar: View {
    var title: String
    var value: Double
    var target: Double
    var color: Color

    private var progress: Double { target > 0 ? value / target : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.softText)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(Int(value.rounded()))")
                    .font(Theme.number(20))
                Text("/\(Int(target.rounded())) g")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.softText)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(color)
                        .frame(width: max(6, geo.size.width * min(progress, 1)))
                }
            }
            .frame(height: 7)
            .animation(.spring(duration: 0.6), value: progress)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(Int(value.rounded())) von \(Int(target.rounded())) Gramm")
    }
}

/// Kleines Etikett "sicher / ungefähr / grob geschätzt".
struct ConfidenceBadge: View {
    var confidence: Confidence

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(Theme.color(for: confidence)).frame(width: 7, height: 7)
            Text(confidence.label)
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Theme.color(for: confidence).opacity(0.14), in: Capsule())
        .foregroundStyle(Theme.color(for: confidence))
    }
}

/// Großer Knopf im Tomaten-Verlauf.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(Theme.heroGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

extension Double {
    /// 1234 → "1.234"
    var kcalText: String {
        Int(self.rounded()).formatted(.number.locale(Locale(identifier: "de_DE")))
    }
}
