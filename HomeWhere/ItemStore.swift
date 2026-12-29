import Foundation

private struct StoreSnapshot: Codable {
    var items: [ItemRecord]
    var videos: [VideoRecord]
    var nextItemId: Int64
    var nextVideoId: Int64
}

final class ItemStore: ObservableObject {
    @Published private(set) var items: [ItemRecord] = []
    @Published private(set) var videos: [VideoRecord] = []
    @Published var henanDialectEnabled: Bool = true

    private var nextItemId: Int64 = 1
    private var nextVideoId: Int64 = 1
    let transcriber = VideoTranscriber()

    func transcribeVideoAsync(videoId: Int64, onFinished: @escaping (Reply) -> Void) {
        guard let v = getVideo(videoId) else { return }
        let url = videoURL(for: v.fileName)
        updateVideoStatus(videoId: videoId, status: "识别中")
        transcriber.transcribe(videoURL: url) { [weak self] text in
            guard let self = self else { return }
            let result = self.finishVideoTranscript(videoId: videoId, transcript: text ?? "")
            DispatchQueue.main.async {
                onFinished(result.1)
            }
        }
    }

    init() {
        henanDialectEnabled = UserDefaults.standard.object(forKey: "henan_dialect_enabled") as? Bool ?? true
        load()
    }

