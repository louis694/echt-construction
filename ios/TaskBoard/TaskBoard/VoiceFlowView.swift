import SwiftUI

/// Talk → Claude works it out → one confirm screen → Save.
struct VoiceFlowView: View {
    @EnvironmentObject private var store: ReminderStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var speech = SpeechRecognizer()

    enum Phase { case listening, thinking, confirm, failed(String) }

    @State private var phase: Phase = .listening
    @State private var heard = ""
    @State private var showSettings = false

    // The draft being confirmed.
    @State private var title = ""
    @State private var category: Category = .jobs
    @State private var isReminder = false
    @State private var due: Date?
    @State private var day = Date()
    @State private var needsTime = false
    @State private var pickedTime = Date()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 24, weight: .heavy))
                        .frame(width: 56, height: 56)
                }
                .accessibilityLabel("Cancel")
                Spacer()
            }
            .padding(.horizontal, 8)

            switch phase {
            case .listening: listening
            case .thinking: thinking
            case .confirm: confirm
            case .failed(let why): failed(why)
            }
        }
        .foregroundStyle(.primary)
        .task { await begin() }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    // MARK: Listening

    private var listening: some View {
        VStack(spacing: 24) {
            Spacer()
            Text(speech.transcript.isEmpty ? "Listening…" : speech.transcript)
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            if speech.transcript.isEmpty {
                Text("\u{201C}Remind me to call Marie Tuesday 8am\u{201D}")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            Spacer()
            Button { finishListening() } label: {
                VStack(spacing: 6) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 50, weight: .heavy))
                    Text("Done")
                        .font(.system(size: 24, weight: .heavy))
                }
                .foregroundStyle(.white)
                .frame(width: 170, height: 170)
                .background(Color.red, in: Circle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 40)
        }
    }

    // MARK: Thinking

    private var thinking: some View {
        VStack(spacing: 24) {
            Spacer()
            ProgressView()
                .scaleEffect(2.2)
            Text(heard)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
    }

    // MARK: Confirm

    private var confirm: some View {
        VStack(alignment: .leading, spacing: 18) {
            TextField("Title", text: $title, axis: .vertical)
                .font(.system(size: 34, weight: .heavy))
                .lineLimit(1...3)

            if isReminder {
                if needsTime {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("What time?")
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundStyle(.red)
                        DatePicker("", selection: $pickedTime, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxHeight: 180)
                            .clipped()
                            .environment(\.locale, Locale(identifier: "en_AU"))
                    }
                } else if let due {
                    Button {
                        pickedTime = due
                        needsTime = true
                    } label: {
                        Label(When.short(due), systemImage: "alarm.fill")
                            .font(.system(size: 30, weight: .heavy))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    isReminder = true
                    pickedTime = TimePickerSheet.nextHour()
                    needsTime = true
                } label: {
                    Label("Add time", systemImage: "alarm")
                        .font(.system(size: 22, weight: .bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            TilePicker(selected: $category)

            Spacer(minLength: 0)

            BigSaveButton(label: saveLabel, enabled: !title.trimmingCharacters(in: .whitespaces).isEmpty) {
                save()
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }

    private var saveLabel: String {
        guard isReminder else { return "Save" }
        let when = needsTime ? pickedTime : (due ?? pickedTime)
        return "Save – \(When.short(when))"
    }

    // MARK: Failed

    private func failed(_ why: String) -> some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60, weight: .bold))
                .foregroundStyle(.orange)
            Text(why)
                .font(.system(size: 26, weight: .heavy))
                .multilineTextAlignment(.center)
            if !heard.isEmpty {
                Text("\u{201C}\(heard)\u{201D}")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            if Keychain.apiKey == nil {
                BigSaveButton(label: "Settings") { showSettings = true }
            }
            BigSaveButton(label: "Try again") { Task { await begin() } }
            if !heard.isEmpty {
                // No signal on site? Keep what you said as a plain task.
                Button("Save as task") {
                    Task {
                        await store.addTask(title: heard, to: .jobs)
                        close()
                    }
                }
                .font(.system(size: 22, weight: .bold))
                .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    // MARK: Steps

    private func begin() async {
        heard = ""
        if let sample = DemoMode.confirmSample {
            let tuesday8 = Calendar.current.nextDate(
                after: Date(), matching: DateComponents(hour: 8, minute: 0, weekday: 3),
                matchingPolicy: .nextTime) ?? Date()
            title = "Call Marie"
            category = .jobs
            isReminder = true
            due = sample == "time" ? tuesday8 : nil
            needsTime = sample != "time"
            pickedTime = needsTime ? defaultTime(on: tuesday8) : tuesday8
            phase = .confirm
            return
        }
        guard Keychain.apiKey != nil else {
            phase = .failed(ParseError.noKey.errorDescription ?? "")
            return
        }
        phase = .listening
        await speech.start()
        if let problem = speech.problem { phase = .failed(problem) }
    }

    private func finishListening() {
        heard = speech.stop()
        guard !heard.isEmpty else {
            phase = .failed("Didn't hear anything.")
            return
        }
        phase = .thinking
        Task {
            do {
                let parsed = try await ClaudeParser.parse(heard)
                title = parsed.title
                category = parsed.category
                isReminder = parsed.isReminder
                day = parsed.day
                due = parsed.due
                // Hard rule: a reminder needs a time in the future. If not, ask.
                if parsed.isReminder, parsed.due.map({ $0 <= Date() }) ?? true {
                    needsTime = true
                    pickedTime = defaultTime(on: parsed.day)
                } else {
                    needsTime = false
                }
                phase = .confirm
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func save() {
        let finalTitle = title
        let cat = category
        if isReminder {
            guard let when = needsTime ? pickedTime : due else { return }
            Task {
                await store.addReminder(title: finalTitle, to: cat, at: when)
                close()
            }
        } else {
            Task {
                await store.addTask(title: finalTitle, to: cat)
                close()
            }
        }
    }

    private func close() {
        if speech.isRecording { _ = speech.stop() }
        dismiss()
    }

    /// Today → next whole hour. Another day → 8:00am that day.
    private func defaultTime(on day: Date) -> Date {
        let cal = Calendar.current
        if cal.isDateInToday(day) || day < Date() { return TimePickerSheet.nextHour() }
        return cal.date(bySettingHour: 8, minute: 0, second: 0, of: day) ?? TimePickerSheet.nextHour()
    }
}

/// Five big tile buttons. Tap one to choose where it goes.
struct TilePicker: View {
    @Binding var selected: Category
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Category.allCases) { cat in
                let isOn = selected == cat
                Button { selected = cat } label: {
                    HStack(spacing: 10) {
                        IconBadge(systemName: cat.icon, color: cat.color, wash: cat.wash, size: 32)
                        Text(cat.name)
                            .font(.system(size: 17, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        if isOn {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(cat.color)
                        }
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(isOn ? cat.wash : Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isOn ? cat.color : Color(uiColor: .separator), lineWidth: isOn ? 2.5 : 1)
                    )
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
