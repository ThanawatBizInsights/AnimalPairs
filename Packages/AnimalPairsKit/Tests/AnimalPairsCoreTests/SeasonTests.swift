import AnimalPairsCore
import XCTest

final class SeasonTests: XCTestCase {
    private let season = ChristmasSeason.standard
    private let bangkok = TimeZone(identifier: "Asia/Bangkok")!

    /// A wall-clock time in Bangkok.
    private func bkk(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
        var c = DateComponents()
        (c.year, c.month, c.day, c.hour, c.minute, c.second) = (y, m, d, h, min, s)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = bangkok
        return calendar.date(from: c)!
    }

    func testTheWindowIsFirstOfDecemberToSixthOfJanuaryInBangkok() {
        XCTAssertEqual(season.start, MonthDay(month: 12, day: 1))
        XCTAssertEqual(season.end, MonthDay(month: 1, day: 6))
        XCTAssertEqual(season.timeZone.identifier, "Asia/Bangkok")
        XCTAssertFalse(season.contains(bkk(2026, 11, 30, 23, 59, 59)))
        XCTAssertTrue(season.contains(bkk(2026, 12, 1, 0, 0, 0)))
        XCTAssertTrue(season.contains(bkk(2026, 12, 25)))
        XCTAssertTrue(season.contains(bkk(2026, 12, 31, 23, 59, 59)), "New Year's Eve")
        XCTAssertTrue(season.contains(bkk(2027, 1, 1, 0, 0, 0)), "over the year boundary")
        XCTAssertTrue(season.contains(bkk(2027, 1, 6, 23, 59, 59)))
        XCTAssertFalse(season.contains(bkk(2027, 1, 7, 0, 0, 0)))
        XCTAssertFalse(season.contains(bkk(2027, 6, 15)))
        XCTAssertTrue(season.contains(bkk(2027, 12, 1, 0, 0, 1)), "comes back every year, no rebuild")
        XCTAssertTrue(season.contains(bkk(2028, 1, 6)), "leap years too")
    }

    func testBangkokMidnightDecidesWhereverTheDeviceIs() {
        // 30 Nov 17:30 UTC is already 1 Dec 00:30 in Bangkok (UTC+7).
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let date = utc.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 17, minute: 30))!
        XCTAssertTrue(season.contains(date))
        // 6 Jan 17:30 UTC is 7 Jan 00:30 in Bangkok: the season is over.
        let after = utc.date(from: DateComponents(year: 2027, month: 1, day: 6, hour: 17, minute: 30))!
        XCTAssertFalse(season.contains(after))
    }

    func testNextChangeIsTheNextBangkokMidnightBoundary() {
        XCTAssertEqual(season.nextChange(after: bkk(2026, 10, 3)), bkk(2026, 12, 1, 0, 0, 0))
        XCTAssertEqual(season.nextChange(after: bkk(2026, 12, 10)), bkk(2027, 1, 7, 0, 0, 0))
        XCTAssertEqual(season.nextChange(after: bkk(2026, 12, 31, 23, 59)), bkk(2027, 1, 7, 0, 0, 0))
        XCTAssertEqual(season.nextChange(after: bkk(2027, 1, 7, 0, 0, 0)), bkk(2027, 12, 1, 0, 0, 0))
    }

    func testPreferenceAutomaticFollowsTheSeasonAndManualChoicesStick() {
        let december = bkk(2026, 12, 10), june = bkk(2027, 6, 1)
        XCTAssertEqual(ThemeResolver.theme(preference: .automatic, date: december), .christmas)
        XCTAssertEqual(ThemeResolver.theme(preference: .automatic, date: june), .classic)
        XCTAssertEqual(ThemeResolver.theme(preference: .classic, date: december), .classic, "Normal chosen in December")
        XCTAssertEqual(ThemeResolver.theme(preference: .christmas, date: june), .christmas, "Christmas chosen in June")
        XCTAssertEqual(ThemeResolver.theme(preference: .christmas, date: december, christmasAvailable: false), .classic,
                       "AP_CHRISTMAS_LOOK = NO always shows Normal")
        XCTAssertEqual(ThemePreference(manual: .christmas), .christmas)
        XCTAssertEqual(ThemePreference(manual: .classic), .classic)
    }

    func testASeasonInsideOneYearAlsoWorks() {
        let summer = ChristmasSeason(start: MonthDay(month: 7, day: 1), end: MonthDay(month: 7, day: 31), timeZone: bangkok)
        XCTAssertTrue(summer.contains(bkk(2027, 7, 15)))
        XCTAssertFalse(summer.contains(bkk(2027, 8, 1)))
        XCTAssertFalse(summer.contains(bkk(2027, 6, 30)))
    }
}
