import SwiftUI
import UniformTypeIdentifiers

enum ActiveSheet: Identifiable {
    case manualAdd
    case editItem(ItemRecord)
    case confirmVideo(VideoRecord)
    case videoPlayer(VideoRecord)
    case ttsSettings
    case share(URL)

    var id: String {
        switch self {
        case .manualAdd: return "manualAdd"
        case .editItem(let i): return "edit_\(i.id)_\(i.updatedAt.timeIntervalSince1970)"
        case .confirmVideo(let v): return "confirm_\(v.id)"
        case .videoPlayer(let v): return "player_\(v.id)"
        case .ttsSettings: return "ttsSettings"
        case .share(let url): return "share_\(url.lastPathComponent)"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: ItemStore
    @EnvironmentObject var voice: OfflineVoiceManager

    @State private var mainTab: Int = 0
    @State private var spatialSubTab: Int = 0
    @State private var selectedRoom: RoomCategory? = nil
    @State private var searchText: String = ""
    @State private var inputText: String = ""
    @State private var selectedModelItemId: Int64 = 0
    @State private var activeSheet: ActiveSheet? = nil
    @State private var showCameraPicker = false
    @State private var showFileImporter = false
    @State private var itemPendingDelete: ItemRecord? = nil

    @State private var lastReply = Reply.make(
        text: "点右下角麦克风告诉我物品放在哪，或者直接问“钥匙在哪”。",
        subText: "支持自动识别房间归类 · 重复记录自动覆盖旧位置 · 河南话兼容",
        badge: "准备就绪", color: 0xC2572E,
        speak: "物归何处已就绪，点右下角麦克风告诉我物品放在哪。"
    )

    var body: some View {
        ZStack {
            Color(hex: 0xF6F2EA).ignoresSafeArea()

            VStack(spacing: 8) {
                HStack(alignment: .center) {
                    Text("物归何处").font(.title2.bold()).foregroundColor(Color(hex: 0x2B2623))
                    Text("放哪儿说一声，下次随口问").font(.caption).foregroundColor(Color(hex: 0x7D756D))
                    Spacer()
                    Text("● 完全离线").font(.caption2.bold()).foregroundColor(Color(hex: 0x2E6B4E))
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .background(Color(hex: 0xE6F0EA)).cornerRadius(12)
                }
                .padding(.horizontal, 16).padding(.top, 4)

                HStack(spacing: 10) {
                    tabHeader("位置问答", selected: mainTab == 0) { mainTab = 0 }
                    tabHeader("视频讲解 & 3D 定位", selected: mainTab == 1) { mainTab = 1 }
                }
                .padding(.horizontal, 16)

                if mainTab == 0 {
                    ChatView(
                        store: store,
                        voice: voice,
                        selectedRoom: $selectedRoom,
                        searchText: $searchText,
                        inputText: $inputText,
                        lastReply: $lastReply,
                        onSendText: {
                            let t = inputText.trimmingCharacters(in: .whitespaces)
                            if !t.isEmpty { inputText = ""; handleUserInput(t) }
                        },
                        onExample: { handleUserInput($0) },
                        onOpenTtsSettings: { activeSheet = .ttsSettings },
                        onManualAdd: { activeSheet = .manualAdd },
                        onEditItem: { activeSheet = .editItem($0) },
                        onDeleteItem: { itemPendingDelete = $0 },
                        onPlayItemVideo: { playItemVideo($0) }
                    )
                    .padding(.horizontal, 16)
                } else {
                    SpatialPageView(
                        store: store,
                        voice: voice,
                        subTab: $spatialSubTab,
                        selectedModelItemId: $selectedModelItemId,
                        onRecordVideo: { activeSheet = nil; showCameraPicker = true },
                        onImportVideo: { showFileImporter = true },
                        onPlayVideo: { activeSheet = .videoPlayer($0) },
                        onConfirmVideo: { activeSheet = .confirmVideo($0) },
                        onGo3D: { itemId in
                            selectedModelItemId = itemId
                            spatialSubTab = 1
                        },
                        onExportJSON: {
                            if let url = store.exportSpatialJSON() { activeSheet = .share(url) }
                        }
                    )
                    .padding(.horizontal, 16)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(bottomStatusPrimary)
                            .font(.subheadline)
                            .foregroundColor(voice.isListening ? Color(hex: 0xA84826) : Color(hex: 0x7D756D))
                            .lineLimit(2)
                        if voice.isListening {
                            Text("说完停顿自动识别，再点一次结束")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Button(action: toggleMic) {
                        ZStack {
                            Circle().fill(voice.isListening ? Color(hex: 0xDFF0E8) : Color(hex: 0xFBECE4))
                                .frame(width: 74, height: 74)
                            Circle().fill(voice.isListening ? Color(hex: 0x2E6B4E) : Color(hex: 0xC9603B))
                                .frame(width: 56, height: 56)
                            Image(systemName: voice.isListening ? "stop.fill" : "mic.fill")
                                .font(.title3).foregroundColor(.white)
                        }
                    }
                    .accessibilityLabel(voice.isListening ? "停止语音输入" : "开始语音输入")
                }
                .padding(.horizontal, 16).padding(.vertical, 6)
                .background(Color.white)
                .cornerRadius(18)
                .padding(.horizontal, 16).padding(.bottom, 4)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            sheetView(sheet)
        }
        .fullScreenCover(isPresented: $showCameraPicker) {
            CameraVideoPicker(
                onVideo: { url, dur in
                    showCameraPicker = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        let vid = store.saveVideoIntoLibrary(from: url, durationMs: dur)
                        if vid != 0 {
                            mainTab = 1
                            spatialSubTab = 0
                            startTranscribe(videoId: vid)
                        } else {
                            lastReply = Reply.make(text: "视频保存失败，请重试。", badge: "失败", color: 0xC2572E)
                        }
                    }
                },
                onCancel: { showCameraPicker = false }
            )
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [UTType.movie], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let vid = store.saveVideoIntoLibrary(from: url, durationMs: 0)
                if vid != 0 {
                    mainTab = 1
                    spatialSubTab = 0
                    startTranscribe(videoId: vid)
                }
            case .failure:
                lastReply = Reply.make(text: "导入视频被取消或失败。", badge: "提示", color: 0x8C847C)
            }
        }
        .alert(item: $itemPendingDelete) { item in
            Alert(title: Text("删除记录"),
                  message: Text("确定删除「\(item.name)」的位置记录吗？（当前位置：\(item.location)）"),
                  primaryButton: .destructive(Text("删除")) {
                      store.deleteById(item.id)
                      if selectedModelItemId == item.id { selectedModelItemId = store.items.first?.id ?? 0 }
                  },
                  secondaryButton: .cancel(Text("取消")))
        }
        .onAppear {
            voice.onSpeechRecognized = { recognizedText in
                handleUserInput(recognizedText)
            }
            if selectedModelItemId == 0 { selectedModelItemId = store.items.first?.id ?? 0 }
        }
    }

    private var bottomStatusPrimary: String {
        if voice.isListening {
            return voice.partialText.isEmpty ? "正在聆听，请说出物品和位置（支持河南话）…" : "正在听：\(voice.partialText)"
        }
        return "点右下角麦克风说话，说完自动识别"
    }

    private func tabHeader(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.bold())
                .foregroundColor(selected ? Color.white : Color(hex: 0x2B2623))
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(selected ? Color(hex: 0xC9603B) : Color.white)
                .cornerRadius(14)
        }
    }

