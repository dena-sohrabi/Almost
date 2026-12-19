import SwiftUI

struct EventEditor: View {
  let store: CanvasStore
  let existing: Bool
  let saved: () -> Void
  @State private var item: CountdownSettings
  @State private var query = ""
  @State private var request: String?
  @State private var results: [DateMatch] = []
  @State private var selection = 0
  @State private var message = ""
  @State private var removing = false
  @State private var failed = false
  @Environment(\.dismiss) private var dismiss
  @FocusState private var typing: Bool
  private var l: Language { store.lang }
  private let pink = CountdownPalette.all[0].ink

  init(store: CanvasStore, item: CountdownSettings, saved: @escaping () -> Void = {}) {
    self.store = store
    self.saved = saved
    existing = store.library.events.contains { $0.id == item.id }
    var draft = item
    if existing { draft.name = item.title(store.lang) }
    _item = State(initialValue: draft)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 15) {
          if !existing { search }
          TextField(l("Countdown name","نام شمارش"), text: $item.name)
            .font(.title3.bold()).padding().background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 18))
          timeFields
          if item.id == "konkur" {
            Text(l("The default date is for planning. Check the official schedule before relying on it.",
                   "تاریخ پیش‌فرض برای برنامه‌ریزی است. زمان رسمی را از اطلاعیهٔ آزمون بررسی کن."))
              .font(.footnote).foregroundStyle(.secondary)
            Button(l("Restore planning date","بازگشت به تاریخ پیش‌فرض")) {
              item.target = ExamSchedule.planningDate
              item.zoneID = "Asia/Tehran"
            }.font(.subheadline)
          }
          if existing, let url = item.source {
            Link(l("Original date source","منبع تاریخ") + " ↗", destination: url)
          }
          colors
          Button(action: save) {
            Text(existing ? l("Save changes","ذخیرهٔ تغییرات") : l("Add countdown","افزودن شمارش"))
              .font(.headline).frame(maxWidth: .infinity, minHeight: 40)
          }
          .buttonStyle(.borderedProminent)
          .disabled(item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    item.target <= Date() || request != nil)
          if item.target <= Date() {
            Text(l("Choose a future time.","زمانی در آینده انتخاب کن.")).font(.footnote)
          }
          if existing && store.library.events.count > 1 {
            Button(l("Delete countdown","حذف شمارش"), role: .destructive) { removing = true }
              .frame(maxWidth: .infinity, minHeight: 40)
          }
        }.padding(20)
      }
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(existing ? l("Edit countdown","ویرایش شمارش") : l("New countdown","شمارش جدید"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(l("Close","بستن"), systemImage:"xmark") { dismiss() }
        }
      }
      .confirmationDialog(l("Delete this countdown?","این شمارش حذف شود؟"), isPresented: $removing, titleVisibility: .visible) {
        Button(l("Delete","حذف"), role: .destructive) {
          if store.commit({ $0.events.removeAll { $0.id == item.id } }) {
            store.selected = store.event.id
            dismiss()
          } else { failed = true }
        }
      }
      .alert(l("Couldn’t save changes","ذخیره انجام نشد"), isPresented: $failed) {
        Button(l("OK","باشه")) {}
      }
    }
    .tint(pink)
    .environment(\.layoutDirection, l.rtl ? .rightToLeft : .leftToRight)
    .environment(\.locale, l.locale)
    .presentationDragIndicator(.visible)
    .task(id: request) {
      guard let text = request else { return }
      do {
        let matches = try await DeadlineSearch.matches(text)
        try Task.checkCancellation()
        results = matches
        if matches.isEmpty {
          message = l("No upcoming date found. Try an event and year, or enter the date below.",
                      "تاریخی پیدا نشد. سال رویداد را هم بنویس یا تاریخ را وارد کن.")
        } else { choose(0) }
      } catch {
        if Task.isCancelled { return }
        message = l("Couldn’t reach the source. Try again or enter a date.","اتصال به منبع ممکن نشد. دوباره تلاش کن یا تاریخ را وارد کن.")
      }
      request = nil
    }
  }

  @ViewBuilder private var search: some View {
    HStack {
      Image(systemName: "sparkles").foregroundStyle(.secondary)
      TextField(l("Ask for a date…","جست‌وجوی تاریخ…"), text: $query)
        .submitLabel(.search).onSubmit { find(query) }.focused($typing)
        .disabled(request != nil)
      if request != nil { ProgressView() } else {
        Button { find(query) } label: {
          Image(systemName: "arrow.up.circle.fill").font(.largeTitle)
        }.accessibilityLabel(l("Search","جست‌وجو"))
      }
    }
    .padding(12).background(Color(.systemGray6), in: .rect(cornerRadius: 20))
    if results.isEmpty {
      Button {
        find(l("Next YC application deadline","مهلت بعدی درخواست YC"))
      } label: {
        Label(l("Next YC application deadline","مهلت بعدی درخواست YC"), systemImage: "calendar.badge.clock")
          .font(.subheadline.bold())
      }.disabled(request != nil)
      Text(message.isEmpty ? l("YC uses its published schedule. Other searches go to English Wikipedia. Check the source before saving.",
        "تاریخ‌های YC از سایت رسمی می‌آید. جست‌وجوهای دیگر به ویکی‌پدیای انگلیسی فرستاده می‌شود. منبع را بررسی کن.") : message)
        .font(.footnote).foregroundStyle(.secondary)
    } else {
      let match = results[selection]
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text(match.name).font(.headline)
          Spacer()
          if results.count > 1 {
            Menu {
              ForEach(results.indices, id: \.self) { i in
                Button(results[i].name + " · " + l.date(results[i].day, zone: results[i].zone)) { choose(i) }
              }
            } label: { Label(l("More","بیشتر"), systemImage: "chevron.down") }
          }
        }
        Text(l.date(match.day, zone: match.zone)).font(.title.bold())
        if match.source != DeadlineSearch.ycURL { Text(match.excerpt).lineLimit(4).font(.footnote) }
        Text(l("Check the date. The time below is your personal target.","تاریخ را بررسی کن. ساعت زیر را خودت انتخاب می‌کنی."))
          .font(.footnote)
        Link((match.source.host ?? "") + " ↗", destination: match.source).font(.subheadline.bold())
      }
      .foregroundStyle(Color(red: 0.62, green: 0.26, blue: 0.05))
      .padding().background(.orange.opacity(0.10), in: .rect(cornerRadius: 22))
    }
  }

  private var timeFields: some View {
    VStack(spacing: 10) {
      DatePicker(l("Date","تاریخ"), selection: $item.target, displayedComponents: .date)
      Divider()
      DatePicker(l("Target time","ساعت انتخابی"), selection: $item.target, displayedComponents: .hourAndMinute)
      Divider()
      NavigationLink {
        ZonePicker(zone: $item.zoneID, l: l)
      } label: {
        HStack {
          Text(l("Time zone","منطقهٔ زمانی")).foregroundStyle(.primary)
          Spacer()
          Text(item.zoneID.replacingOccurrences(of: "_", with: " ")).lineLimit(1).minimumScaleFactor(0.6)
          Image(systemName:"chevron.forward").font(.caption)
        }
      }
      .frame(minHeight: 36)
    }
    .padding().background(Color(.systemGray6), in: .rect(cornerRadius: 20))
    .environment(\.calendar, l.calendar).environment(\.timeZone, item.zone)
  }

  private var colors: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 6) {
        ForEach(CountdownPalette.all.indices, id: \.self) { index in
          let color = CountdownPalette.all[index].digits[0]
          Button { item.palette = index } label: {
            Circle().fill(color).frame(width: 31, height: 31)
              .padding(4).overlay(Circle().stroke(index == item.palette ? color : .clear, lineWidth: 2))
          }
          .accessibilityLabel(l("Color","رنگ") + " \(index+1)")
          .accessibilityAddTraits(index == item.palette ? .isSelected : [])
        }
      }.padding(3)
    }.scrollIndicators(.hidden)
  }

  private func find(_ text: String) {
    let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
    guard !clean.isEmpty else { typing = true; return }
    typing = false
    query = clean
    results = []
    message = ""
    item.source = nil
    request = clean
  }

  private func choose(_ index: Int) {
    let result = results[index]
    selection = index
    item.name = result.name
    item.target = result.day
    item.zoneID = result.zone.identifier
    item.palette = result.source == DeadlineSearch.ycURL ? 4 : 1
    item.source = result.source
  }

  private func save() {
    var draft = item
    draft.name = String(item.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
    if draft.id == "konkur", ["Konkur 1406","کنکور 1406"].contains(draft.name) { draft.name = "" }
    draft.target = Calendar.current.dateInterval(of: .minute, for: item.target)!.start
    guard draft.target > .now else { return }
    if store.save(draft) { saved(); dismiss() } else { failed = true }
  }
}

private struct ZonePicker: View {
  @Binding var zone: String
  let l: Language
  @Environment(\.dismiss) private var dismiss
  @State private var query = ""
  var body: some View {
    List(TimeZone.knownTimeZoneIdentifiers.filter {
      query.isEmpty || $0.localizedCaseInsensitiveContains(query.replacingOccurrences(of: " ", with: "_"))
    }, id: \.self) { id in
      Button {
        zone = id
        dismiss()
      } label: {
        HStack {
          Text(id.replacingOccurrences(of: "_", with: " "))
          Spacer()
          if zone == id { Image(systemName: "checkmark") }
        }
      }
    }.searchable(text: $query).navigationTitle(l("Time zone","منطقهٔ زمانی"))
  }
}
