import AVFoundation
import Speech
import SwiftUI

/// Turns your voice into text, on the phone.
@MainActor
final class SpeechRecognizer: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var isRecording = false
    @Published var problem: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-AU"))
        ?? SFSpeechRecognizer()
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func start() async {
        problem = nil
        transcript = ""

        guard await askPermission() else {
            problem = "Allow Microphone and Speech in Settings."
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            problem = "Voice isn't available right now."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true // stays on the phone
            }
            request.addsPunctuation = false
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            Self.feed(input, format: format, into: request)
            engine.prepare()
            try engine.start()
            isRecording = true

            task = Self.listen(recognizer, request: request) { [weak self] text, finished in
                guard let self else { return }
                if let text { self.transcript = text }
                if finished && self.isRecording { self.stopAudio() }
            }
        } catch {
            problem = "Mic didn't start. Try again."
            stopAudio()
        }
    }

    /// Stop listening. Returns what was heard.
    func stop() -> String {
        stopAudio()
        return transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // Audio and speech call back on background threads, so these two stay off the main actor.
    nonisolated private static func feed(_ input: AVAudioInputNode, format: AVAudioFormat,
                                         into request: SFSpeechAudioBufferRecognitionRequest) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func listen(
        _ recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        update: @escaping @MainActor (String?, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let finished = error != nil || (result?.isFinal ?? false)
            Task { @MainActor in update(text, finished) }
        }
    }

    private func askPermission() async -> Bool {
        let speech = await Self.speechAllowed()
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    nonisolated private static func speechAllowed() async -> Bool {
        await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }
}
