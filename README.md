# Almost

A countdown for iPhone and iPad with rolling Allo numerals, English and Persian labels, and a color for each event.

[![Almost demo showing a minute rolling over, swiping between dates, changing colors, looking up a YC deadline, and previewing widgets in SwiftUI](Artwork/Almost.gif)](https://github.com/dena-sohrabi/Almost/raw/refs/heads/main/Artwork/Almost.mp4)

[Download the 21-second demo (MP4)](https://github.com/dena-sohrabi/Almost/raw/refs/heads/main/Artwork/Almost.mp4) · This preview uses SwiftUI views, sample events, and edited transitions.

## Use it

- Tap **+** to enter a date or search for one. Tap a title to edit it. Tap the hours to change colors.
- Open the list, then the sliders, to switch between Persian and English. The first launch is in Persian. The numerals stay Latin in both languages.
- The initial Konkur target is **1 Tir 1406 at 08:00 Tehran** (June 22, 2027). This is an editable planning date. Confirm the final schedule with the exam organizer.
- Add **Almost** through the iOS widget gallery. Long-press each widget and choose **Edit Widget** to assign its event. Medium and large widgets can also show the chosen event with two others. Tap a widget to open its countdown.
- The app keeps at least one countdown. Add a second event before deleting the starter page.

## How date search works

The YC shortcut reads the application section of [YC’s 2027 schedule](https://www.ycombinator.com/blog/2027-app-and-demoday-dates/). Choose **More** to see later batches. The parser is scoped to this published schedule. A new schedule or page layout will need an update.

Other searches send the search terms to English Wikipedia. The app extracts explicit upcoming dates from article introductions and ranks excerpts using Apple’s on-device Natural Language sentence embeddings when available. It falls back to the source ordering when needed. This is a limited event search. Results can refer to a different milestone. Check the linked source and enter the correct time and zone before saving. The initial 09:00 suggestion is a personal target.

Countdown data stays in a local Keychain item shared by the app and widget. UserDefaults remembers the selected page. No account, API key, analytics SDK, or paid inference service is required. Search requires an internet connection.

## Build and test

Open `Almost.xcodeproj` in Xcode. Select the **Almost** scheme and an iOS 17 or newer simulator. Run with ⌘R or test with ⌘U. The project was built with Xcode 27.1.

To run on a device, select your signing team for both targets, use unique bundle identifiers, and set the same Keychain Sharing group in both entitlements. Keep the widget identifier prefixed by the app identifier.

The Xcode project is checked in. To regenerate it after changing targets or source membership, update `project.yml` and run `xcodegen generate` with [XcodeGen](https://github.com/yonaskolb/XcodeGen). Keep signing credentials outside the repository.

## License

The code and pixel icon are available under the [MIT license](LICENSE). The bundled Allo typeface retains its [SIL Open Font License](Sources/Shared/Fonts/Allo-OFL.txt).