    func setHenanDialect(_ enabled: Bool) {
        henanDialectEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "henan_dialect_enabled")
    }

    private var storeURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("home_where_store.json")
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let snap = try? JSONDecoder().decode(StoreSnapshot.self, from: data) else { return }
        items = snap.items.sorted { $0.updatedAt > $1.updatedAt }
        videos = snap.videos.sorted { $0.createdAt > $1.createdAt }
        nextItemId = max(snap.nextItemId, (items.map { $0.id }.max() ?? 0) + 1)
        nextVideoId = max(snap.nextVideoId, (videos.map { $0.id }.max() ?? 0) + 1)
    }

    private func save() {
        let snap = StoreSnapshot(items: items, videos: videos, nextItemId: nextItemId, nextVideoId: nextVideoId)
        guard let data = try? JSONEncoder().encode(snap) else { return }
        try? data.write(to: storeURL, options: .atomic)
    }

    private func sortItems() {
        items.sort { $0.updatedAt > $1.updatedAt }
    }

    func handleText(_ rawText: String) -> (ParsedIntent, Reply) {
        let intent = IntentParser.parse(rawText, henanDialect: henanDialectEnabled)
        return (intent, handleIntent(intent, rawInput: rawText))
    }

    func handleIntent(_ intent: ParsedIntent, rawInput: String) -> Reply {
        switch intent {
        case .store(let item, let location, let room):
            return store(item: item, location: location, roomOverride: room)
        case .query(let item):
            return query(item: item)
        case .listRoom(let room):
            return listRoom(room)
        case .delete(let item):
            return deleteByName(item)
        case .help(let reason):
            let sub = rawInput.isEmpty ? reason : "原话：\(rawInput)"
            return Reply.make(
                text: "没太听清，可以这样说：把钥匙放在客厅茶几上，或者问：钥匙在哪？",
                subText: sub, badge: "提示", color: 0xC2572E,
                speak: "没太听清，你可以说：把钥匙放在客厅茶几上，或者问：钥匙在哪？"
            )
        }
    }

    func store(item: String, location: String, roomOverride: RoomCategory? = nil, rawInput: String = "") -> Reply {
        let cleanName = item.trimmingCharacters(in: CharacterSet(charactersIn: "的了 "))
        let cleanLoc = location.trimmingCharacters(in: .whitespaces)
        if cleanName.isEmpty || cleanLoc.isEmpty {
            return Reply.make(text: "物品名称和位置都不能为空。", badge: "提示", color: 0xC2572E)
        }
        let room = roomOverride ?? RoomClassifier.classify(cleanLoc)
        let norm = IntentParser.normalizeItem(cleanName)
        let now = Date()
        let computed = ApartmentModel.computeAnchor(cleanName, cleanLoc, room)

        if let idx = items.firstIndex(where: { $0.normalizedName == norm }) {
            let old = items[idx]
            items[idx].name = cleanName
            items[idx].location = cleanLoc
            items[idx].room = room
            if old.location != cleanLoc {
                items[idx].previousLocation = old.location
            }
            items[idx].updatedAt = now
            items[idx].updateCount = old.updateCount + 1
            items[idx].anchorX = computed.x
            items[idx].anchorY = computed.y
            items[idx].anchorZ = computed.z
            items[idx].anchorLabel = computed.label
            if old.location != cleanLoc { items[idx].lockedInModel = false }
            sortItems()
            save()
            let updated = items.first(where: { $0.id == old.id }) ?? items[idx]
            let prev = updated.previousLocation ?? ""
            let text = (!prev.isEmpty && prev != cleanLoc)
                ? "\(updated.name)已更新为：\(cleanLoc)（\(room.displayName)），原来的“\(prev)”已被覆盖。"
                : "\(updated.name)的位置确认在：\(cleanLoc)（\(room.displayName)）。"
            return Reply.make(
                text: text,
                subText: "已同步更新唯一记录 · 共更新 \(updated.updateCount) 次，不会与旧位置冲突",
                badge: "位置已更新", color: 0xC2572E,
                speak: "\(updated.name)现在放在\(cleanLoc)，在\(room.displayName)，旧位置已更新。",
                items: [updated]
            )
        } else {
            let newItem = ItemRecord(
                id: nextItemId, name: cleanName, normalizedName: norm, location: cleanLoc, room: room,
                previousLocation: nil, createdAt: now, updatedAt: now, updateCount: 1,
                anchorX: computed.x, anchorY: computed.y, anchorZ: computed.z,
                anchorLabel: computed.label, lockedInModel: false, videoId: 0, modelVersion: "schematic-v1"
            )
            nextItemId += 1
            items.insert(newItem, at: 0)
            save()
            return Reply.make(
                text: "\(cleanName)在\(cleanLoc)，已归到「\(room.displayName)」。",
                subText: "新记录 · 下次直接问“\(cleanName)在哪”",
                badge: "已记住 · \(room.displayName)", color: room.badgeColorHex,
                speak: "已记住，\(cleanName)在\(cleanLoc)，归到\(room.displayName)。",
                items: [newItem]
            )
        }
    }

    func query(item: String) -> Reply {
        let matches = ItemMatcher.rank(query: item, items: items, henanAccent: henanDialectEnabled)
        guard let best = matches.first else {
            let names = items.prefix(3).map { $0.name }.joined(separator: "、")
            let tip = names.isEmpty ? "你还没有记录过物品，可以说：“把\(item)放在客厅茶几上”。" : "目前已记录的有：\(names)。"
            return Reply.make(text: "还没记录过「\(item)」放在哪里。", subText: tip, badge: "未找到", color: 0x8C847C,
                              speak: "还没记录过\(item)的位置。你可以先告诉我它放在哪。")
        }
        let others = matches.dropFirst().map { "\($0.name)（\($0.location)）" }.joined(separator: "、")
        let extra = others.isEmpty ? "" : " · 相关物品：\(others)"
        let lockInfo = best.lockedInModel ? " · 已锁定3D位置（\(best.anchorLabel)）" : ""
        let vidInfo = best.videoId > 0 ? " · 有讲解视频" : ""
        return Reply.make(
            text: "\(best.name)在\(best.location)（\(best.room.displayName)）。",
            subText: "更新于 \(Self.formatTime(best.updatedAt)) · 共记录 \(best.updateCount) 次\(lockInfo)\(vidInfo)\(extra)",
            badge: best.room.displayName, color: best.room.badgeColorHex,
            speak: "\(best.name)放在\(best.location)，在\(best.room.displayName)。" + (best.lockedInModel ? "已在三维模型锁定位置。" : ""),
            items: matches
        )
    }

    func listRoom(_ room: RoomCategory) -> Reply {
        let list = items.filter { $0.room == room }
        guard !list.isEmpty else {
            return Reply.make(text: "\(room.displayName)还没有记录任何物品。", subText: "例如说：“把遥控器放在\(room.displayName)茶几上”",
                              badge: room.displayName, color: room.badgeColorHex, speak: "\(room.displayName)目前还没有记录物品。")
        }
        let preview = list.prefix(8).map { "\($0.name)（\($0.location)）" }.joined(separator: "、")
        let speakList = list.prefix(5).map { "\($0.name)在\($0.location)" }.joined(separator: "，")
        return Reply.make(
            text: "\(room.displayName)里共记录了 \(list.count) 件物品：",
            subText: "\(preview)（已按房间筛选）",
            badge: "\(room.displayName) · \(list.count) 件", color: room.badgeColorHex,
            speak: "\(room.displayName)里记录了\(list.count)件物品，分别是：\(speakList)",
            items: list
        )
    }

    private func deleteByName(_ itemName: String) -> Reply {
        let matches = ItemMatcher.rank(query: itemName, items: items, henanAccent: henanDialectEnabled)
        guard let target = matches.first else {
            return Reply.make(text: "没有找到「\(itemName)」的记录，无需删除。", badge: "提示", color: 0x8C847C)
        }
        deleteById(target.id)
        return Reply.make(text: "已删除「\(target.name)」的位置记录。", subText: "原位置：\(target.location)", badge: "已删除", color: 0x8C847C)
    }

    func deleteById(_ id: Int64) {
        items.removeAll { $0.id == id }
        save()
    }

    func editManual(id: Int64, newName: String, newLocation: String, roomOverride: RoomCategory?) {
        let oldVideoId = items.first(where: { $0.id == id })?.videoId ?? 0
        items.removeAll { $0.id == id }
        _ = store(item: newName, location: newLocation, roomOverride: roomOverride)
        if oldVideoId > 0, let idx = items.firstIndex(where: { $0.name == newName }) {
            items[idx].videoId = oldVideoId
            if let vIdx = videos.firstIndex(where: { $0.id == oldVideoId }) {
                videos[vIdx].linkedItemId = items[idx].id
            }
        }
        save()
    }

    func filtered(room: RoomCategory?, search: String) -> [ItemRecord] {
        let byRoom = room == nil ? items : items.filter { $0.room == room }
        if search.trimmingCharacters(in: .whitespaces).isEmpty { return byRoom }
        return ItemMatcher.rank(query: search, items: byRoom, henanAccent: henanDialectEnabled)
    }

    func findItemById(_ id: Int64) -> ItemRecord? { items.first(where: { $0.id == id }) }
    func getVideo(_ id: Int64) -> VideoRecord? { videos.first(where: { $0.id == id }) }

    // MARK: - 视频存储与转写结果锁定 3D

    func videosDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Videos")
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func videoURL(for fileName: String) -> URL {
        videosDirectory().appendingPathComponent(fileName)
    }

    @discardableResult
    func saveVideoIntoLibrary(from sourceURL: URL, durationMs: Int64) -> Int64 {
        let ext = sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension
        let fileName = "loc_\(Int(Date().timeIntervalSince1970 * 1000)).\(ext)"
        let dest = videoURL(for: fileName)
        do {
            if FileManager.default.fileExists(atPath: dest.path) { try FileManager.default.removeItem(at: dest) }
            try FileManager.default.copyItem(at: sourceURL, to: dest)
        } catch {
            return 0
        }
        let v = VideoRecord(id: nextVideoId, fileName: fileName, durationMs: durationMs, transcript: "",
                            itemName: "", location: "", room: .other, createdAt: Date(), linkedItemId: 0, status: "识别中")
        nextVideoId += 1
        videos.insert(v, at: 0)
        save()
        return v.id
    }

    func updateVideoStatus(videoId: Int64, status: String) {
        if let idx = videos.firstIndex(where: { $0.id == videoId }) {
            videos[idx].status = status
            save()
        }
    }

    func finishVideoTranscript(videoId: Int64, transcript: String) -> (ItemRecord?, Reply, Int64) {
        let clean = transcript.replacingOccurrences(of: " ", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            let (intent, _) = handleText(clean)
            if case .store(item: let itemName, location: _, room: _) = intent, let idx = items.firstIndex(where: { $0.normalizedName == IntentParser.normalizeItem(itemName) }) {
                let anchor = ApartmentModel.computeAnchor(items[idx].name, items[idx].location, items[idx].room)
                items[idx].anchorX = anchor.x
                items[idx].anchorY = anchor.y
                items[idx].anchorZ = anchor.z
                items[idx].anchorLabel = anchor.label
                items[idx].lockedInModel = true
                items[idx].videoId = videoId
                items[idx].updatedAt = Date()
                let updated = items[idx]
                sortItems()
                if let vIdx = videos.firstIndex(where: { $0.id == videoId }) {
                    videos[vIdx].transcript = clean
                    videos[vIdx].itemName = updated.name
                    videos[vIdx].location = updated.location
                    videos[vIdx].room = updated.room
                    videos[vIdx].linkedItemId = updated.id
                    videos[vIdx].status = "已锁定3D"
                }
                save()
                let reply = Reply.make(
                    text: "视频语音已识别：\(updated.name)在\(updated.location)，并锁定到3D模型「\(anchor.label)」。",
                    subText: "视频原话：“\(clean)” · 已更新文字位置并关联视频",
                    badge: "视频已定位并锁定3D", color: 0xC2572E,
                    speak: "视频识别完成，\(updated.name)在\(updated.location)，已锁定到三维模型位置。",
                    items: [updated]
                )
                return (updated, reply, videoId)
            }
            if let vIdx = videos.firstIndex(where: { $0.id == videoId }) {
                videos[vIdx].transcript = clean
                videos[vIdx].status = "待确认"
            }
            save()
            let reply = Reply.make(
                text: "已提取视频语音：“\(clean)”，但没识别出明确的「物品+位置」。",
                subText: "点「确认位置」手动填写物品与位置，确认后同样会锁定到 3D 模型",
                badge: "需确认位置", color: 0xD48806,
                speak: "视频语音已提取，请确认物品和位置后锁定到三维模型。"
            )
            return (nil, reply, videoId)
        }
        if let vIdx = videos.firstIndex(where: { $0.id == videoId }) {
            videos[vIdx].status = "未听清"
        }
        save()
        let reply = Reply.make(
            text: "视频里没有识别到清晰的离线语音说明（请确认 iPhone 已下载中文离线听写语言包）。",
            subText: "可直接播放视频查看，或点「确认位置」手动填写并锁定到 3D 模型",
            badge: "手动确认", color: 0x8C847C,
            speak: "没有识别到视频语音，可以手动确认位置。"
        )
        return (nil, reply, videoId)
    }

    func confirmVideoItemAndLock(videoId: Int64, itemName: String, location: String, roomOverride: RoomCategory?) -> ItemRecord? {
        let r = store(item: itemName, location: location, roomOverride: roomOverride)
        guard let item = r.matchedItems.first else { return nil }
        let anchor = ApartmentModel.computeAnchor(item.name, item.location, item.room)
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return nil }
        items[idx].anchorX = anchor.x
        items[idx].anchorY = anchor.y
        items[idx].anchorZ = anchor.z
        items[idx].anchorLabel = anchor.label
        items[idx].lockedInModel = true
        items[idx].videoId = videoId
        let updated = items[idx]
        if let vIdx = videos.firstIndex(where: { $0.id == videoId }) {
            videos[vIdx].itemName = updated.name
            videos[vIdx].location = updated.location
            videos[vIdx].room = updated.room
            videos[vIdx].linkedItemId = updated.id
            videos[vIdx].status = "已锁定3D"
        }
        sortItems()
        save()
        return updated
    }

    func lockItemToAnchor(itemId: Int64, anchor: FurnitureAnchor) -> ItemRecord? {
        guard let idx = items.firstIndex(where: { $0.id == itemId }) else { return nil }
        let item = items[idx]
        let pos = ApartmentModel.positionOfAnchor(item.room, anchor)
        items[idx].anchorX = pos.x
        items[idx].anchorY = pos.y
        items[idx].anchorZ = pos.z
        items[idx].anchorLabel = pos.label
        items[idx].lockedInModel = true
        items[idx].updatedAt = Date()
        let out = items[idx]
        sortItems()
        save()
        return out
    }

    func deleteVideoAndUnlink(_ videoId: Int64) {
        if let v = getVideo(videoId) {
            try? FileManager.default.removeItem(at: videoURL(for: v.fileName))
        }
        for idx in items.indices where items[idx].videoId == videoId {
            items[idx].videoId = 0
        }
        videos.removeAll { $0.id == videoId }
        save()
    }

    func exportSpatialJSON() -> URL? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Exports")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("spatial_anchors_v12.json")
        var roomArr: [[String: Any]] = []
        for s in ApartmentModel.rooms {
            roomArr.append(["room": s.room.displayName, "minX": s.minX, "maxX": s.maxX, "minZ": s.minZ, "maxZ": s.maxZ])
        }
        var itemArr: [[String: Any]] = []
        for it in items {
            var o: [String: Any] = [
                "itemId": it.id, "name": it.name, "room": it.room.displayName, "location": it.location,
                "anchorX": it.anchorX, "anchorY": it.anchorY, "anchorZ": it.anchorZ,
                "anchorLabel": it.anchorLabel, "lockedInModel": it.lockedInModel,
                "modelVersion": it.modelVersion,
                "updatedAt": Int64(it.updatedAt.timeIntervalSince1970 * 1000)
            ]
            if it.videoId > 0, let v = getVideo(it.videoId) {
                o["videoPath"] = videoURL(for: v.fileName).path
            }
            itemArr.append(o)
        }
        let root: [String: Any] = [
            "modelVersion": "schematic-v1",
            "coordinateConvention": "米制右手系近似：X向东，Z向南，Y向上离地高度",
            "rooms": roomArr,
            "items": itemArr
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted]) else { return nil }
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch { return nil }
    }

    static func formatTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        if Calendar.current.isDateInToday(date) {
            f.dateFormat = "HH:mm"
            return "今天 " + f.string(from: date)
        }
        f.dateFormat = "MM月dd日 HH:mm"
        return f.string(from: date)
    }
}
