import XCTest
@testable import Domain

final class YearEndReminderPlannerTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    func plan(_ configure: (inout TaxProfile) -> Void = { _ in }) -> SpendingPlan {
        var p = TaxProfile()
        p.salary = 50_000_000
        configure(&p)
        return EstimateSpendingPlanUseCase().execute(profile: p, rules: .year2026)
    }

    func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    func testThreeRemindersBeforeDecember() throws {
        let reminders = YearEndReminderPlanner.reminders(plan: plan(), taxYear: 2026, now: date(11, 15), calendar: calendar)
        XCTAssertEqual(reminders.map(\.date.day), [1, 20, 29])
        XCTAssertEqual(reminders.first?.title, "올해 공제 마감까지 30일 남았어요")
        // 연금저축·IRP 900만원 → 1,485,000원 (shown as 148만원) is the biggest single item at 5천만원.
        let body = try XCTUnwrap(reminders.first?.body)
        XCTAssertTrue(body.hasPrefix("연금저축·IRP에 900만원 더 넣으면 148만원 돌려받아요."), body)
    }

    func testPastDaysAreSkipped() {
        let reminders = YearEndReminderPlanner.reminders(plan: plan(), taxYear: 2026, now: date(12, 21), calendar: calendar)
        XCTAssertEqual(reminders.map(\.id), ["yearEnd.2026-12-29"])
    }

    func testFilledPensionMovesToNextItem() throws {
        let reminders = YearEndReminderPlanner.reminders(
            plan: plan { $0.pensionSavings = 6_000_000; $0.irp = 3_000_000 },
            taxYear: 2026, now: date(11, 15), calendar: calendar
        )
        XCTAssertFalse(try XCTUnwrap(reminders.first?.body).hasPrefix("연금저축"))
    }

    func testNoSalaryNoReminders() {
        let empty = EstimateSpendingPlanUseCase().execute(profile: TaxProfile(), rules: .year2026)
        XCTAssertTrue(YearEndReminderPlanner.reminders(plan: empty, taxYear: 2026, now: date(11, 15), calendar: calendar).isEmpty)
    }

    func testNoCardExtraBeforeBaseCardIsFull() {
        let p = plan()
        XCTAssertTrue(p.guides.contains { $0.kind == .card && $0.remainingSpend > 0 })
        let reminders = YearEndReminderPlanner.reminders(plan: p, taxYear: 2026, now: date(11, 15), calendar: calendar)
        XCTAssertFalse(reminders.contains { $0.body.contains("전통시장") })
    }

    func testNoRemindersWhenNothingLeftToSave() {
        var p = TaxProfile()
        p.salary = 14_000_000
        let lowPlan = EstimateSpendingPlanUseCase().execute(profile: p, rules: .year2026)
        if lowPlan.combinedRemainingSaving < 10_000 {
            XCTAssertTrue(YearEndReminderPlanner.reminders(plan: lowPlan, taxYear: 2026, now: date(11, 15), calendar: calendar).isEmpty)
        }
    }
}
