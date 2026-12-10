import SwiftUI
import VitaView

@main
struct VitaViewDemoApp: App {
    var body: some Scene {
        WindowGroup {
            DemoView()
        }
    }
}

struct DemoView: View {
    @State private var isUnlocked = false

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.06).ignoresSafeArea()

            // Inset like the Vita's start screen, so the lifted corner clears the
            // device's rounded display and the system's edge gestures.
            HomeScreen { isUnlocked = false }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .circular))
                .peelableFilm(isPeeled: $isUnlocked) {
                    LockScreen()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
        }
        .preferredColorScheme(.dark)
    }
}

/// What is underneath the film.
struct HomeScreen: View {
    var lock: () -> Void

    private let apps: [(String, String, Color)] = [
        ("Browser", "globe", .blue),
        ("Music", "music.note", .orange),
        ("Photos", "photo", .pink),
        ("Friends", "person.2.fill", .green),
        ("Trophies", "trophy.fill", .yellow),
        ("Store", "bag.fill", .cyan),
        ("Messages", "message.fill", .mint),
        ("Settings", "gearshape.fill", .gray),
        ("Camera", "camera.fill", .purple),
    ]

    var body: some View {
        VStack(spacing: 40) {
            Spacer()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 28) {
                ForEach(apps, id: \.0) { name, symbol, color in
                    VStack(spacing: 8) {
                        Image(systemName: symbol)
                            .font(.title)
                            .foregroundStyle(.white)
                            .frame(width: 72, height: 72)
                            .background(color.gradient, in: Circle())
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(.horizontal)
            Spacer()
            Button("Lock", systemImage: "lock.fill", action: lock)
                .buttonStyle(.borderedProminent)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.09, blue: 0.21), Color(red: 0, green: 0.45, blue: 0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

/// The artwork printed on the film.
struct LockScreen: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [Color(red: 0.13, green: 0.14, blue: 0.17), Color(red: 0.03, green: 0.03, blue: 0.04)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.date, format: .dateTime.month(.wide).day().weekday(.wide))
                        .font(.title3)
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 76, weight: .thin))
                }
                .foregroundStyle(.white)
                .padding(24)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .circular)
                .strokeBorder(.white.opacity(0.4), lineWidth: 1.5)
        }
    }
}

#Preview {
    DemoView()
}
