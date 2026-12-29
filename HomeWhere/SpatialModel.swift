import Foundation

struct FurnitureAnchor {
    let label: String
    let keywords: [String]
    let relX: Float
    let relZ: Float
    let heightY: Float
}

struct RoomSpec {
    let room: RoomCategory
    let minX: Float
    let maxX: Float
    let minZ: Float
    let maxZ: Float
    let floorColorHex: UInt32
    let anchors: [FurnitureAnchor]

    var centerX: Float { (minX + maxX) / 2 }
    var centerZ: Float { (minZ + maxZ) / 2 }
}

struct SpatialAnchor {
    let x: Float
    let y: Float
    let z: Float
    let label: String
    let matchedFurniture: Bool
}

enum ApartmentModel {
    static let rooms: [RoomSpec] = [
        RoomSpec(room: .kitchen, minX: -6, maxX: -3, minZ: -4.5, maxZ: -1.5, floorColorHex: 0xFFE7B8, anchors: [
            FurnitureAnchor(label: "冰箱", keywords: ["冰箱", "冰柜"], relX: 0.16, relZ: 0.15, heightY: 0.95),
            FurnitureAnchor(label: "灶台/橱柜", keywords: ["灶台", "橱柜", "油烟机", "刀架", "锅"], relX: 0.55, relZ: 0.12, heightY: 0.85),
            FurnitureAnchor(label: "水槽", keywords: ["水槽", "水池", "洗碗池"], relX: 0.86, relZ: 0.12, heightY: 0.85),
            FurnitureAnchor(label: "微波炉/烤箱", keywords: ["微波炉", "烤箱"], relX: 0.35, relZ: 0.12, heightY: 1.0)
        ]),
        RoomSpec(room: .dining, minX: -3, maxX: 0, minZ: -4.5, maxZ: -1.5, floorColorHex: 0xF8D5E5, anchors: [
            FurnitureAnchor(label: "餐桌", keywords: ["餐桌", "饭桌", "餐台"], relX: 0.5, relZ: 0.5, heightY: 0.78),
            FurnitureAnchor(label: "餐边柜/酒柜", keywords: ["餐边柜", "酒柜"], relX: 0.5, relZ: 0.12, heightY: 0.6)
        ]),
        RoomSpec(room: .study, minX: 0, maxX: 3, minZ: -4.5, maxZ: -1.5, floorColorHex: 0xE8DCCF, anchors: [
            FurnitureAnchor(label: "书桌/电脑桌", keywords: ["书桌", "电脑桌", "办公桌"], relX: 0.5, relZ: 0.2, heightY: 0.75),
            FurnitureAnchor(label: "书架/书柜", keywords: ["书架", "书柜"], relX: 0.85, relZ: 0.5, heightY: 1.1),
            FurnitureAnchor(label: "文件柜", keywords: ["文件柜", "文件盒"], relX: 0.15, relZ: 0.3, heightY: 0.7)
        ]),
        RoomSpec(room: .balcony, minX: 3, maxX: 6, minZ: -4.5, maxZ: -1.5, floorColorHex: 0xDFF0CF, anchors: [
            FurnitureAnchor(label: "晾衣架", keywords: ["晾衣架", "晾晒架"], relX: 0.5, relZ: 0.5, heightY: 1.2),
            FurnitureAnchor(label: "花架", keywords: ["花架", "花盆"], relX: 0.85, relZ: 0.3, heightY: 0.4)
        ]),
        RoomSpec(room: .bedroom, minX: -6, maxX: -3, minZ: -1.5, maxZ: 1.5, floorColorHex: 0xE5E3FB, anchors: [
            FurnitureAnchor(label: "衣柜", keywords: ["衣柜", "衣橱"], relX: 0.5, relZ: 0.1, heightY: 1.1),
            FurnitureAnchor(label: "床头柜", keywords: ["床头柜"], relX: 0.8, relZ: 0.75, heightY: 0.5),
            FurnitureAnchor(label: "床/枕头", keywords: ["床", "枕头", "枕下", "被褥"], relX: 0.45, relZ: 0.68, heightY: 0.55),
            FurnitureAnchor(label: "梳妆台", keywords: ["梳妆台"], relX: 0.15, relZ: 0.4, heightY: 0.75)
        ]),
        RoomSpec(room: .bathroom, minX: -3, maxX: 0, minZ: -1.5, maxZ: 1.5, floorColorHex: 0xD5EEF5, anchors: [
            FurnitureAnchor(label: "马桶", keywords: ["马桶"], relX: 0.2, relZ: 0.78, heightY: 0.4),
            FurnitureAnchor(label: "洗手台", keywords: ["洗手池", "洗手台", "洗漱台"], relX: 0.8, relZ: 0.2, heightY: 0.8),
            FurnitureAnchor(label: "淋浴区", keywords: ["淋浴", "花洒", "浴缸"], relX: 0.8, relZ: 0.8, heightY: 0.9),
            FurnitureAnchor(label: "洗衣机", keywords: ["洗衣机", "烘干机"], relX: 0.2, relZ: 0.2, heightY: 0.5)
        ]),
        RoomSpec(room: .living, minX: 0, maxX: 6, minZ: -1.5, maxZ: 1.5, floorColorHex: 0xFBE3D2, anchors: [
            FurnitureAnchor(label: "茶几", keywords: ["茶几", "桌面"], relX: 0.52, relZ: 0.5, heightY: 0.45),
            FurnitureAnchor(label: "沙发", keywords: ["沙发", "边几"], relX: 0.5, relZ: 0.85, heightY: 0.48),
            FurnitureAnchor(label: "电视柜", keywords: ["电视柜", "电视"], relX: 0.5, relZ: 0.12, heightY: 0.75),
            FurnitureAnchor(label: "斗柜", keywords: ["斗柜", "按摩椅"], relX: 0.9, relZ: 0.5, heightY: 0.6)
        ]),
        RoomSpec(room: .storage, minX: -6, maxX: -3, minZ: 1.5, maxZ: 4.5, floorColorHex: 0xE5EBEE, anchors: [
            FurnitureAnchor(label: "货架/收纳箱", keywords: ["货架", "收纳箱", "储物箱", "纸箱"], relX: 0.5, relZ: 0.3, heightY: 0.7)
        ]),
        RoomSpec(room: .entryway, minX: -3, maxX: 0, minZ: 1.5, maxZ: 4.5, floorColorHex: 0xF0E9DE, anchors: [
            FurnitureAnchor(label: "鞋柜", keywords: ["鞋柜", "鞋架"], relX: 0.5, relZ: 0.14, heightY: 0.5),
            FurnitureAnchor(label: "门口挂钩", keywords: ["挂钩", "钥匙盘", "门把", "门口"], relX: 0.5, relZ: 0.14, heightY: 1.25)
        ]),
        RoomSpec(room: .other, minX: 0, maxX: 6, minZ: 1.5, maxZ: 4.5, floorColorHex: 0xEFEFEA, anchors: [
            FurnitureAnchor(label: "过道/其他区域", keywords: [], relX: 0.5, relZ: 0.5, heightY: 0.6)
        ])
    ]

