import SwiftUI

/// The five tiles that hold tasks. Each one is a list in Apple Reminders.
/// "Today" is not a category: it is a view across all of them.
enum Category: String, CaseIterable, Identifiable, Codable {
    case jobs, quotes, money, admin, personal

    var id: String { rawValue }

    /// Name on the tile, and the name of the list in Apple Reminders.
    var name: String {
        switch self {
        case .jobs: return "Jobs"
        case .quotes: return "Quotes"
        case .money: return "Money"
        case .admin: return "Admin"
        case .personal: return "Personal"
        }
    }

    var icon: String {
        switch self {
        case .jobs: return "hammer.fill"
        case .quotes: return "doc.text.fill"
        case .money: return "dollarsign.circle.fill"
        case .admin: return "folder.fill"
        case .personal: return "person.fill"
        }
    }

    /// Strong, dark colours so white text stays readable in full sun.
    var color: Color {
        switch self {
        case .jobs: return Color(red: 0.05, green: 0.30, blue: 0.62)     // deep blue
        case .quotes: return Color(red: 0.42, green: 0.11, blue: 0.60)   // purple
        case .money: return Color(red: 0.07, green: 0.42, blue: 0.16)    // green
        case .admin: return Color(red: 0.22, green: 0.28, blue: 0.31)    // slate
        case .personal: return Color(red: 0.68, green: 0.08, blue: 0.34) // raspberry
        }
    }

    /// Same colour, used for the list in the Reminders app.
    var cgColor: CGColor { UIColor(color).cgColor }
}

/// Hi-vis yellow for the Today tile, with black text on top.
extension Color {
    static let hiVis = Color(red: 1.0, green: 0.84, blue: 0.0)
}
