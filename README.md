# VitaView

A SwiftUI modifier that covers any view with a peelable film, inspired by the
PlayStation Vita lock screen.

- A lifted corner hints where to peel.
- The film curls around a cylinder, with lighting and shadows, and its corner
  follows your finger.
- Let go early and it springs back. Pull far enough, or flick, and it flies off.

<p align="center">
  <img src="Screenshots/lock-screen.png" width="24%" alt="A lock screen showing 9:41, peeled back from the top corner to reveal a home screen">
  <img src="Screenshots/peel-and-win.png" width="24%" alt="A round foil yogurt lid peeled back to reveal a free parfait prize">
  <img src="Screenshots/meal-kit.png" width="24%" alt="A meal planner with clear film peeled back from a tray of ingredients">
  <img src="Screenshots/trading-cards.png" width="24%" alt="A foil trading card pack peeled back to reveal a dragon card">
</p>

## Requirements

iOS 17, macOS 14, Mac Catalyst 17 or visionOS 1. Building needs Xcode's Metal
Toolchain; if the build reports it missing:

```bash
xcodebuild -downloadComponent MetalToolchain
```

## Installation

In Xcode, choose **File ▸ Add Package Dependencies…** and enter
`https://github.com/gabrielsiu/VitaView`.

Or add it to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/gabrielsiu/VitaView", from: "1.0.0"),
],
targets: [
    .target(name: "YourTarget", dependencies: ["VitaView"]),
]
```

## Usage

```swift
import SwiftUI
import VitaView

struct ContentView: View {
    @State private var isPeeled = false

    var body: some View {
        ContentUnderneath()
            .peelableFilm(isPeeled: $isPeeled) {
                CoverView()   // any SwiftUI view
            }
    }
}
```

Set `isPeeled = false` to lay the film back down, or `true` to peel it off in
code. If you don't need to control it:

```swift
ContentUnderneath()
    .peelableFilm(onPeel: { print("peeled") }) {
        Color.black
    }
```

## Configuration

```swift
.peelableFilm(
    isPeeled: $isPeeled,
    configuration: PeelConfiguration(corner: .bottomTrailing, curlRadius: 40)
) {
    CoverView()
}
```

| Property | Default | Meaning |
| --- | --- | --- |
| `corner` | `.topTrailing` | Corner to peel from |
| `hintSize` | `52` | Size of the lifted corner while idle |
| `animatesHint` | `true` | Idle corner gently lifts and settles |
| `curlRadius` | `30` | Larger is a looser curl, smaller a sharper crease |
| `cornerRadius` | `18` | Corner radius of the film |
| `backColor` | slate gray | Color of the underside |
| `showThrough` | `0.12` | How much artwork shows through the underside |
| `shadowOpacity` | `0.55` | Shadow strength |
| `shininess` | `0.5` | Gloss of the highlights, from `0` (matte) to `1` (very shiny) |
| `releaseThreshold` | `0.42` | Pull needed to remove, as a fraction of the diagonal |
| `grabSize` | `110` | Touch target at the corner |
| `hapticsEnabled` | `true` | Haptics on grab and removal |

## Tips

- If the film fills the whole screen, the top corners sit under the status bar,
  the display's rounded corners and Control Center's swipe area. Inset it (as
  the demo does) or peel from a bottom corner.
- The film artwork goes through a Metal shader, so it must be pure SwiftUI.
  Maps, web views, video players and other UIKit-backed views won't render on it.
- The curl can hang outside the view. Don't clip the modified view's parent
  tightly if you want to see it.

## Demo

Open `Example/VitaViewDemo.xcodeproj` and run.

## How it works

| File | Role |
| --- | --- |
| `PeelGeometry.swift` | Where the fold line goes so the film's corner lands under the finger |
| `PeelSimulation.swift` | Dragging, release decision, spring-back and fly-off |
| `Shaders/PeelCurl.metal` | Draws the curl, underside and shadows per pixel |
| `PeelFilmView.swift` | Gesture handling and the per-frame loop |

The film is modeled as an unstretchable sheet. Past a fold line it wraps half way
around a cylinder and lies back over itself. For a pull of length `L` and curl
radius `r`, the fold line sits `(L + πr) / 2` along the film from the corner,
which puts the corner exactly at the finger.

To tune the feel, the spring and flick constants are at the top of
`PeelSimulation.swift`.

## Testing

```bash
swift test
```

## License

VitaView is available under the [MIT License](LICENSE).

## Credits

Interaction behavior is modeled on
[PS-Vita-Lock-Screen](https://github.com/Nycolazs/PS-Vita-Lock-Screen) for
Android by Nycolas (MIT License).

PlayStation and PS Vita are trademarks of Sony Interactive Entertainment. This
project is not affiliated with or endorsed by Sony.
