import AppIntents
import SwiftUI
import WidgetKit

struct EventEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Countdown"
  static let defaultQuery = EventQuery()
  let id: String
  let name: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct EventQuery: EntityQuery {
  func entities(for identifiers: [String]) async throws -> [EventEntity] {
    try await suggestedEntities().filter { identifiers.contains($0.id) }
  }

  func suggestedEntities() async throws -> [EventEntity] {
    let library = try SettingsStore.load()
    return library.events.map { EventEntity(id: $0.id, name: $0.title(library.language)) }
  }
}

struct ChooseCountdown: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Choose countdown"
  @Parameter(title: "Countdown") var event: EventEntity?
  @Parameter(title: "Show other countdowns on medium and large widgets", default: false)
  var list: Bool
}

struct CountdownEntry: TimelineEntry {
  let date: Date
  let library: CountdownLibrary
  let id: String?
  let list: Bool
  var item: CountdownSettings { library.event(id) }
}

struct CountdownProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> CountdownEntry {
    CountdownEntry(date: .now, library: .init(), id: nil, list: false)
  }

  func snapshot(for configuration: ChooseCountdown, in context: Context) async -> CountdownEntry {
    CountdownEntry(date: .now, library: (try? SettingsStore.load()) ?? .init(),
                   id: configuration.event?.id, list: configuration.list)
  }

  func timeline(for configuration: ChooseCountdown, in context: Context) async -> Timeline<CountdownEntry> {
    guard let library = try? SettingsStore.load() else {
      return Timeline(entries: [placeholder(in: context)], policy: .after(.now.addingTimeInterval(300)))
    }
    let id = configuration.event?.id
    let now = Date()
    let list = configuration.list && [.systemMedium, .systemLarge].contains(context.family)
    let item = library.event(id)
    let targets = list ? library.grouped(first: item.id) : [item]
    let daysOnly = list || context.family == .systemSmall || context.family == .accessoryCircular
    var entries: [CountdownEntry] = []
    var date = now
    for _ in 0..<90 {
      entries.append(CountdownEntry(date: date, library: library, id: id, list: list))
      let future = targets.filter { $0.target > date }
      if future.isEmpty { return Timeline(entries: entries, policy: .never) }
      if daysOnly {
        date = future.map { event in
          let days = ExamSchedule.remainingTime(until: event.target, from: date).days
          return days == 0 ? event.target : event.target.addingTimeInterval(-Double(days) * 86400 + 60)
        }.min()!
      } else {
        date = ExamSchedule.nextMinute(after: date)
      }
    }
    return Timeline(entries: entries, policy: .after(date))
  }
}

struct AlmostWidget: Widget {
  var body: some WidgetConfiguration {
    // Keep the original kind so installed widgets still resolve after the rename.
    AppIntentConfiguration(kind: "KonkurCountdownWidget", intent: ChooseCountdown.self,
                           provider: CountdownProvider()) { entry in
      CountdownWidgetView(entry: entry)
        .widgetURL(URL(string: "countdowncanvas://event/" + entry.item.id))
        .containerBackground(.white, for: .widget)
    }
    .configurationDisplayName("Almost")
    .description("Pick an event for each widget or show several together.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                        .accessoryInline, .accessoryCircular, .accessoryRectangular])
  }
}

private struct CountdownWidgetView: View {
  let entry: CountdownEntry
  @Environment(\.widgetFamily) private var family
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    let l = entry.library.language
    let name = entry.item.title(l)
    let values = ExamSchedule.remainingTime(until: entry.item.target, from: entry.date).values
    switch family {
    case .accessoryInline:
      Text(verbatim: name + " · " + values.joined(separator: ":"))
    case .accessoryCircular:
      VStack(spacing: 0) {
        Text(verbatim: values[0]).font(Font(Allo.font(size: 18)))
        Text(l.unit(0, values[0])).font(.caption2)
      }
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 2) {
        CountdownTitle(text: name, size: 13)
        Text(verbatim: values.joined(separator: " : "))
          .font(Font(Allo.font(size: 21))).lineLimit(1).minimumScaleFactor(0.6)
      }
    default:
      WidgetFace(library: entry.library, item: entry.item, date: entry.date,
                 style: family == .systemSmall ? .small : entry.list ? .list : family == .systemLarge ? .large : .wide,
                 fullColor: mode == .fullColor)
    }
  }
}
