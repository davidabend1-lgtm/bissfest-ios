import XCTest
@testable import BissfestCore

final class TargetCalculatorTests: XCTestCase {
    func testMifflinStJeorMale() {
        // 10×80 + 6,25×180 − 5×30 + 5 = 1780
        let p = Profile(sex: .male, age: 30, heightCm: 180, weightKg: 80, activity: .low, lifestyle: .everyday, goal: .maintain)
        XCTAssertEqual(TargetCalculator.bmr(for: p), 1780, accuracy: 0.01)
    }

    func testMifflinStJeorFemale() {
        // 10×60 + 6,25×165 − 5×50 − 161 = 1220,25
        let p = Profile(sex: .female, age: 50, heightCm: 165, weightKg: 60, activity: .low, lifestyle: .everyday, goal: .maintain)
        XCTAssertEqual(TargetCalculator.bmr(for: p), 1220.25, accuracy: 0.01)
    }

    func testMaintainUsesPal() {
        let p = Profile(sex: .male, age: 30, heightCm: 180, weightKg: 80, activity: .moderate, lifestyle: .everyday, goal: .maintain)
        let t = TargetCalculator.targets(for: p)
        XCTAssertEqual(t.tdee, 1780 * 1.6, accuracy: 0.01)
        XCTAssertEqual(t.kcal, 2850) // 2848 gerundet auf 10
        XCTAssertEqual(t.proteinG, 64) // 0,8 × 80
        XCTAssertEqual(t.fatG, (2850 * 0.3 / 9).rounded())
        XCTAssertEqual(t.fiberG, 30)
    }

    func testMacrosAddUpToEnergy() {
        for lifestyle in Lifestyle.allCases {
            for goal in Goal.allCases {
                let p = Profile(sex: .female, age: 40, heightCm: 170, weightKg: 68, activity: .high, lifestyle: lifestyle, goal: goal)
                let t = TargetCalculator.targets(for: p)
                let fromMacros = t.proteinG * 4 + t.carbsG * 4 + t.fatG * 9
                XCTAssertEqual(fromMacros, t.kcal, accuracy: 15, "\(lifestyle) \(goal)")
                XCTAssertTrue(t.proteinRangeG.contains(t.proteinG), "\(lifestyle) \(goal)")
            }
        }
    }

    func testSeniorGetsMoreProteinAndGentlerDeficit() {
        let base = Profile(sex: .female, age: 72, heightCm: 162, weightKg: 70, activity: .low, lifestyle: .everyday, goal: .lose)
        var senior = base
        senior.lifestyle = .senior
        let everyday = TargetCalculator.targets(for: base)
        let s = TargetCalculator.targets(for: senior)
        XCTAssertGreaterThanOrEqual(s.proteinG, 70) // ≥ 1,0 g/kg
        XCTAssertGreaterThan(s.kcal, everyday.kcal - 0.1)
        XCTAssertLessThanOrEqual(s.tdee - s.kcal, 300 + 10)
    }

    func testStrengthProtein() {
        let p = Profile(sex: .male, age: 25, heightCm: 182, weightKg: 85, activity: .high, lifestyle: .strength, goal: .gain)
        let t = TargetCalculator.targets(for: p)
        XCTAssertEqual(t.proteinG, (1.8 * 85).rounded())
        XCTAssertGreaterThan(t.kcal, t.tdee)
        XCTAssertLessThanOrEqual(t.kcal - t.tdee, 300 + 10)
    }

    func testDeficitCappedAt500() {
        let p = Profile(sex: .male, age: 30, heightCm: 195, weightKg: 110, activity: .veryHigh, lifestyle: .everyday, goal: .lose)
        let t = TargetCalculator.targets(for: p)
        XCTAssertEqual(t.tdee - t.kcal, 500, accuracy: 10)
    }

    func testNeverBelowFloor() {
        let p = Profile(sex: .female, age: 80, heightCm: 150, weightKg: 45, activity: .low, lifestyle: .everyday, goal: .lose)
        let t = TargetCalculator.targets(for: p)
        XCTAssertGreaterThanOrEqual(t.kcal, 1200)
    }

    func testUnderweightDoesNotLose() {
        let p = Profile(sex: .female, age: 30, heightCm: 170, weightKg: 50, activity: .moderate, lifestyle: .everyday, goal: .lose)
        let t = TargetCalculator.targets(for: p)
        XCTAssertEqual(t.kcal, (t.tdee / 10).rounded() * 10)
        XCTAssertFalse(t.warnings.isEmpty)
    }

    func testObesityUsesReferenceWeightForProtein() {
        // 180 cm, 130 kg → BMI 40, Referenzgewicht 25 × 1,8² = 81 kg
        let p = Profile(sex: .male, age: 45, heightCm: 180, weightKg: 130, activity: .low, lifestyle: .everyday, goal: .lose)
        let t = TargetCalculator.targets(for: p)
        XCTAssertEqual(t.proteinG, (1.2 * 81).rounded())
    }

    func testMinorWarning() {
        let p = Profile(sex: .male, age: 16, heightCm: 175, weightKg: 62, activity: .high, lifestyle: .strength, goal: .maintain)
        XCTAssertFalse(TargetCalculator.targets(for: p).warnings.isEmpty)
    }

    func testSeniorSuggestion() {
        XCTAssertEqual(Lifestyle.suggested(forAge: 64), .everyday)
        XCTAssertEqual(Lifestyle.suggested(forAge: 65), .senior)
    }

    func testExplanationMentionsFormula() {
        let t = TargetCalculator.targets(for: .example)
        XCTAssertTrue(t.explanation.first?.contains("Mifflin-St Jeor") ?? false)
        XCTAssertGreaterThanOrEqual(t.explanation.count, 6)
    }
}
