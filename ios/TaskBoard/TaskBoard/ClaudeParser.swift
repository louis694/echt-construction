import Foundation

/// What Claude worked out from what you said.
struct ParsedVoice {
    var isReminder: Bool
    var category: Category
    var title: String
    /// The day you said (or today if you said none). Always set.
    var day: Date
    /// The full date and time, only if you said a time.
    var due: Date?
}

enum ParseError: LocalizedError {
    case noKey, badKey, offline, failed(String)

    var errorDescription: String? {
        switch self {
        case .noKey: return "Add your Claude key in Settings."
        case .badKey: return "Claude key not working. Check Settings."
        case .offline: return "No signal. Try again, or type it."
        case .failed(let why): return why
        }
    }
}

/// Sends the words you spoke to Claude (claude-haiku-5-5) and gets back
/// task or reminder, which tile, a short title, and the date and time.
enum ClaudeParser {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let model = "claude-haiku-5-5"

    private static let system = """
    You turn a tradie's spoken note into one task or reminder for their phone.

    Return:
    - kind: "reminder" if they gave a date or time, or said "remind me". Otherwise "task".
    - tile: the best fit.
      jobs = site work, materials, clients' jobs, calling clients about a job.
      quotes = pricing, estimates, site measures for a quote, following up quotes.
      money = invoices, payments, chasing money, bills, tax, BAS, super, bank.
      admin = paperwork, licences, insurance, rego, ordering for the business, emails.
      personal = family, health, home, anything not business.
    - title: short, like a sticky note. Start with a verb. Drop "remind me to". Keep names. Max 6 words. Example: "Call Marie".
    - date: "YYYY-MM-DD" if they said a day, else "". Resolve words like "Tuesday" to the next one coming up; "today" and "tomorrow" relative to now. If they name today's weekday, use today only if the time is still ahead, else next week.
    - time: "HH:mm" in 24-hour time if they said a time, else "". "8" with no am/pm means the next sensible work hour (8 = 08:00, 3 = 15:00). "Arvo" = 15:00, "morning" = 08:00, "lunch" = 12:00, "tonight" = 19:00, "first thing" = 07:00.
    """

    private static let schema: [String: Any] = [
        "type": "object",
        "properties": [
            "kind": ["type": "string", "enum": ["task", "reminder"]] as [String: Any],
            "tile": ["type": "string", "enum": Category.allCases.map(\.rawValue)] as [String: Any],
            "title": ["type": "string"],
            "date": ["type": "string", "description": "YYYY-MM-DD or empty"],
            "time": ["type": "string", "description": "HH:mm (24h) or empty"],
        ] as [String: Any],
        "required": ["kind", "tile", "title", "date", "time"],
        "additionalProperties": false,
    ]

    /// Claude if there's a key and it answers; otherwise the phone's own reader.
    /// Never fails, so Talk always works.
    static func parse(_ spoken: String) async -> ParsedVoice {
        guard Keychain.apiKey != nil else { return local(spoken) }
        do {
            return try await parseWithClaude(spoken)
        } catch {
            return local(spoken)
        }
    }

    static func local(_ spoken: String) -> ParsedVoice {
        let r = LocalParser.parse(spoken)
        return ParsedVoice(
            isReminder: r.isReminder,
            category: Category(rawValue: r.tile) ?? .jobs,
            title: r.title,
            day: r.day,
            due: r.due
        )
    }

    static func parseWithClaude(_ spoken: String) async throws -> ParsedVoice {
        guard let key = Keychain.apiKey else { throw ParseError.noKey }

        let now = Date()
        let nowText: String = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_AU")
            f.dateFormat = "EEEE yyyy-MM-dd HH:mm"
            return f.string(from: now)
        }()

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "system": system,
            "output_config": [
                "effort": "low",
                "format": ["type": "json_schema", "schema": schema] as [String: Any],
            ] as [String: Any],
            "messages": [
                ["role": "user",
                 "content": "Now: \(nowText) (\(TimeZone.current.identifier)).\nThey said: \"\(spoken)\""] as [String: Any],
            ] as [[String: Any]],
        ]

        var request = URLRequest(url: endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch {
            throw ParseError.offline
        }
        let (data, response) = result

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 || status == 403 { throw ParseError.badKey }
        guard status == 200 else {
            throw ParseError.failed("Claude is busy (\(status)). Try again, or type it.")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ParseError.failed("Didn't understand. Try again.")
        }
        if json["stop_reason"] as? String == "refusal" {
            throw ParseError.failed("Claude couldn't do that one. Type it instead.")
        }
        // The answer is in the text block. There may be other blocks first, so look by type.
        let blocks = json["content"] as? [[String: Any]] ?? []
        guard let text = blocks.first(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let answer = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: String]
        else {
            throw ParseError.failed("Didn't understand. Try again.")
        }

        return build(from: answer, now: now)
    }

    private static func build(from a: [String: String], now: Date) -> ParsedVoice {
        let cal = Calendar.current
        let category = Category(rawValue: a["tile"] ?? "") ?? .jobs
        var title = (a["title"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty { title = "New task" }

        var day = cal.startOfDay(for: now)
        if let d = a["date"], !d.isEmpty {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            if let parsed = f.date(from: d) { day = cal.startOfDay(for: parsed) }
        }

        var due: Date?
        if let t = a["time"], !t.isEmpty {
            let parts = t.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2 {
                due = cal.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
            }
        }

        let hasDate = !(a["date"] ?? "").isEmpty
        let isReminder = a["kind"] == "reminder" || hasDate || due != nil
        return ParsedVoice(isReminder: isReminder, category: category, title: title, day: day, due: due)
    }
}