    static func roomSpec(_ room: RoomCategory) -> RoomSpec {
        rooms.first(where: { $0.room == room }) ?? rooms[rooms.count - 1]
    }

    static func anchorLabel(_ fa: FurnitureAnchor, _ room: RoomCategory) -> String {
        "\(room.displayName) · \(fa.label)"
    }

    static func computeAnchor(_ itemName: String, _ location: String, _ room: RoomCategory) -> SpatialAnchor {
        let spec = roomSpec(room)
        for fa in spec.anchors where fa.keywords.contains(where: { location.contains($0) }) {
            let x = spec.minX + (spec.maxX - spec.minX) * fa.relX
            let z = spec.minZ + (spec.maxZ - spec.minZ) * fa.relZ
            return SpatialAnchor(x: x, y: fa.heightY, z: z, label: anchorLabel(fa, room), matchedFurniture: true)
        }
        var hash: UInt32 = 2166136261
        for b in itemName.utf8 { hash = (hash ^ UInt32(b)) &* 16777619 }
        let h = Double(hash % 100) / 100.0
        let dx = Float(h - 0.5) * 0.6
        let dz = Float(((h * 7.0).truncatingRemainder(dividingBy: 1.0)) - 0.5) * 0.6
        let x = spec.centerX + dx * (spec.maxX - spec.minX) * 0.5
        let z = spec.centerZ + dz * (spec.maxZ - spec.minZ) * 0.5
        return SpatialAnchor(x: x, y: 0.6, z: z, label: "\(room.displayName) · 中心区域（待精确定位）", matchedFurniture: false)
    }

    static func positionOfAnchor(_ room: RoomCategory, _ fa: FurnitureAnchor) -> SpatialAnchor {
        let spec = roomSpec(room)
        let x = spec.minX + (spec.maxX - spec.minX) * fa.relX
        let z = spec.minZ + (spec.maxZ - spec.minZ) * fa.relZ
        return SpatialAnchor(x: x, y: fa.heightY, z: z, label: anchorLabel(fa, room), matchedFurniture: true)
    }

    static func allAnchorsOfRoom(_ room: RoomCategory) -> [FurnitureAnchor] {
        roomSpec(room).anchors
    }
}
