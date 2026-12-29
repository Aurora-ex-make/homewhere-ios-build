import SwiftUI

struct ExamplePhrase: Identifiable {
    let label: String
    let full: String
    var id: String { label }
}

struct ChatView: View {
    @ObservedObject var store: ItemStore
    @ObservedObject var voice: OfflineVoiceManager

    @Binding var selectedRoom: RoomCategory?
    @Binding var searchText: String
    @Binding var inputText: String
    @Binding var lastReply: Reply

    let onSendText: () -> Void
    let onExample: (String) -> Void
    let onOpenTtsSettings: () -> Void
    let onManualAdd: () -> Void
    let onEditItem: (ItemRecord) -> Void
    let onDeleteItem: (ItemRecord) -> Void
    let onPlayItemVideo: (ItemRecord) -> Void

    private let examples: [ExamplePhrase] = [
        ExamplePhrase(label: "钥匙放玄关鞋柜", full: "把钥匙放在玄关鞋柜上"),
        ExamplePhrase(label: "钥匙搁玄关嘞", full: "钥匙搁玄关鞋柜上嘞"),
        ExamplePhrase(label: "护照在卧室衣柜", full: "护照放在卧室衣柜第二层抽屉"),
        ExamplePhrase(label: "钥匙搁哪嘞", full: "钥匙搁哪嘞"),
        ExamplePhrase(label: "客厅有啥", full: "客厅有啥"),
        ExamplePhrase(label: "改放书房演示", full: "把钥匙放到书房书桌第二个抽屉")
    ]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("回答方式").font(.subheadline).foregroundColor(Color(hex: 0x7D756D))
                Spacer()
                modeButton(title: "仅文字", selected: voice.answerMode == .textOnly) { voice.answerMode = .textOnly }
                modeButton(title: "语音回答", selected: voice.answerMode == .voice) { voice.answerMode = .voice; voice.speak("好的，已开启语音回答") }
                Button(action: onOpenTtsSettings) {
                    Text("语音设置").font(.subheadline).foregroundColor(Color(hex: 0xC9603B))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color(hex: 0xF2EDE4)).cornerRadius(10)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(lastReply.badge)
                        .font(.caption.bold())
                        .foregroundColor(Color(hex: lastReply.badgeColorHex))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color(hex: lastReply.matchedItems.first?.room.badgeBgHex ?? 0xFBECE4))
                        .cornerRadius(6)
                    Spacer()
                    Button(action: { store.setHenanDialect(!store.henanDialectEnabled) }) {
                        Text(store.henanDialectEnabled ? "河南话：开" : "河南话：关")
                            .font(.caption.bold())
                            .foregroundColor(store.henanDialectEnabled ? Color(hex: 0xC9603B) : Color(hex: 0x8C847C))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color(hex: 0xF2EDE4)).cornerRadius(8)
                    }
                    Button(action: { voice.speak(lastReply.speakText) }) {
                        Text("重听这条").font(.caption).foregroundColor(Color(hex: 0x2E6B4E))
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Color(hex: 0xE6F0EA)).cornerRadius(8)
                    }
                }

                Text(lastReply.text)
                    .font(.title3.bold())
                    .foregroundColor(Color(hex: 0x2B2623))
                    .fixedSize(horizontal: false, vertical: true)

                Text(lastReply.subText)
                    .font(.caption)
                    .foregroundColor(Color(hex: 0x7D756D))
                    .fixedSize(horizontal: false, vertical: true)

                if let msg = voice.statusMessage, !msg.isEmpty {
                    Text(msg)
                        .font(.caption)
                        .foregroundColor(Color(hex: 0xC2572E))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if voice.isSpeaking {
                    Text("正在语音播报…").font(.caption).foregroundColor(Color(hex: 0x2E6B4E))
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(examples) { ex in
                            Button(action: { onExample(ex.full) }) {
                                Text(ex.label).font(.footnote).foregroundColor(Color(hex: 0x2B2623))
                                    .padding(.horizontal, 11).padding(.vertical, 7)
                                    .background(Color(hex: 0xF4EFE6)).cornerRadius(16)
                            }
                        }
                        Button(action: onManualAdd) {
                            Text("＋手动记").font(.footnote.bold()).foregroundColor(Color(hex: 0xC9603B))
                                .padding(.horizontal, 11).padding(.vertical, 7)
                                .background(Color(hex: 0xFBECE4)).cornerRadius(16)
                        }
                    }
                }
            }
            .padding(12)
            .background(Color.white)
            .cornerRadius(18)
            .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)

            HStack(spacing: 8) {
                TextField("打字也行：把钥匙放在客厅茶几上", text: $inputText)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(Color(hex: 0xF8F5EF))
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xE8E1D5), lineWidth: 1))
                    .submitLabel(.send)
                    .onSubmit { onSendText() }
                Button(action: onSendText) {
                    Text("发送").font(.subheadline.bold()).foregroundColor(.white)
                        .padding(.horizontal, 16).padding(.vertical, 11)
                        .background(Color(hex: 0xC9603B)).cornerRadius(12)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    roomChip(label: "全部 \(store.items.count)", selected: selectedRoom == nil) {
                        selectedRoom = nil
                    }
                    ForEach(RoomCategory.allCases) { r in
                        let c = store.items.filter { $0.room == r }.count
                        roomChip(label: c > 0 ? "\(r.displayName) \(c)" : r.displayName, selected: selectedRoom == r) {
                            selectedRoom = r
                        }
                    }
                }
            }

            HStack {
                Text("空间收纳清单").font(.subheadline.bold()).foregroundColor(Color(hex: 0x2B2623))
                Text("共 \(store.items.count) 件").font(.caption).foregroundColor(.secondary)
                Spacer()
                TextField("搜索物品", text: $searchText)
                    .font(.caption)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Color(hex: 0xF8F5EF)).cornerRadius(10)
                    .frame(width: 120)
            }

            if store.filtered(room: selectedRoom, search: searchText).isEmpty {
                Spacer()
                Text(store.items.isEmpty ? "还没有记录物品\n点右下角麦克风说话试试" : "没有匹配的物品")
                    .font(.subheadline).foregroundColor(Color(hex: 0xA29A90))
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.filtered(room: selectedRoom, search: searchText)) { item in
                            itemCard(item)
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }

    private func modeButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(selected ? Color.white : Color(hex: 0x7D756D))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(selected ? Color(hex: 0xC9603B) : Color(hex: 0xF2EDE4))
                .cornerRadius(10)
        }
    }

    private func roomChip(label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.footnote)
                .foregroundColor(selected ? Color.white : Color(hex: 0x2B2623))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(selected ? Color(hex: 0xC9603B) : Color.white)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0xE8E1D5), lineWidth: selected ? 0 : 1))
                .cornerRadius(16)
        }
    }

    private func itemCard(_ item: ItemRecord) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(item.name).font(.headline).foregroundColor(Color(hex: 0x2B2623))
                Text(item.room.displayName)
                    .font(.caption2.bold())
                    .foregroundColor(Color(hex: item.room.badgeColorHex))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Color(hex: item.room.badgeBgHex))
                    .cornerRadius(6)
                if item.videoId > 0 {
                    Button(action: { onPlayItemVideo(item) }) {
                        Text("有视频")
                            .font(.caption2).foregroundColor(Color(hex: 0x2E6B4E))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color(hex: 0xE6F0EA)).cornerRadius(6)
                    }
                }
                Spacer()
                Button(action: { onDeleteItem(item) }) {
                    Image(systemName: "xmark").font(.body).foregroundColor(Color(hex: 0xA29A90))
                        .frame(width: 30, height: 30)
                }
            }
            HStack(spacing: 4) {
                Image(systemName: "mappin").font(.caption).foregroundColor(Color(hex: 0xC9603B))
                Text(item.location).font(.subheadline).foregroundColor(Color(hex: 0x2B2623))
            }
            if let prev = item.previousLocation, prev != item.location {
                Text("旧位置：\(prev)（已被覆盖）").font(.caption).foregroundColor(Color(hex: 0xA85838))
            }
            HStack {
                Text("更新于 \(ItemStore.formatTime(item.updatedAt))" + (item.lockedInModel ? " · 3D已锁定" : ""))
                    .font(.caption2).foregroundColor(Color(hex: 0xA29A90))
                Spacer()
                Button(action: { voice.speak("\(item.name)在\(item.location)，属于\(item.room.displayName)。") }) {
                    Text("播报").font(.caption).foregroundColor(Color(hex: 0x2E6B4E))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color(hex: 0xE6F0EA)).cornerRadius(10)
                }
                Button(action: { onEditItem(item) }) {
                    Text("改位置").font(.caption.bold()).foregroundColor(Color(hex: 0xC9603B))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color(hex: 0xF2EDE4)).cornerRadius(10)
                }
            }
        }
        .padding(12)
        .background(Color.white)
        .cornerRadius(16)
    }
}
