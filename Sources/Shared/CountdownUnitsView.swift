import SwiftUI
import CoreText

struct CountdownPalette: Sendable {
  let digits: [Color]
  let ink: Color

  init(_ days: UInt32, _ hours: UInt32, _ minutes: UInt32, _ labels: UInt32) {
    func color(_ rgb: UInt32) -> Color {
      Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    digits = [days, hours, minutes].map(color)
    ink = color(labels)
  }

  static let all = [
    CountdownPalette(0xff4692, 0xff4692, 0xff4692, 0xde1266),
    CountdownPalette(0x9161ff, 0x9161ff, 0x9161ff, 0x5723b9),
    CountdownPalette(0x74bfff, 0x348cff, 0x1054eb, 0x0e4cca),
    CountdownPalette(0x16bd9b, 0x16bd9b, 0x16bd9b, 0x006c5b),
    CountdownPalette(0xff7041, 0xff7041, 0xff7041, 0xc44414),
    CountdownPalette(0xff8fd2, 0xec4bb8, 0xae139b, 0x9c137e),
    CountdownPalette(0x80d9ee, 0x309dce, 0x3444ca, 0x1f39a9),
    CountdownPalette(0xf68bb0, 0xb467e7, 0x5843db, 0x5133b9),
    CountdownPalette(0x67d6d1, 0x318ab8, 0x9d43bc, 0x78289b),
    CountdownPalette(0xff91c0, 0xff559d, 0xef1c74, 0xde1266)
  ]
}

enum Allo {
  static func font(size: CGFloat) -> CTFont {
    // Registered OpenType axis tags: wght, ROND, opsz.
    let axes: [NSNumber: NSNumber] = [0x77676874: 900, 0x524F4E44: 100, 0x6F70737A: 32]
    let descriptor = CTFontDescriptorCreateWithAttributes([
      kCTFontNameAttribute: "AlloVariable-Regular",
      kCTFontVariationAttribute: axes
    ] as CFDictionary)
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
  }

  // Cache normalized Latin numeral outlines to fit each row without font line padding.
  static let shapes: [Path] = {
    let font = Allo.font(size: 200)
    return (0...9).map { index in
      var character = UniChar(index + 48)
      var glyph = CGGlyph()
      CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
      guard let outline = CTFontCreatePathForGlyph(font, glyph, nil) else { return Path() }
      let b = outline.boundingBoxOfPath
      return Path(outline).applying(CGAffineTransform(a: 1 / b.width, b: 0, c: 0, d: -1 / b.height,
        tx: -b.minX / b.width, ty: b.maxY / b.height))
    }
  }()
}

private struct Numeral: Shape {
  let digit: Int
  func path(in rect: CGRect) -> Path {
    Allo.shapes[digit].applying(CGAffineTransform(scaleX: rect.width, y: rect.height))
  }
}

struct AlloNumber: View {
  let value: String
  var animated = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let digits = value.compactMap(\.wholeNumberValue)
      let gap = proxy.size.width * (digits.count == 3 ? 0.0205 : 0.0255)
      let weights: [CGFloat] = digits.map { $0 == 1 ? 0.59 : 1 }
      let unit = (proxy.size.width - gap * CGFloat(digits.count - 1)) / max(weights.reduce(0, +), 0.1)
      HStack(spacing: gap) {
        ForEach(digits.indices, id: \.self) { i in
          ZStack {
            Numeral(digit: digits[i])
              .id(digits[i])
              .transition(.push(from: .bottom))
          }
          .frame(width: unit * weights[i], height: proxy.size.height)
          .clipped()
        }
      }
      .animation(animated && !reduceMotion ? .smooth(duration: 0.48) : nil, value: value)
    }
    .environment(\.layoutDirection, .leftToRight)
    .accessibilityLabel(value)
  }
}

extension CountdownSettings {
  var colors: CountdownPalette { CountdownPalette.all[palette] }
}

struct CountdownTitle: View {
  let text: String
  let size: CGFloat
  var body: some View {
    Text(verbatim: text)
      .font(Font(Allo.font(size: size)))
      .lineLimit(1)
      .minimumScaleFactor(0.55)
  }
}
