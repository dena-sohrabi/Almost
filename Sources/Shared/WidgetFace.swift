import SwiftUI

enum CardStyle { case small, wide, list, large }

struct WidgetFace: View {
  let library: CountdownLibrary
  let item: CountdownSettings
  let date: Date
  let style: CardStyle
  var fullColor = true

  var body: some View {
    let l = library.language
    let time = ExamSchedule.remainingTime(until: item.target, from: date)
    let large = style == .large
    let small = style == .small
    Group {
      if style == .list {
        let group = library.grouped(first: item.id)
        VStack(spacing: 5) {
          ForEach(group) { event in
            let days = ExamSchedule.remainingTime(until: event.target, from: date).values[0]
            HStack(spacing: 6) {
              CountdownTitle(text: event.title(l), size: 15)
              Spacer(minLength: 3)
              AlloNumber(value: days).frame(width: days.count >= 3 ? 55 : 39, height: 29)
              Text(l.unit(0, days)).font(.caption.bold())
            }
            .foregroundStyle(fullColor ? event.colors.ink : Color.primary)
            .frame(maxHeight: .infinity)
            if event.id != group.last?.id { Divider() }
          }
        }
        .environment(\.layoutDirection, l.rtl ? .rightToLeft : .leftToRight)
      } else {
        VStack(spacing: small ? 6 : 10) {
          CountdownTitle(text: item.title(l), size: small ? 15 : 19)
          let layout = large ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 11))
          layout {
            ForEach(0..<(small ? 1 : 3), id: \.self) { i in
              let v = time.values[i]
              VStack(spacing: 5) {
                AlloNumber(value: v)
                  .foregroundStyle(fullColor ? item.colors.digits[i] : Color.primary)
                  .frame(maxWidth: large ? 140 : small ? 112 : .infinity, maxHeight: large ? 76 : 64)
                Text(l.unit(i, v)).font(.system(size: 13, weight: .bold, design: .rounded))
              }
              .frame(maxWidth: .infinity)
            }
          }
        }
        .foregroundStyle(fullColor ? item.colors.ink : Color.primary)
      }
    }
    .environment(\.layoutDirection, .leftToRight)
    .accessibilityElement(children: .combine)
  }
}
