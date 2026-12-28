import Foundation
import AVFoundation
import Observation

// MARK: - Native Offline TTS Service (spec.md §5.4)

public struct VoiceOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let language: String
    public let qualityLabel: String

    public init(id: String, name: String, language: String, qualityLabel: String) {
        self.id = id
        self.name = name
        self.language = language
        self.qualityLabel = qualityLabel
    }
}

@MainActor
@Observable
public final class TTSService: NSObject {
    public private(set) var isSpeaking: Bool = false
    public private(set) var activeUtteranceId: String?

    private let synthesizer: AVSpeechSynthesizer
    private var activeUtteranceObjectId: ObjectIdentifier?

    public override init() {
        self.synthesizer = AVSpeechSynthesizer()
        super.init()
        self.synthesizer.delegate = self
    }

    /// Speaks English text immediately, stopping any active speech first (audio exclusivity).
    public func speak(
        text: String,
        rateMultiplier: Double = 1.0,
        preferredVoiceId: String? = nil,
        utteranceId: String? = nil
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Toggle off if tapping the exact currently playing utterance
        if isSpeaking, let utteranceId, activeUtteranceId == utteranceId {
            stop()
            return
        }

        configureAudioSessionIfNeeded()
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = resolveVoice(preferredVoiceId: preferredVoiceId)
        utterance.rate = Self.speechRate(forMultiplier: rateMultiplier)
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.02

        activeUtteranceObjectId = ObjectIdentifier(utterance)
        activeUtteranceId = utteranceId ?? trimmed
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    public func stop() {
        activeUtteranceObjectId = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        activeUtteranceId = nil
    }

    internal func handleUtteranceEnded(objectId: ObjectIdentifier) {
        guard activeUtteranceObjectId == objectId else { return }
        activeUtteranceObjectId = nil
        isSpeaking = false
        activeUtteranceId = nil
    }

    public static func speechRate(forMultiplier multiplier: Double) -> Float {
        let base = AVSpeechUtteranceDefaultSpeechRate
        let raw = base * Float(multiplier)
        return min(AVSpeechUtteranceMaximumSpeechRate, max(AVSpeechUtteranceMinimumSpeechRate, raw))
    }

    public func availableEnglishVoices() -> [VoiceOption] {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix("en") }

        let sorted = voices.sorted { lhs, rhs in
            let lUS = lhs.language.lowercased() == "en-us"
            let rUS = rhs.language.lowercased() == "en-us"
            if lUS != rUS { return lUS }
            if lhs.quality.rawValue != rhs.quality.rawValue {
                return lhs.quality.rawValue > rhs.quality.rawValue
            }
            return lhs.name < rhs.name
        }

        return sorted.map { voice in
            let quality: String
            switch voice.quality {
            case .premium: quality = "Premium"
            case .enhanced: quality = "Enhanced"
            default: quality = "Default"
            }
            return VoiceOption(
                id: voice.identifier,
                name: voice.name,
                language: voice.language,
                qualityLabel: quality
            )
        }
    }

    private func resolveVoice(preferredVoiceId: String?) -> AVSpeechSynthesisVoice? {
        if let preferredVoiceId,
           let exact = AVSpeechSynthesisVoice(identifier: preferredVoiceId) {
            return exact
        }

        let enUSVoices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased() == "en-us" }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }

        if let best = enUSVoices.first {
            return best
        }
        return AVSpeechSynthesisVoice(language: "en-US")
    }

    private func configureAudioSessionIfNeeded() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true, options: [])
        } catch {
            // Audio session configuration can fail on Simulator/unusual audio routes; continue gracefully.
        }
        #endif
    }
}

extension TTSService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let finishedId = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            self?.handleUtteranceEnded(objectId: finishedId)
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let cancelledId = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            self?.handleUtteranceEnded(objectId: cancelledId)
        }
    }
}
