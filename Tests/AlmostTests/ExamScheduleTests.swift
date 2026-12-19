import CoreText
import XCTest

final class ExamScheduleTests: XCTestCase {
  func testTargetInTehran() {
    XCTAssertEqual(ISO8601DateFormatter().string(from: ExamSchedule.planningDate), "2027-06-22T04:30:00Z")
    XCTAssertEqual(CountdownSettings().target, ExamSchedule.planningDate)
    XCTAssertTrue(ExamSchedule.allowedDates.contains(ExamSchedule.planningDate))
    XCTAssertFalse(ExamSchedule.allowedDates.contains(ExamSchedule.date(year: 1407, month: 1, day: 1)))
  }

  func testDisplayAtBoundaries() {
    let target = ExamSchedule.planningDate
    let cases: [(TimeInterval, [String])] = [
      (-4, ["0","00","00"]), (0, ["0","00","00"]), (0.25, ["0","00","01"]),
      (60, ["0","00","01"]), (61, ["0","00","02"]),
      (3540, ["0","00","59"]), (3600, ["0","01","00"]),
      (86340, ["0","23","59"]), (86400, ["1","00","00"]),
      (186 * 86400 + 8 * 3600 + 2 * 60, ["186","08","02"])
    ]
    for (delta, text) in cases {
      XCTAssertEqual(ExamSchedule.remainingTime(until: target, from: target.addingTimeInterval(-delta)).values, text)
    }
  }

  func testNextRefreshAlignsWithTarget() {
    let t = ExamSchedule.planningDate
    XCTAssertEqual(ExamSchedule.nextMinute(after: t.addingTimeInterval(-4.2)), t)
    XCTAssertEqual(ExamSchedule.nextMinute(after: t), t.addingTimeInterval(60))
  }

  func testPaletteNeverRepeatsAndSettingsRoundTrip() throws {
    var settings = CountdownSettings()
    settings.target = ExamSchedule.date(year: 1406, month: 5, day: 19, hour: 7, minute: 45)
    for _ in 0..<100 {
      let before = settings.palette
      settings.randomize()
      XCTAssertNotEqual(before, settings.palette)
      XCTAssertTrue(CountdownPalette.all.indices.contains(settings.palette))
    }
    let data = try JSONEncoder().encode(settings)
    XCTAssertEqual(try JSONDecoder().decode(CountdownSettings.self, from: data), settings)
  }

  func testRoundedAlloIsLoaded() throws {
    let font = Allo.font(size: 200)
    XCTAssertTrue((CTFontCopyPostScriptName(font) as String).contains("Allo"))
    let axes = try XCTUnwrap(CTFontCopyVariation(font) as? [NSNumber: NSNumber])
    XCTAssertEqual(axes[0x524F4E44], 100)
    XCTAssertEqual(axes[0x77676874], 900)
    XCTAssertEqual(Allo.shapes.count, 10)
    for path in Allo.shapes {
      XCTAssertEqual(path.boundingRect.height, 1, accuracy: 0.01)
      XCTAssertEqual(path.boundingRect.width, 1, accuracy: 0.01)
    }
  }
}

extension ExamScheduleTests {
  func testUpgradeAndMultipleEvents() throws {
    struct Legacy: Codable { let target: Date; let palette: Int }
    let old = Legacy(target: ExamSchedule.date(year: 1406, month: 7, day: 2), palette: 3)
    var library = try CountdownLibrary.decode(JSONEncoder().encode(old))
    XCTAssertEqual(library.event(nil).target, old.target)
    XCTAssertEqual(library.event(nil).palette, 3)
    XCTAssertEqual(library.language, .persian)
    let extra = CountdownSettings.new()
    library.events.append(extra)
    library.language = .english
    XCTAssertEqual(library.grouped(first: extra.id).map(\.id), [extra.id, "konkur"])
    XCTAssertEqual(library.event("deleted").id, "konkur")
    XCTAssertEqual(try CountdownLibrary.decode(JSONEncoder().encode(library)), library)
  }

  func testScheduleYearAndSection() throws {
    let html = """
    <h3 id="applications">2027 Application Deadlines</h3><ul>
    <li><strong>Spring 2027:</strong> Monday, February 15</li>
    <li><strong>Winter 2028:</strong> Monday, November 8</li></ul>
    <ul><li><strong>Winter 2027:</strong> Wednesday, March 24</li></ul>
    """
    let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-03-01T00:00:00Z"))
    let matches = DeadlineSearch.yc(html, now: now)
    XCTAssertEqual(matches.map(\.name), ["YC Winter 2028"])
    XCTAssertEqual(ISO8601DateFormatter().string(from: try XCTUnwrap(matches.first?.day)), "2027-11-08T17:00:00Z")
    XCTAssertTrue(DeadlineSearch.yc("no schedule", now: now).isEmpty)
  }

  func testRankingUsesDatesInSources() throws {
    let pages = [DeadlineSearch.Page(title: "Example", extract: "Held July 14 to 30, 2028. Founded 1 May 1986.", pageid: 42, index: 1)]
    let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-01T01:00:00Z"))
    let results = DeadlineSearch.ranked(pages, for: "example", now: now)
    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(results.first?.source.absoluteString, "https://en.wikipedia.org/?curid=42")
    XCTAssertEqual(Language.english.unit(0, "1"), "day")
    XCTAssertEqual(Language.persian.unit(0, "2"), "روز")
  }
}
