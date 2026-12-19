import SwiftUI

struct LibraryView: View {
  let store: CanvasStore
  @Environment(\.dismiss) private var dismiss
  @State private var draft: CountdownSettings?
  @State private var added = false

  var body: some View {
    let l = store.lang
    NavigationStack {
      ScrollView {
        LazyVStack(spacing: 12) {
          ForEach(store.library.events) { event in
            Button {
              store.selected = event.id
              dismiss()
            } label: {
              TimelineView(.everyMinute) { context in
                let days = ExamSchedule.remainingTime(until: event.target, from: context.date).values[0]
                HStack(spacing: 12) {
                  VStack(alignment: .leading, spacing: 4) {
                    CountdownTitle(text: event.title(l), size: 21)
                    Text(l.date(event.target, zone: event.zone)).font(.subheadline.weight(.medium))
                  }
                  Spacer()
                  VStack(spacing: 4) {
                    AlloNumber(value: days).frame(width: days.count >= 3 ? 79 : 57, height: 45)
                      .foregroundStyle(event.colors.digits[0])
                    Text(l.unit(0, days)).font(.caption.bold())
                  }
                }
                .padding(.horizontal, 19).frame(minHeight: 103)
                .foregroundStyle(event.colors.ink)
                .background(event.colors.digits[0].opacity(0.115), in: .rect(cornerRadius: 26))
              }
            }
            .buttonStyle(.plain)
            .contextMenu {
              Button(l("Edit", "ویرایش"), systemImage: "pencil") { draft = event }
            }
          }
          Button { draft = .new() } label: {
            Label(l("Add countdown","افزودن شمارش"), systemImage: "plus")
              .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
          }.buttonStyle(.bordered)
        }.padding(.horizontal, 20).padding(.bottom)
      }
      .navigationTitle(l("Countdowns","شمارش‌ها"))
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(l("Back","بازگشت"), systemImage: "chevron.backward") { dismiss() }
        }
        ToolbarItemGroup(placement: .primaryAction) {
          NavigationLink { WidgetGallery(store: store) } label: {
            Label(l("Widgets","ویجت‌ها"), systemImage:"rectangle.grid.2x2")
          }
          NavigationLink { Preferences(store: store) } label: {
            Label(l("Settings","تنظیمات"), systemImage:"slider.horizontal.3")
          }
          Button(l("Add","افزودن"), systemImage:"plus") { draft = .new() }
        }
      }
    }
    .sheet(item: $draft, onDismiss: { if added { dismiss() } }) { item in
      EventEditor(store: store, item: item) { added = true }
    }
    .environment(\.layoutDirection, l.rtl ? .rightToLeft : .leftToRight)
    .environment(\.locale, l.locale)
    .tint(CountdownPalette.all[0].ink)
  }
}

private struct Preferences: View {
  let store: CanvasStore
  var body: some View {
    let l = store.lang
    Form {
      Section(l("Language","زبان برنامه")) {
        ForEach(Language.allCases, id: \.self) { choice in
          Button { store.commit { $0.language = choice } } label: {
            HStack {
              Text(choice("English","فارسی")).foregroundStyle(.primary)
              Spacer()
              if l == choice { Image(systemName: "checkmark") }
            }
          }
        }
      }
      Section {
        NavigationLink(l("Widgets","ویجت‌ها")) { WidgetGallery(store: store) }
      }
      Section(l("Quick tips","راهنمای سریع")) {
        Label(l("Swipe to switch countdowns.","برای تغییر شمارش به چپ یا راست بکش."), systemImage:"hand.draw")
        Label(l("Tap the title to edit.","برای ویرایش روی عنوان بزن."), systemImage:"pencil")
        Label(l("Tap the hours to shuffle colors.","برای تغییر رنگ روی ساعت بزن."), systemImage:"paintpalette")
      }
    }
    .navigationTitle(l("Settings","تنظیمات"))
  }
}

private struct WidgetGallery: View {
  let store: CanvasStore
  @State private var selected = ""
  @State private var instructions = false

  var body: some View {
    let l = store.lang
    let events = store.library.events
    let item = store.library.event(selected)
    ScrollView {
      VStack(spacing: 16) {
        Picker(l("Preview","پیش‌نمایش"), selection: $selected) {
          ForEach(events) { event in Text(event.title(l)).tag(event.id) }
        }.pickerStyle(.menu)
        TimelineView(.everyMinute) { context in
          VStack(spacing: 13) {
            HStack(spacing: 13) {
              tile(item, .small, context.date)
              tile(events.first { $0.id != item.id } ?? item, .small, context.date)
            }
            tile(item, .wide, context.date)
            tile(item, .list, context.date)
          }
          .padding(13).background(Color(.systemGray6), in: .rect(cornerRadius: 30))
        }
        Button { instructions = true } label: {
          Label(l("How to add widgets","روش افزودن ویجت"), systemImage: "plus")
            .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.borderedProminent)
      }.frame(maxWidth: 430).padding(.horizontal)
    }
    .onAppear { selected = store.selected }
    .navigationTitle(l("Widgets","ویجت‌ها"))
    .alert(l("Add a widget","افزودن ویجت"), isPresented: $instructions) {
      Button(l("Done","باشه")) {}
    } message: {
      Text(l("Touch and hold the Home Screen, then choose Edit → Add Widget → Countdown. Hold the widget and choose Edit Widget to pick an event. Repeat for more widgets. Use the list option on medium or large widgets to show up to three events.",
             "روی صفحهٔ اصلی نگه دار و از Edit و Add Widget، گزینهٔ Countdown را پیدا کن. روی ویجت نگه دار و با Edit Widget شمارش را انتخاب کن. برای هر ویجت تکرار کن. در اندازهٔ متوسط و بزرگ، گزینهٔ فهرست تا سه شمارش را نشان می‌دهد."))
    }
  }

  private func tile(_ item: CountdownSettings, _ style: CardStyle, _ date: Date) -> some View {
    WidgetFace(library: store.library, item: item, date: date, style: style)
      .padding(13).frame(maxWidth: .infinity).frame(height: style == .list ? 167 : 147)
      .background(.white, in: .rect(cornerRadius: 24))
  }
}
