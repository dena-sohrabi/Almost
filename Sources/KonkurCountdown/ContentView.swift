import SwiftUI
import WidgetKit

@MainActor @Observable
final class CanvasStore {
  var library = CountdownLibrary()
  var selected = "konkur"
  var failed = false
  var loaded = false

  var lang: Language { library.language }
  var event: CountdownSettings { library.event(selected) }

  init() { load() }

  func load() {
    do {
      library = try SettingsStore.load()
      selected = library.event(UserDefaults.standard.string(forKey: "page")).id
      loaded = true
    } catch { failed = true }
  }

  @discardableResult
  func commit(_ edit: (inout CountdownLibrary) -> Void) -> Bool {
    guard loaded else { failed = true; return false }
    var next = library
    edit(&next)
    guard !next.events.isEmpty else { return false }
    do {
      try SettingsStore.save(next)
      library = next
      WidgetCenter.shared.reloadAllTimelines()
      return true
    } catch {
      failed = true
      return false
    }
  }

  func save(_ item: CountdownSettings) -> Bool {
    let ok = commit { library in
      if let i = library.events.firstIndex(where: { $0.id == item.id }) {
        library.events[i] = item
      } else {
        library.events.append(item)
      }
    }
    if ok { selected = item.id }
    return ok
  }
}

struct ContentView: View {
  @State private var store = CanvasStore()
  @State private var browsing = false
  @State private var draft: CountdownSettings?
  @Environment(\.accessibilityReduceMotion) private var reduced

  var body: some View {
    @Bindable var model = store
    let l = store.lang
    let ink = store.event.colors.ink
    VStack(spacing: 0) {
      TabView(selection: $model.selected) {
        ForEach(store.library.events) { item in
          TimelineView(.everyMinute) { context in
            CountdownFace(time: ExamSchedule.remainingTime(until: item.target, from: context.date),
              settings: item, lang: l, edit: { draft = item }, changeColor: {
                var next = item
                next.randomize()
                withAnimation(reduced ? nil : .easeInOut(duration: 0.35)) { _ = store.save(next) }
              })
          }
          .tag(item.id)
        }
      }
      .tabViewStyle(.page(indexDisplayMode: .never))

      HStack {
        Button { browsing = true } label: {
          Image(systemName: "list.bullet").frame(width: 48, height: 48)
        }.accessibilityLabel(l("Countdowns","شمارش‌ها"))
        Spacer(minLength: 0)
        ScrollViewReader { reader in
          ScrollView(.horizontal) {
            HStack(spacing: 0) {
              ForEach(store.library.events) { item in
                let current = store.selected == item.id
                Button {
                  withAnimation(reduced ? nil : .snappy) { store.selected = item.id }
                } label: {
                  Capsule().fill(ink.opacity(current ? 1 : 0.22))
                    .frame(width: current ? 20 : 8, height: 8)
                    .padding(.horizontal, 6).frame(height: 44).contentShape(Rectangle())
                }
                .id(item.id).accessibilityLabel(item.title(l))
                .accessibilityAddTraits(current ? .isSelected : [])
              }
            }
          }
          .defaultScrollAnchor(.center)
          .scrollIndicators(.hidden)
          .frame(maxWidth: 240)
          .onChange(of: store.selected, initial: true) { _, id in reader.scrollTo(id, anchor: .center) }
        }
        Spacer(minLength: 0)
        Button { draft = .new() } label: {
          Image(systemName: "plus").frame(width: 48, height: 48)
        }.accessibilityLabel(l("New countdown","شمارش جدید"))
      }
      .padding(.horizontal, 14).font(.system(size: 23, weight: .bold, design: .rounded))
      .foregroundStyle(ink)
    }
    .environment(\.layoutDirection, .leftToRight)
    .background(Color.white.ignoresSafeArea())
    .onChange(of: store.selected) { _, id in UserDefaults.standard.set(id, forKey: "page") }
    .onOpenURL { url in
      guard url.scheme == "countdowncanvas", url.host == "event" else { return }
      browsing = false
      draft = nil
      store.selected = store.library.event(url.lastPathComponent).id
    }
    .fullScreenCover(isPresented: $browsing) { LibraryView(store: store) }
    .sheet(item: $draft) { item in EventEditor(store: store, item: item) }
    .tint(CountdownPalette.all[0].ink)
    .alert(l("Couldn’t open or save countdowns","خطا در خواندن یا ذخیرهٔ شمارش‌ها"),
           isPresented: $model.failed) {
      Button(l("Retry","تلاش دوباره")) { store.load() }
    }
  }
}

struct CountdownFace: View {
  let time: RemainingTime
  let settings: CountdownSettings
  let lang: Language
  let edit: () -> Void
  let changeColor: () -> Void

  var body: some View {
    GeometryReader { proxy in
      let width = min(proxy.size.width, proxy.size.height * 0.66)
      let height = min(proxy.size.height, width * 2.25)
      let scale = min(height / 710, width / 390)
      let titleHeight = max(44, 49 * scale)
      let rowHeight = max(0, (height - titleHeight) / 3)
      let palette = settings.colors
      VStack(spacing: 0) {
        Button(action: edit) {
          CountdownTitle(text: settings.title(lang), size: 23 * scale)
            .padding(.horizontal, 15)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .frame(height: titleHeight)
        .accessibilityHint(lang("Edit countdown", "ویرایش شمارش"))
        .accessibilityValue(lang.date(settings.target, zone: settings.zone, includeTime: true))
        .accessibilityIdentifier("editTarget")

        ForEach(0..<3, id: \.self) { i in
          let value = time.values[i]
          let label = lang.unit(i, value)
          let row = VStack(spacing: 0) {
            AlloNumber(value: value, animated: true)
              .foregroundStyle(palette.digits[i])
              .frame(height: rowHeight * 0.81)
            Text(label)
              .font(lang.rtl ? .system(size: 19 * scale, weight: .bold) : Font(Allo.font(size: 18 * scale)))
              .frame(maxHeight: .infinity)
          }
          .frame(width: width * 0.9, height: rowHeight)
          .contentShape(Rectangle())
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("\(value) \(label)")

          if i == 1 {
            Button(action: changeColor) { row }
              .accessibilityHint(lang("Shuffle color", "تغییر رنگ‌ها"))
              .accessibilityIdentifier("changeColor")
          } else {
            row
          }
        }
      }
      .foregroundStyle(palette.ink)
      .buttonStyle(.plain)
      .frame(width: width, height: height)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}
