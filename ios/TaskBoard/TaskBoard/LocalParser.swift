import Foundation

/// Works out task / reminder, tile, title and time on the phone, with no internet and no key.
/// Used when there's no Claude key, or Claude can't be reached.
enum LocalParser {
    struct Result {
        var isReminder: Bool
        var tile: String        // Category raw value
        var title: String
        var day: Date
        var due: Date?
    }

    static func parse(_ spoken: String, now: Date = Date(), calendar: Calendar = .current) -> Result {
        // Aussie words the date reader doesn't know.
        var text = " " + spoken.trimmingCharacters(in: .whitespacesAndNewlines) + " "
        let swaps = [
            (" this arvo ", " today at 3pm "), (" arvo ", " 3pm "),
            (" first thing ", " 7am "), (" tonight ", " today at 7pm "),
            (" midday ", " 12pm "), (" noon ", " 12pm "),
            (" tomoz ", " tomorrow "), (" tmrw ", " tomorrow "),
        ]
        for (from, to) in swaps {
            text = text.replacingOccurrences(of: from, with: to, options: .caseInsensitive)
        }
        text = text.trimmingCharacters(in: .whitespaces)

        var day = calendar.startOfDay(for: now)
        var due: Date?
        var foundDate = false
        var rest = text

        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
           let match = detector.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           var date = match.date,
           let range = Range(match.range, in: text) {
            foundDate = true
            let said = String(text[range])
            if hasTime(said) {
                // "at 3" with no am/pm means 3pm, not 3am.
                let hour = calendar.component(.hour, from: date)
                if !saysAmPm(said) && hour < 7 { date = date.addingTimeInterval(12 * 3600) }
                due = date
            }
            day = calendar.startOfDay(for: date)
            rest.removeSubrange(range)
        }

        let lower = spoken.lowercased()
        return Result(
            isReminder: foundDate || lower.contains("remind"),
            tile: tile(for: lower),
            title: title(from: rest),
            day: day,
            due: due
        )
    }

    // MARK: - Time

    private static func hasTime(_ s: String) -> Bool {
        let pattern = #"(\d{1,2}(:\d{2})?\s*(am|pm|a\.m\.|p\.m\.))|(\d{1,2}:\d{2})|(o'?clock)|(\bat\s+\d{1,2}\b)"#
        return s.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func saysAmPm(_ s: String) -> Bool {
        s.range(of: #"\d\s*(am|pm|a\.m\.|p\.m\.)"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    // MARK: - Title

    private static let leadIns = [
        "remind me to ", "remind me about ", "remind me ", "reminder to ", "reminder ",
        "i need to ", "i've got to ", "ive got to ", "i have to ", "i gotta ", "need to ",
        "don't forget to ", "dont forget to ", "please ", "can you ", "add ", "to ",
    ]
    private static let tailWords: Set<String> = ["on", "at", "by", "for", "this", "next", "the", "in", "and", "about"]

    private static func title(from raw: String) -> String {
        var t = raw.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        var changed = true
        while changed {
            changed = false
            for lead in leadIns where t.lowercased().hasPrefix(lead) {
                t = String(t.dropFirst(lead.count)).trimmingCharacters(in: .whitespaces)
                changed = true
            }
        }
        var words = t.split(separator: " ").map(String.init)
        while let last = words.last, tailWords.contains(last.lowercased()) { words.removeLast() }
        if words.count > 8 { words = Array(words.prefix(8)) }
        t = words.joined(separator: " ")
        guard let first = t.first else { return "New task" }
        return first.uppercased() + t.dropFirst()
    }

    // MARK: - Tile

    private static let rules: [(tile: String, exact: Set<String>, stems: [String])] = [
        ("quotes", ["quote", "quotes"], ["quot", "estimat", "measure", "pricing", "tender"]),
        ("money", ["bas", "tax", "pay", "paid", "super", "bill", "bills", "owe", "owes", "cash"],
                  ["invoic", "payment", "bank", "xero", "money", "chase", "chasing", "debt", "refund", "deposit", "wage"]),
        ("admin", ["rego", "form", "forms", "admin"],
                  ["licen", "insur", "registr", "email", "paperwork", "renew", "permit", "certif", "swms", "subscri", "accountant"]),
        ("personal", ["mum", "dad", "kid", "kids", "wife", "gym", "vet", "home", "son", "daughter"],
                  ["husband", "partner", "footy", "dentist", "doctor", "birthday", "dinner", "family", "school", "haircut", "anniversary"]),
    ]

    private static func tile(for lower: String) -> String {
        let words = lower.split { !$0.isLetter && $0 != "'" }.map(String.init)
        for rule in rules {
            for w in words where rule.exact.contains(w) || rule.stems.contains(where: { w.hasPrefix($0) }) {
                return rule.tile
            }
        }
        return "jobs"
    }
}
