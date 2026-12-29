import Foundation
import Speech
import AVFoundation

enum AnswerMode {
    case textOnly
    case voice
}

final class OfflineVoiceManager: NSObject, ObservableObject, SFSpeechRecognizerDelegate, AVSpeechSynthesizerDelegate {
    @Published var isListening: Bool = false
    @Published var partialText: String = ""
    @Published var statusMessage: String? = nil
    @Published var isSpeaking: Bool = false
    @Published var answerMode: AnswerMode = .voice {
        didSet { UserDefaults.standard.set(answerMode == .voice ? "voice" : "text", forKey: "answer_mode") }
    }

    var onSpeechRecognized: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let synthesizer = AVSpeechSynthesizer()
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var delivered = false
    private var accumulatedText = ""
    private var silenceTimer: Timer?
    private var lastTextChange = Date()

    override init() {
        super.init()
        synthesizer.delegate = self
        recognizer?.delegate = self
        answerMode = UserDefaults.standard.string(forKey: "answer_mode") == "text" ? .textOnly : .voice
    }

    // MARK: - 离线语音识别（强制仅本机识别，不走云端）

    func startListening() {
        guard !isListening else { return }
        stopSpeaking()
        guard let rec = recognizer else {
            statusMessage = "本机不支持中文语音识别服务，请使用文字输入。"
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if status != .authorized {
                    self.statusMessage = "语音识别权限未授予。请到 iPhone 设置 → 隐私与安全性 → 语音识别 开启后重试。"
                    return
                }
                self.requestMicPermission { granted in
                    DispatchQueue.main.async {
                        if granted { self.beginCapture(rec) }
                        else { self.statusMessage = "麦克风权限未授予。请到 iPhone 设置 → 隐私与安全性 → 麦克风 开启后重试。" }
                    }
                }
            }
        }
    }

    private func requestMicPermission(completion: @escaping (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in completion(granted) }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { granted in completion(granted) }
        }
    }

    private func beginCapture(_ rec: SFSpeechRecognizer) {
        guard rec.isAvailable else {
            statusMessage = "离线语音识别服务当前不可用（本机未开启听写或离线语音包未就绪）。仍可打字记录与查询。"
            return
        }
        if !rec.supportsOnDeviceRecognition {
            statusMessage = "本机尚未安装中文离线听写模型。请到 设置 → 通用 → 键盘 → 听写语言 开启中文并下载离线语言包（或去 设置 → 通用 → 传输或还原 → 下载语音数据），之后即可离线识别。本应用不会上传云端识别。"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            statusMessage = "音频会话启动失败：\(error.localizedDescription)"
            return
        }

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true
        request = req
        delivered = false
        accumulatedText = ""
        partialText = ""

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            req.append(buffer)
        }

        task = rec.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self = self, self.isListening, !self.delivered else { return }
                if let r = result {
                    let t = r.bestTranscription.formattedString.replacingOccurrences(of: " ", with: "")
                    if !t.isEmpty && t != self.accumulatedText {
                        self.accumulatedText = t
                        self.partialText = t
                        self.lastTextChange = Date()
                    }
                    if r.isFinal {
                        self.finishAndDeliver()
                        return
                    }
                }
                if let err = error {
                    if self.accumulatedText.isEmpty {
                        self.stopInternal()
                        self.statusMessage = "未听清或离线识别中断（\(err.localizedDescription)），请再试一次或打字。"
                    } else {
                        self.finishAndDeliver()
                    }
                }
            }
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
            isListening = true
            statusMessage = nil
            startSilenceWatchdog()
        } catch {
            stopInternal()
            statusMessage = "麦克风启动失败：\(error.localizedDescription)"
        }
    }

    private func startSilenceWatchdog() {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self, self.isListening else { return }
            if !self.accumulatedText.isEmpty && Date().timeIntervalSince(self.lastTextChange) > 1.4 {
                self.finishListening()
            }
        }
        RunLoop.main.add(silenceTimer!, forMode: .common)
    }

    func finishListening() {
        guard isListening else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self = self, !self.delivered else { return }
            self.finishAndDeliver()
        }
    }

    func cancelListening() {
        if isListening {
            task?.cancel()
            stopInternal()
        }
    }

    private func finishAndDeliver() {
        guard !delivered else { return }
        delivered = true
        let text = accumulatedText
        stopInternal()
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            statusMessage = "没有听清内容，请靠近麦克风大声一点再试。"
        } else {
            onSpeechRecognized?(text)
        }
    }

    private func stopInternal() {
        isListening = false
        silenceTimer?.invalidate()
        silenceTimer = nil
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.finish()
        task = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - 离线中文语音播报（AVSpeechSynthesizer，使用 .playback 绕过静音键）

    func speak(_ text: String) {
        let clean = text.replacingOccurrences(of: "[「」（）()·]", with: " ", options: .regularExpression)
        guard !clean.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch { }

        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: clean)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isSpeaking = true }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isSpeaking = false }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isSpeaking = false }
    }

    static var installedChineseVoices: [String] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("zh") }
            .map { "\($0.name)（\($0.language)）" }
    }
}