    @ViewBuilder
    private func sheetView(_ sheet: ActiveSheet) -> some View {
        switch sheet {
        case .manualAdd:
            ItemFormSheet(
                titleText: "手动记录物品位置", confirmTitle: "保存",
                initialName: "", initialLocation: "", initialRoomIndex: 0
            ) { name, loc, room in
                let r = store.store(item: name, location: loc, roomOverride: room)
                lastReply = r
                selectedRoom = r.matchedItems.first?.room
                searchText = ""
                selectedModelItemId = r.matchedItems.first?.id ?? selectedModelItemId
                if voice.answerMode == .voice { voice.speak(r.speakText) }
            }
        case .editItem(let item):
            ItemFormSheet(
                titleText: "修改「\(item.name)」", confirmTitle: "保存并覆盖",
                initialName: item.name, initialLocation: item.location, initialRoomIndex: 0
            ) { name, loc, room in
                store.editManual(id: item.id, newName: name, newLocation: loc, roomOverride: room)
                lastReply = store.query(item: name)
                if voice.answerMode == .voice { voice.speak(lastReply.speakText) }
            }
        case .confirmVideo(let v):
            ItemFormSheet(
                titleText: "确认视频位置并锁定 3D", confirmTitle: "锁定到3D",
                initialName: v.itemName, initialLocation: v.location.isEmpty ? v.transcript : v.location,
                initialRoomIndex: 0
            ) { name, loc, room in
                if let locked = store.confirmVideoItemAndLock(videoId: v.id, itemName: name, location: loc, roomOverride: room) {
                    selectedModelItemId = locked.id
                    lastReply = Reply.make(
                        text: "已保存「\(locked.name)」并锁定到 3D 位置：\(locked.anchorLabel)。",
                        subText: "位置：\(locked.location)（\(locked.room.displayName)）· 视频已关联",
                        badge: "已锁定3D", color: 0xC2572E,
                        speak: "已锁定\(locked.name)的位置到三维模型。"
                    )
                    mainTab = 1
                    spatialSubTab = 1
                    if voice.answerMode == .voice { voice.speak(lastReply.speakText) }
                }
            }
        case .videoPlayer(let v):
            VideoPlaybackSheet(
                url: store.videoURL(for: v.fileName),
                titleText: v.itemName.isEmpty ? "位置讲解视频" : "\(v.itemName) · \(v.location)",
                transcript: v.transcript
            )
        case .ttsSettings:
            TtsSettingsSheet(voice: voice)
        case .share(let url):
            ShareSheet(items: [url])
        }
    }

    private func startTranscribe(videoId: Int64) {
        voice.statusMessage = nil
        store.transcribeVideoAsync(videoId: videoId) { reply in
            if let first = reply.matchedItems.first { selectedModelItemId = first.id }
            lastReply = reply
            if voice.answerMode == .voice { voice.speak(reply.speakText) }
        }
    }

    private func toggleMic() {
        if voice.isListening {
            voice.finishListening()
        } else {
            voice.startListening()
        }
    }

    private func handleUserInput(_ raw: String) {
        if voice.isListening { voice.cancelListening() }
        let (intent, reply) = store.handleText(raw)
        switch intent {
        case .store(item: _, location: _, room: let r):
            selectedRoom = r
            searchText = ""
        case .listRoom(room: let r):
            selectedRoom = r
            searchText = ""
        case .query(item: _):
            selectedRoom = nil
        default:
            break
        }
        if let first = reply.matchedItems.first { selectedModelItemId = first.id }
        lastReply = reply
        if voice.answerMode == .voice { voice.speak(reply.speakText) }
    }

    private func playItemVideo(_ item: ItemRecord) {
        guard item.videoId > 0, let v = store.getVideo(item.videoId) else {
            voice.speak("这个物品还没有讲解视频")
            return
        }
        activeSheet = .videoPlayer(v)
    }
}
