// Run on the build Mac: the parser file + this file, joined, with `swift`.
import Foundation

struct Expect { let said: String; let reminder: Bool; let tile: String; let title: String; let hasTime: Bool }
let cases = [
    Expect(said: "Remind me to call Marie Tuesday at 8am", reminder: true, tile: "jobs", title: "Call Marie", hasTime: true),
    Expect(said: "Order timber for the Smith deck", reminder: false, tile: "jobs", title: "Order timber for the Smith deck", hasTime: false),
    Expect(said: "Chase the Jones invoice tomorrow at 3pm", reminder: true, tile: "money", title: "Chase the Jones invoice", hasTime: true),
    Expect(said: "Quote bathroom reno on Friday", reminder: true, tile: "quotes", title: "Quote bathroom reno", hasTime: false),
    Expect(said: "Kids footy Saturday at 9", reminder: true, tile: "personal", title: "Kids footy", hasTime: true),
    Expect(said: "Renew ute rego", reminder: false, tile: "admin", title: "Renew ute rego", hasTime: false),
    Expect(said: "remind me to pay the super this arvo", reminder: true, tile: "money", title: "Pay the super", hasTime: true),
]
var failed = 0
let f = DateFormatter(); f.dateFormat = "EEE d MMM h:mma"
for c in cases {
    let r = LocalParser.parse(c.said)
    let ok = r.isReminder == c.reminder && r.tile == c.tile && r.title == c.title && (r.due != nil) == c.hasTime
    if !ok { failed += 1 }
    print(ok ? "PASS" : "FAIL", "|", c.said, "→", r.isReminder ? "reminder" : "task", r.tile, "|", r.title, "|", r.due.map { f.string(from: $0) } ?? "no time", "| day", f.string(from: r.day))
}
print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
