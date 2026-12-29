import SwiftUI

struct SpatialPageView: View {
    @ObservedObject var store: ItemStore
    @ObservedObject var voice: OfflineVoiceManager

    @Binding var subTab: Int
    @Binding var selectedModelItemId: Int64

    @State private var selectedAnchorIndex: Int = 0
    @State private var confirmDeleteVideo: VideoRecord? = nil

    let onRecordVideo: () -> Void
    let onImportVideo: () -> Void
    let onPlayVideo: (VideoRecord) -> Void
    let onConfirmVideo: (VideoRecord) -> Void
    let onGo3D: (Int64) -> Void
    let onExportJSON: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: { subTab = 0 }) {
                    Text("① 录制/确认讲解视频").font(.subheadline.bold())
                        .foregroundColor(subTab == 0 ? Color(hex: 0xC9603B) : Color(hex: 0x7D756D))
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(subTab == 0 ? Color(hex: 0xFBECE4) : Color(hex: 0xF2EDE4))
                        .cornerRadius(12)
                }
                Button(action: { subTab = 1 }) {
                    Text("② 3D 模型与位置锁定").font(.subheadline.bold())
                        .foregroundColor(subTab == 1 ? Color(hex: 0xC9603B) : Color(hex: 0x7D756D))
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(subTab == 1 ? Color(hex: 0xFBECE4) : Color(hex: 0xF2EDE4))
                        .cornerRadius(12)
                }
            }

            if subTab == 0 { videoPanel } else { modelPanel }
        }
        .onAppear {
            if selectedModelItemId == 0 { selectedModelItemId = store.items.first?.id ?? 0 }
        }
    }

    private var videoPanel: some View {
        VStack(spacing: 8) {
            Text("录制时对着要放的物品，用普通话或河南话说清位置（例如：“钥匙以后搁客厅茶几抽屉里了”）。结束后本机会强制使用离线语音识别提取位置并锁定到 3D 模型锚点。")
                .font(.caption).foregroundColor(Color(hex: 0x7D756D))
                .padding(10).background(Color.white).cornerRadius(12)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button(action: onRecordVideo) {
                    Text("● 录制讲解视频").font(.subheadline.bold()).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Color(hex: 0xC9603B)).cornerRadius(12)
                }
                Button(action: onImportVideo) {
                    Text("导入已有视频").font(.subheadline.bold()).foregroundColor(Color(hex: 0xC9603B))
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Color(hex: 0xF2EDE4)).cornerRadius(12)
                }
            }

            if store.videos.isEmpty {
                Spacer()
                Text("还没有位置讲解视频\n点上方「录制讲解视频」拍一段带位置说明的视频")
                    .font(.subheadline).foregroundColor(Color(hex: 0xA29A90))
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(store.videos) { v in
                            videoCard(v)
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .alert(item: $confirmDeleteVideo) { v in
            Alert(title: Text("删除讲解视频"),
                  message: Text("删除视频文件并解除关联？（已保存的文字位置仍会保留）"),
                  primaryButton: .destructive(Text("删除")) { store.deleteVideoAndUnlink(v.id) },
                  secondaryButton: .cancel(Text("取消")))
        }
    }

    private func videoCard(_ v: VideoRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(v.itemName.isEmpty ? (v.status == "识别中" ? "正在离线识别语音…" : "未锁定物品的视频") : "\(v.itemName)（\(v.room.displayName)）")
                    .font(.headline).foregroundColor(Color(hex: 0x2B2623))
                Spacer()
                Text(v.status).font(.caption.bold())
                    .foregroundColor(v.status == "已锁定3D" ? Color(hex: 0x2E6B4E) : Color(hex: 0xC9603B))
            }
            Text("\(v.itemName.isEmpty ? "" : "位置：\(v.location) · ")\(ItemStore.formatTime(v.createdAt))")
                .font(.caption).foregroundColor(.secondary)
            if !v.transcript.isEmpty {
                Text("视频原话：\(v.transcript)").font(.caption).foregroundColor(Color(hex: 0x7D756D))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    smallAction("播放视频", bg: 0xE6F0EA, fg: 0x2E6B4E) { onPlayVideo(v) }
                    smallAction(v.linkedItemId > 0 ? "修改/重锁位置" : "确认位置并锁定3D", bg: 0xFBECE4, fg: 0xC9603B) { onConfirmVideo(v) }
                    if v.linkedItemId > 0 {
                        smallAction("在3D中查看", bg: 0xF2EDE4, fg: 0x2B2623) { onGo3D(v.linkedItemId) }
                    }
                    smallAction("删除", bg: 0xF2EDE4, fg: 0x8C847C) { confirmDeleteVideo = v }
                }
            }
        }
        .padding(12)
        .background(Color.white).cornerRadius(16)
    }

    private func smallAction(_ title: String, bg: UInt32, fg: UInt32, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption).foregroundColor(Color(hex: fg))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color(hex: bg)).cornerRadius(10)
        }
    }

    private var modelPanel: some View {
        let selectedItem = store.findItemById(selectedModelItemId)
        let anchors = selectedItem != nil ? ApartmentModel.allAnchorsOfRoom(selectedItem!.room) : []
        let lockedCount = store.items.filter { $0.lockedInModel }.count

        return VStack(spacing: 8) {
            Text("已锁定 \(lockedCount) 件 / 共 \(store.items.count) 件 · 橙柱=已锁定 绿柱=未锁定 金=选中（单指旋转、双指缩放、点柱选中）")
                .font(.caption).foregroundColor(Color(hex: 0x7D756D))

            Home3DSceneView(items: store.items, selectedId: selectedModelItemId) { id in
                selectedModelItemId = id
                selectedAnchorIndex = 0
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0xEFE9DF), lineWidth: 1))

            if let item = selectedItem {
                VStack(alignment: .leading, spacing: 4) {
                    Text("已选中：\(item.name) · 位置：\(item.location)")
                        .font(.subheadline.bold()).foregroundColor(Color(hex: 0x2B2623))
                    Text("模型锚点：\(item.anchorLabel)（\(item.lockedInModel ? "已锁定" : "未锁定")）")
                        .font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    Picker("选择物品", selection: $selectedModelItemId) {
                        ForEach(store.items) { it in
                            Text("\(it.name)").tag(it.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .background(Color(hex: 0xF2EDE4)).cornerRadius(10)

                    Picker("选择锚点", selection: $selectedAnchorIndex) {
                        ForEach(0..<anchors.count, id: \.self) { i in
                            Text(anchors[i].label).tag(i)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .background(Color(hex: 0xF2EDE4)).cornerRadius(10)
                }

                HStack(spacing: 6) {
                    Button(action: {
                        if anchors.indices.contains(selectedAnchorIndex) {
                            _ = store.lockItemToAnchor(itemId: item.id, anchor: anchors[selectedAnchorIndex])
                            if voice.answerMode == .voice { voice.speak("已锁定\(item.name)的位置") }
                        }
                    }) {
                        Text("锁定到所选3D位置").font(.caption.bold()).foregroundColor(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 11)
                            .background(Color(hex: 0xC9603B)).cornerRadius(12)
                    }
                    Button(action: {
                        if item.videoId > 0, let v = store.getVideo(item.videoId) { onPlayVideo(v) }
                        else { onPlayItemNoVideoHint() }
                    }) {
                        Text("播放讲解视频").font(.caption).foregroundColor(Color(hex: 0x2E6B4E))
                            .frame(maxWidth: .infinity).padding(.vertical, 11)
                            .background(Color(hex: 0xE6F0EA)).cornerRadius(12)
                    }
                    Button(action: onExportJSON) {
                        Text("导出坐标").font(.caption.bold()).foregroundColor(Color(hex: 0xC9603B))
                            .padding(.horizontal, 10).padding(.vertical, 11)
                            .background(Color(hex: 0xF2EDE4)).cornerRadius(12)
                    }
                }
            } else {
                Text("还没有物品可锁定，可先去「位置问答」录入，或用上方录制视频定位。")
                    .font(.caption).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 20)
            }
        }
        .onChange(of: selectedModelItemId) { _ in selectedAnchorIndex = 0 }
    }

    private func onPlayItemNoVideoHint() {
        voice.speak("这个物品还没有关联讲解视频")
    }
}
