import Foundation
import Security

struct RemainingTime: Equatable {
  let days: Int
  let hours: Int
  let minutes: Int

  var values: [String] {
    [String(days), String(format: "%02d", hours), String(format: "%02d", minutes)]
  }

  var spoken: String {
    "\(days) روز، \(hours) ساعت و \(minutes) دقیقه"
  }
}

enum ExamSchedule {
  static let timeZone = TimeZone(identifier: "Asia/Tehran")!
  static let calendar: Calendar = {
    var calendar = Calendar(identifier: .persian)
    calendar.timeZone = timeZone
    return calendar
  }()

  static func date(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
  }

  // Dena's editable planning target, independent of the official exam schedule.
  static let planningDate = date(year: 1406, month: 4, day: 1, hour: 8)
  static let allowedDates = date(year: 1406, month: 1, day: 1)...date(year: 1407, month: 1, day: 1).addingTimeInterval(-60)

  static func remainingTime(until target: Date, from now: Date) -> RemainingTime {
    // At 07:59:59 there is still one displayed minute left until 08:00.
    let total = max(0, Int(ceil(target.timeIntervalSince(now) / 60)))
    return RemainingTime(days: total / 1440, hours: total / 60 % 24, minutes: total % 60)
  }

  static func nextMinute(after date: Date) -> Date {
    calendar.dateInterval(of: .minute, for: date)!.end
  }

  static func description(of date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "fa_IR")
    f.calendar = calendar
    f.timeZone = timeZone
    f.dateFormat = "d MMMM yyyy، ساعت HH:mm"
    return f.string(from: date)
  }
}

enum Language: String, Codable, CaseIterable {
  case english, persian
  var rtl: Bool { self == .persian }
  var locale: Locale { Locale(identifier: rtl ? "fa_IR@numbers=latn" : "en_US") }
  var calendar: Calendar { Calendar(identifier: rtl ? .persian : .gregorian) }

  func callAsFunction(_ english: String, _ persian: String) -> String {
    rtl ? persian : english
  }

  func unit(_ i: Int, _ value: String) -> String {
    self(["day", "hour", "minute"][i] + (Int(value) == 1 ? "" : "s"), ["روز", "ساعت", "دقیقه"][i])
  }

  func date(_ date: Date, zone: TimeZone, includeTime: Bool = false) -> String {
    let f = DateFormatter()
    f.locale = locale
    f.calendar = calendar
    f.timeZone = zone
    f.dateStyle = .medium
    f.timeStyle = includeTime ? .short : .none
    return f.string(from: date)
  }
}

struct CountdownSettings: Identifiable, Codable, Equatable {
  var id = "konkur"
  var name = ""
  var target = ExamSchedule.planningDate
  var palette = 0
  var zoneID = "Asia/Tehran"
  var source: URL?

  var zone: TimeZone { TimeZone(identifier: zoneID) ?? .current }

  func title(_ lang: Language) -> String {
    name.isEmpty ? lang("Konkur 1406", "کنکور 1406") : name
  }

  static func new() -> Self {
    Self(id: UUID().uuidString, target: ExamSchedule.nextMinute(after: .now.addingTimeInterval(7 * 86400)),
         zoneID: TimeZone.current.identifier)
  }

  mutating func randomize() {
    palette = (palette + Int.random(in: 1..<CountdownPalette.all.count)) % CountdownPalette.all.count
  }
}

struct CountdownLibrary: Codable, Equatable {
  var events = [CountdownSettings()]
  var language = Language.persian

  func event(_ id: String?) -> CountdownSettings {
    events.first { $0.id == id } ?? events.first ?? CountdownSettings()
  }

  func grouped(first id: String) -> [CountdownSettings] {
    [event(id)] + events.filter { $0.id != event(id).id }.sorted { $0.target < $1.target }.prefix(2)
  }

  static func decode(_ data: Data) throws -> Self {
    struct Legacy: Decodable { let target: Date; let palette: Int }
    let decoder = JSONDecoder()
    if let old = try? decoder.decode(Legacy.self, from: data) {
      return Self(events: [CountdownSettings(target: old.target,
        palette: CountdownPalette.all.indices.contains(old.palette) ? old.palette : 0)])
    }
    let library = try decoder.decode(Self.self, from: data)
    guard !library.events.isEmpty,
      Set(library.events.map(\.id)).count == library.events.count,
      library.events.allSatisfy({ CountdownPalette.all.indices.contains($0.palette) }) else {
        throw CocoaError(.coderReadCorrupt)
    }
    return library
  }
}

// The same single, device-local Keychain item is shared with the widget extension.
// Keep the original account so build 2 users retain their edited target.
enum SettingsStore {
  private static var query: [String: Any] {
    [kSecClass as String: kSecClassGenericPassword,
     kSecAttrService as String: "com.dena.KonkurCountdown.settings",
     kSecAttrAccount as String: "1406"]
  }

  static func load() throws -> CountdownLibrary {
    var request = query
    request[kSecReturnData as String] = true
    var item: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &item)
    if status == errSecItemNotFound { return CountdownLibrary() }
    guard status == errSecSuccess, let data = item as? Data else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
    return try CountdownLibrary.decode(data)
  }

  static func save(_ value: CountdownLibrary) throws {
    let data = try JSONEncoder().encode(value)
    var status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    if status == errSecItemNotFound {
      var request = query
      request[kSecValueData as String] = data
      request[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      status = SecItemAdd(request as CFDictionary, nil)
    }
    guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
  }
}
