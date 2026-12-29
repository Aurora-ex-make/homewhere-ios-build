import SwiftUI
import UIKit

struct TtsSettingsSheet: View {
    @ObservedObject var voice: OfflineVoiceManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("离线语音播报")) {
                    Text("iOS 版语音播报使用系统内置 AVSpeechSynthesizer 中文语音（完全离线），并且使用媒体播放通道，手机打开静音键也能听到播报声音。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Button("点这里试听语音播报") {
                        voice.speak("语音播报已开启，钥匙放在客厅茶几上。")
                    }
                }
                Section(header: Text("本机可用的中文语音")) {
                    let voices = OfflineVoiceManager.installedChineseVoices
                    if voices.isEmpty {
                        Text("未检测到中文语音。可在 iPhone「设置 → 辅助功能 → 朗读内容 → 声音」中下载中文语音。")
                            .font(.footnote)
                    } else {
                        ForEach(voices, id: \.self) { v in
                            Text(v).font(.footnote)
                        }
                    }
                    Button("打开 iPhone 系统设置") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                Section(header: Text("关于离线语音识别")) {
                    Text("语音识别使用苹果 SFSpeechRecognizer，并强制 requiresOnDeviceRecognition = true，绝不把语音发到云端。若提示未安装中文离线听写模型，请到「设置 → 通用 → 键盘 → 听写语言」开启中文并下载离线语言包（仅下载需联网一次），之后录音识别可完全离线。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("语音设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
