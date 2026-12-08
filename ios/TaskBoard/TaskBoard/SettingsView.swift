import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var keyText = ""
    @State private var hasKey = Keychain.apiKey != nil

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if hasKey {
                        Label("Key saved", systemImage: "checkmark.seal.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.green)
                        Button("Remove key", role: .destructive) {
                            Keychain.deleteKey()
                            hasKey = false
                        }
                        .font(.system(size: 20, weight: .semibold))
                    } else {
                        Link(destination: URL(string: "https://console.anthropic.com/settings/keys")!) {
                            Label("Get a key", systemImage: "key.fill")
                        }
                        .font(.system(size: 20, weight: .bold))
                        SecureField("Paste key here", text: $keyText)
                            .font(.system(size: 20))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            if let clip = UIPasteboard.general.string { keyText = clip }
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                        }
                        .font(.system(size: 20, weight: .semibold))
                        Button("Save key") {
                            if Keychain.save(apiKey: keyText) {
                                keyText = ""
                                hasKey = Keychain.apiKey != nil
                            }
                        }
                        .font(.system(size: 20, weight: .bold))
                        .disabled(keyText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Claude key (optional)").font(.headline)
                } footer: {
                    Text("Optional. Talk already works without a key. A key lets Claude understand longer, messier sentences. Tap Get a key → Create Key → Copy, then Paste and Save key here.")
                }

                Section {
                    Label(
                        AlarmScheduler.isAvailable ? "Alarms on" : "Alarms need iOS 26",
                        systemImage: AlarmScheduler.isAvailable ? "alarm.fill" : "alarm"
                    )
                    .font(.system(size: 20, weight: .semibold))
                    if !AlarmScheduler.isAvailable {
                        Text("Until then, reminders still alert you through Apple Reminders.")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Alarms").font(.headline)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 20, weight: .bold))
                }
            }
        }
    }
}
