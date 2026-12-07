import SwiftUI

/// The look: soft grey background, white cards, black headings, colour in small accents.
enum Theme {
    /// Light grey in light mode, black in dark mode.
    static let background = Color(uiColor: .systemGroupedBackground)
    /// White in light mode, dark grey in dark mode.
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let track = Color(uiColor: .systemGray5)
}

extension Category {
    /// Icon / tick colour: the tile colour in light mode, a brighter version in dark mode.
    var glyph: Color {
        let base = UIColor(color)
        let bright: UIColor
        switch self {
        case .jobs: bright = UIColor(red: 0.45, green: 0.65, blue: 1.00, alpha: 1)
        case .quotes: bright = UIColor(red: 0.76, green: 0.56, blue: 1.00, alpha: 1)
        case .money: bright = UIColor(red: 0.36, green: 0.84, blue: 0.47, alpha: 1)
        case .admin: bright = UIColor(red: 0.72, green: 0.78, blue: 0.82, alpha: 1)
        case .personal: bright = UIColor(red: 1.00, green: 0.46, blue: 0.66, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? bright : base })
    }

    /// Pale wash of the tile colour, used behind icons and chips.
    var wash: Color { glyph.opacity(0.16) }
}

extension View {
    /// White rounded card with a soft shadow.
    func card(padding: CGFloat = 16, radius: CGFloat = 20) -> some View {
        self
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

/// Small rounded square with a coloured icon, like the Xero home tiles.
struct IconBadge: View {
    let systemName: String
    let color: Color
    var wash: Color? = nil
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.48, weight: .bold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(wash ?? color.opacity(0.13), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Ring that fills as today's tasks get ticked.
struct ProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 78

    private var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 9)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Color.hiVis, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: fraction)
            if total > 0 && done == total {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.32, weight: .heavy))
            } else {
                VStack(spacing: -2) {
                    Text("\(done)/\(total)")
                        .font(.system(size: size * 0.24, weight: .heavy, design: .rounded))
                    Text("done")
                        .font(.system(size: size * 0.14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) done today")
    }
}
