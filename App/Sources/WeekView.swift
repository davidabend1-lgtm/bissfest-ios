import BissfestCore
import Charts
import SwiftUI

/// Die letzten 7 Tage: Energie gegen Ziel, Eiweiß-Treffer, Durchschnitt.
struct WeekView: View {
    @Environment(AppStore.self) private var store

    private struct Day: Identifiable {
        var id: Date { date }
        var date: Date
        var balance: DayBalance
    }

    private var days: [Day] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            let date = cal.date(byAdding: .day, value: -offset, to: today)!
            return store.balance(on: date).map { Day(date: date, balance: $0) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Deine Woche")
                        .font(Theme.serif(32))
                        .padding(.top, 12)
                    if let targets = store.targets {
                        energyChart(targets)
                        statsCard
                        proteinCard(targets)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func energyChart(_ targets: DailyTargets) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Energie pro Tag").font(.headline)
                Chart {
                    ForEach(days) { day in
                        BarMark(x: .value("Tag", day.date, unit: .day),
                                y: .value("kcal", day.balance.totals.kcal))
                            .foregroundStyle(day.balance.kcalProgress > 1.1 ? Theme.plum.gradient : Theme.tomato.gradient)
                            .cornerRadius(8)
                    }
                    RuleMark(y: .value("Ziel", targets.kcal))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                        .foregroundStyle(Theme.ink.opacity(0.5))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Ziel \(targets.kcal.kcalText)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.softText)
                        }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                    }
                }
                .frame(height: 200)
            }
        }
    }

    private var statsCard: some View {
        let logged = days.filter { $0.balance.totals.kcal > 0 }
        let avg = logged.isEmpty ? 0 : logged.reduce(0) { $0 + $1.balance.totals.kcal } / Double(logged.count)
        let score = logged.isEmpty ? 0 : logged.reduce(0) { $0 + $1.balance.score } / logged.count
        return HStack(spacing: 14) {
            stat("Ø Energie", "\(avg.kcalText)", "kcal", Theme.tomato)
            stat("Ø Balance", "\(score)", "von 100", Theme.basil)
            stat("Eingetragen", "\(logged.count)", "von 7 Tagen", Theme.plum)
        }
    }

    private func stat(_ title: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.softText)
            Text(value).font(Theme.number(24)).foregroundStyle(color)
            Text(unit).font(.caption2).foregroundStyle(Theme.softText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func proteinCard(_ targets: DailyTargets) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Eiweiß-Ziel erreicht").font(.headline)
                HStack(spacing: 8) {
                    ForEach(days) { day in
                        let p = day.balance.proteinProgress
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(Theme.track)
                                Circle().trim(from: 0, to: min(p, 1))
                                    .stroke(Theme.protein, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                if p >= 0.95 {
                                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Theme.protein)
                                }
                            }
                            .frame(width: 36, height: 36)
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Theme.softText)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Text("Ziel \(Int(targets.proteinG)) g, sinnvoller Bereich \(Int(targets.proteinRangeG.lowerBound))–\(Int(targets.proteinRangeG.upperBound)) g.")
                    .font(.caption)
                    .foregroundStyle(Theme.softText)
            }
        }
    }
}
