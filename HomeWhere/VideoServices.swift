import Foundation
import Speech

private final class OnceFlag {
    var done = false
    let lock = NSLock()
    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if done { return false }
        done = true
        return true
    }
}

final class VideoTranscriber {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))

    func transcribe(videoURL: URL, completion: @escaping (String?) -> Void) {
        guard let rec = recognizer, rec.isAvailable else {
            completion(nil)
            return
        }
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            DispatchQueue.main.async {
                if !rec.supportsOnDeviceRecognition {
                    completion(nil)
                    return
                }
                let request = SFSpeechURLRecognitionRequest(url: videoURL)
                request.requiresOnDeviceRecognition = true
                request.shouldReportPartialResults = false
                let once = OnceFlag()
                _ = rec.recognitionTask(with: request) { result, error in
                    if let r = result, r.isFinal {
                        guard once.claim() else { return }
                        let text = r.bestTranscription.formattedString
                        DispatchQueue.main.async { completion(text) }
                    } else if error != nil {
                        guard once.claim() else { return }
                        DispatchQueue.main.async { completion(nil) }
                    }
                }
            }
        }
    }
}
