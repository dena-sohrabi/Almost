import Foundation
import NaturalLanguage

struct DateMatch: Identifiable, Sendable {
  let name: String
  let day: Date
  let zone: TimeZone
  let source: URL
  let excerpt: String
  var id: String { source.absoluteString + String(day.timeIntervalSince1970) }
}

enum DeadlineSearch {
  static let ycURL = URL(string: "https://www.ycombinator.com/blog/2027-app-and-demoday-dates/")!
  static let pacific = TimeZone(identifier: "America/Los_Angeles")!

  static func fetch(_ url: URL) async throws -> Data {
    var request = URLRequest(url: url, timeoutInterval: 15)
    request.setValue("KonkurCountdown/2.1 (https://github.com/dena-sohrabi/KonkurCountdown)", forHTTPHeaderField: "User-Agent")
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let http = response as? HTTPURLResponse, http.statusCode == 200,
      http.url?.host == url.host, data.count < 2_000_000 else { throw URLError(.badServerResponse) }
    return data
  }

  static func date(_ string: String, zone: TimeZone, now: Date) -> Date? {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = zone
    f.dateFormat = "MMMM d yyyy"
    guard let parsed = f.date(from: string) else { return nil }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    guard calendar.startOfDay(for: parsed) >= calendar.startOfDay(for: now) else { return nil }
    // A suggested personal target only. The source supplies a day, not a cutoff.
    return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: parsed)
  }

  static func yc(_ html: String, now: Date) -> [DateMatch] {
    guard let heading = html.range(of: #"<h3[^>]*>2027 Application Deadlines</h3>"#, options: .regularExpression),
          let end = html[heading.upperBound...].range(of: "</ul>") else { return [] }
    let section = html[heading.upperBound..<end.lowerBound]
    // The Winter 2028 batch closes in November of the schedule year, 2027.
    return section.matches(of: #/<strong>(Spring|Summer|Fall|Winter) ([0-9]{4}):</strong>\s*[A-Za-z]+,\s*([A-Za-z]+ [0-9]{1,2})/#).compactMap { m in
      guard let day = date("\(m.3) 2027", zone: pacific, now: now) else { return nil }
      return DateMatch(name: "YC \(m.1) \(m.2)", day: day, zone: pacific, source: ycURL,
                       excerpt: "Application deadline · \(m.3), 2027")
    }.sorted { $0.day < $1.day }
  }

  struct Page: Decodable {
    let title: String
    let extract: String?
    let pageid: Int
    let index: Int
  }
  private struct Response: Decodable {
    struct Results: Decodable { let pages: [Page] }
    let query: Results?
  }

  static func matches(_ text: String, now: Date = .now) async throws -> [DateMatch] {
    let query = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if query.contains(#/\byc\b|y\s*combinator|وای\s*کامبینیتور/#) {
      let html = String(decoding: try await fetch(ycURL), as: UTF8.self)
      let results = yc(html, now: now)
      if let season = ["spring","summer","fall","winter"].first(where: { query.contains($0) }) {
        return results.filter { $0.name.lowercased().contains(season) }
      }
      return results
    }
    let clean = query.replacing(#/\b(next|when|is|the|deadline|for|date|of)\b/#, with: " ")
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard !clean.isEmpty else { return [] }
    var url = URLComponents(string: "https://en.wikipedia.org/w/api.php")!
    let params = ["action":"query","generator":"search","gsrsearch":clean,"gsrlimit":"5",
                  "prop":"extracts","exintro":"1","explaintext":"1","exlimit":"5","format":"json","formatversion":"2"]
    url.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
    guard let endpoint = url.url else { return [] }
    let response = try JSONDecoder().decode(Response.self, from: await fetch(endpoint))
    try Task.checkCancellation()
    return ranked(response.query?.pages ?? [], for: clean, now: now)
  }

  // Rank real excerpts with the local sentence model. Never generate a calendar date.
  static func ranked(_ pages: [Page], for query: String, now: Date) -> [DateMatch] {
    let model = NLEmbedding.sentenceEmbedding(for: .english)
    var candidates: [(Double, DateMatch)] = []
    let pattern = #/\b(?:([0-9]{1,2})(?:\s*[–-]\s*[0-9]{1,2})?\s+([A-Z][a-z]+)|([A-Z][a-z]+)\s+([0-9]{1,2})(?:\s*(?:to|–|-)\s*[0-9]{1,2})?,?)\s+(20[0-9]{2})\b/#
    for page in pages {
      let source = URL(string: "https://en.wikipedia.org/?curid=\(page.pageid)")!
      let text = String((page.extract ?? "").prefix(3500))
      for m in text.matches(of: pattern).prefix(12) {
        guard let month = m.2 ?? m.3, let number = m.1 ?? m.4,
              let day = date("\(month) \(number) \(m.5)", zone: .current, now: now) else { continue }
        let excerpt = String(text[..<m.range.lowerBound].suffix(54)) + String(m.0)
          + String(text[m.range.upperBound...].prefix(38))
        let distance = model?.distance(between: query, and: page.title + " " + excerpt) ?? 0
        let score = (distance.isFinite ? distance : 0) + Double(page.index) * 0.12
        let match = DateMatch(name: page.title, day: day, zone: .current, source: source, excerpt: excerpt)
        if !candidates.contains(where: { $0.1.id == match.id }) { candidates.append((score, match)) }
      }
    }
    return candidates.sorted { $0.0 < $1.0 }.prefix(5).map { $0.1 }
  }
}
