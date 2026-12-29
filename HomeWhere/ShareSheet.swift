import SwiftUI
import AVFoundation
import AVKit

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct VideoPlaybackSheet: View {
    let url: URL
    let titleText: String
    let transcript: String
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer? = nil

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("← 返回") { dismiss() }
                Spacer()
            }
            .padding(.horizontal)
            if let p = player {
                VideoPlayer(player: p)
                    .frame(maxHeight: .infinity)
            } else {
                ProgressView("正在加载视频…")
                    .frame(maxHeight: .infinity)
            }
            Text(transcript.isEmpty ? titleText : "\(titleText)\n识别原话：\(transcript)")
                .font(.subheadline)
                .foregroundColor(Color(hex: 0xF6F2EA))
                .padding(.horizontal)
            Spacer(minLength: 8)
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear {
            let p = AVPlayer(url: url)
            player = p
            p.play()
        }
        .onDisappear { player?.pause() }
    }
}
