import SwiftUI

extension View {
    /// Covers this view with a film that the user peels off from one corner,
    /// like the PlayStation Vita lock screen.
    ///
    /// ```swift
    /// HomeScreen()
    ///     .peelableFilm(isPeeled: $isUnlocked) {
    ///         LockScreenArtwork()
    ///     }
    /// ```
    ///
    /// The film matches the size of this view and blocks touches to it until
    /// peeled off. While being peeled, the film may extend past the view's bounds.
    ///
    /// - Parameters:
    ///   - isPeeled: Becomes `true` once the user has peeled the film off. Set it
    ///     to `true` to peel the film away in code, or `false` to lay it back down.
    ///   - configuration: Appearance and feel of the film.
    ///   - film: The artwork on the front of the film. It is rendered through a
    ///     shader, so it must be pure SwiftUI: views backed by UIKit or AppKit
    ///     (maps, web views, video players) will not appear.
    public func peelableFilm<Film: View>(
        isPeeled: Binding<Bool>,
        configuration: PeelConfiguration = PeelConfiguration(),
        @ViewBuilder film: () -> Film
    ) -> some View {
        modifier(PeelableFilmModifier(isPeeled: isPeeled, configuration: configuration, film: film()))
    }

    /// Covers this view with a peelable film that manages its own state.
    /// Once peeled off, it stays off for the lifetime of the view.
    ///
    /// - Parameters:
    ///   - configuration: Appearance and feel of the film.
    ///   - onPeel: Called once the film has been peeled off.
    ///   - film: The artwork on the front of the film.
    public func peelableFilm<Film: View>(
        configuration: PeelConfiguration = PeelConfiguration(),
        onPeel: @escaping () -> Void = {},
        @ViewBuilder film: () -> Film
    ) -> some View {
        modifier(SelfManagedFilmModifier(configuration: configuration, onPeel: onPeel, film: film()))
    }
}

private struct SelfManagedFilmModifier<Film: View>: ViewModifier {
    let configuration: PeelConfiguration
    let onPeel: () -> Void
    let film: Film

    @State private var isPeeled = false

    func body(content: Content) -> some View {
        content
            .modifier(PeelableFilmModifier(isPeeled: $isPeeled, configuration: configuration, film: film))
            .onChange(of: isPeeled) { _, peeled in
                if peeled { onPeel() }
            }
    }
}

struct PeelableFilmModifier<Film: View>: ViewModifier {
    @Binding var isPeeled: Bool
    let configuration: PeelConfiguration
    let film: Film

    func body(content: Content) -> some View {
        content
            // VoiceOver should not reach what the film is covering.
            .accessibilityHidden(!isPeeled)
            .overlay {
                GeometryReader { proxy in
                    PeelFilmView(
                        isPeeled: $isPeeled,
                        configuration: configuration,
                        size: proxy.size,
                        film: film
                    )
                }
            }
    }
}
