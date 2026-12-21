import AVFoundation
import Foundation
import NaturalLanguage
import Speech

struct MagicSummary: Equatable {
    var headline: String
    var bullets: [String]
    var language: String
}

enum MagicEngine {
    static func combinedText(page: Page) -> String {
        [page.title, page.text, page.transcription, page.scannedNote]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
    }

    static func summarize(page: Page) -> MagicSummary {
        let raw = combinedText(page: page)
        let sentences = splitSentences(raw)
        let bullets = keyPoints(from: raw)
        let headline = sentences.first.map { String($0.prefix(90)) } ?? page.title
        let lang = NLLanguageRecognizer.dominantLanguage(for: raw)?.rawValue ?? "en"
        return MagicSummary(headline: headline, bullets: bullets, language: lang)
    }

    static func answer(question: String, page: Page) -> String {
        let q = question.lowercased()
        let corpus = combinedText(page: page)
        let sentences = splitSentences(corpus)
        guard !sentences.isEmpty else { return "This page is still empty." }
        let scored = sentences.map { s -> (String, Int) in
            let words = q.split { !$0.isLetter && !$0.isNumber }
            let hit = words.filter { s.lowercased().contains($0) }.count
            return (s, hit)
        }
        .sorted { $0.1 > $1.1 }
        if let best = scored.first, best.1 > 0 {
            return best.0
        }
        return sentences.prefix(2).joined(separator: " ")
    }

    static func translate(page: Page, to code: String) -> String {
        let source = combinedText(page: page)
        if code == "source" { return source }
        return source
            .split(separator: "\n")
            .map { translateLine(String($0), to: code) }
            .joined(separator: "\n")
    }

    static func flashcards(page: Page) -> [Flashcard] {
        keyPoints(from: combinedText(page: page)).enumerated().map { idx, point in
            let parts = point.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                return Flashcard(front: parts[0].trimmingCharacters(in: .whitespaces), back: parts[1].trimmingCharacters(in: .whitespaces))
            }
            return Flashcard(front: "Point \(idx + 1)", back: point)
        }
    }

    private static func keyPoints(from raw: String) -> [String] {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let bullets = lines.filter { $0.hasPrefix("-") || $0.hasPrefix("•") }
            .map { $0.drop(while: { $0 == "-" || $0 == "•" || $0 == " " }) }
            .map(String.init)
        if !bullets.isEmpty { return Array(bullets.prefix(8)) }
        return Array(splitSentences(raw).prefix(5))
    }

    private static func splitSentences(_ raw: String) -> [String] {
        var result: [String] = []
        raw.enumerateSubstrings(in: raw.startIndex..., options: .bySentences) { sub, _, _, _ in
            if let s = sub?.trimmingCharacters(in: .whitespacesAndNewlines), s.count > 12 {
                result.append(s)
            }
        }
        return result
    }

    private static let glossary: [String: [String: String]] = [
        "zh-Hant": [
            "canvas": "畫布",
            "paper": "紙張",
            "summary": "摘要",
            "flashcards": "閃卡",
            "voice": "語音",
            "table": "表格",
            "chart": "圖表",
            "document": "文件",
            "handwriting": "手寫",
            "on device": "裝置端",
        ],
        "ja": [
            "canvas": "キャンバス",
            "paper": "用紙",
            "summary": "要約",
            "flashcards": "フラッシュカード",
            "voice": "音声",
            "table": "表",
            "chart": "チャート",
        ],
        "es": [
            "canvas": "lienzo",
            "paper": "papel",
            "summary": "resumen",
            "flashcards": "tarjetas",
            "voice": "voz",
            "table": "tabla",
            "chart": "gráfico",
        ],
        "fr": [
            "canvas": "canevas",
            "paper": "papier",
            "summary": "résumé",
            "flashcards": "cartes",
            "voice": "voix",
        ],
    ]

    private static func translateLine(_ line: String, to code: String) -> String {
        guard let dict = glossary[code] else { return line }
        var out = line
        for (en, local) in dict {
            out = out.replacingOccurrences(of: en, with: local, options: .caseInsensitive)
        }
        return out
    }
}

@MainActor
final class SpeechTranscriber: ObservableObject {
    @Published var isRecording = false
    @Published var liveText = ""
    @Published var errorMessage: String?

    private let audio = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale.current)

    func toggle() {
        if isRecording { stop() } else { start() }
    }

    func start() {
        errorMessage = nil
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else {
                    self.errorMessage = "Speech recognition is not authorized on this device."
                    return
                }
                self.beginSession()
            }
        }
    }

    private func beginSession() {
        request = SFSpeechAudioBufferRecognitionRequest()
        request?.shouldReportPartialResults = true
        request?.requiresOnDeviceRecognition = true

        let input = audio.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }

        audio.prepare()
        do {
            try AVAudioSession.sharedInstance().setCategory(.record, mode: .measurement, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
            try audio.start()
        } catch {
            errorMessage = "Microphone is unavailable here. Use a physical iPhone or iPad."
            return
        }

        guard let request else { return }
        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            if let result {
                self?.liveText = result.bestTranscription.formattedString
            }
            if error != nil {
                self?.stop()
            }
        }
        isRecording = true
    }

    func stop() {
        audio.stop()
        audio.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}
