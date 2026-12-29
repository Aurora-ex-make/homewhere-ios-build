import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}

enum RoomCategory: String, Codable, CaseIterable, Identifiable {
    case living = "客厅"
    case bedroom = "卧室"
    case kitchen = "厨房"
    case bathroom = "卫生间"
    case study = "书房"
    case dining = "餐厅"
    case balcony = "阳台"
    case entryway = "玄关"
    case storage = "储物间"
    case other = "其他"

    var id: String { rawValue }
    var displayName: String { rawValue }

    var badgeColorHex: UInt32 {
        switch self {
        case .living: return 0xC2572E
        case .bedroom: return 0x5B5BD6
        case .kitchen: return 0xD48806
        case .bathroom: return 0x1E88A8
        case .study: return 0x7A5C3E
        case .dining: return 0xB04A78
        case .balcony: return 0x4E7B35
        case .entryway: return 0x6B5B45
        case .storage: return 0x546E7A
        case .other: return 0x6E655D
        }
    }

    var badgeBgHex: UInt32 {
        switch self {
        case .living: return 0xFBECE4
        case .bedroom: return 0xEFEFFC
        case .kitchen: return 0xFFF5DF
        case .bathroom: return 0xE6F5FA
        case .study: return 0xF4EEE7
        case .dining: return 0xFBEAF1
        case .balcony: return 0xEDF6E7
        case .entryway: return 0xF1EDE5
        case .storage: return 0xECEFF1
        case .other: return 0xF0EDE9
        }
    }

    static func from(raw: String) -> RoomCategory {
        RoomCategory(rawValue: raw) ?? .other
    }
}

struct ItemRecord: Identifiable, Codable {
    var id: Int64
    var name: String
    var normalizedName: String
    var location: String
    var room: RoomCategory
    var previousLocation: String?
    var createdAt: Date
    var updatedAt: Date
    var updateCount: Int
    var anchorX: Float
    var anchorY: Float
    var anchorZ: Float
    var anchorLabel: String
    var lockedInModel: Bool
    var videoId: Int64
    var modelVersion: String
}

struct VideoRecord: Identifiable, Codable {
    var id: Int64
    var fileName: String
    var durationMs: Int64
    var transcript: String
    var itemName: String
    var location: String
    var room: RoomCategory
    var createdAt: Date
    var linkedItemId: Int64
    var status: String
}

enum ParsedIntent: Equatable {
    case store(item: String, location: String, room: RoomCategory)
    case query(item: String)
    case listRoom(room: RoomCategory)
    case delete(item: String)
    case help(String)
}

struct Reply {
    var text: String
    var subText: String
    var badge: String
    var badgeColorHex: UInt32
    var speakText: String
    var matchedItems: [ItemRecord]

    static func make(text: String, subText: String = "", badge: String, color: UInt32, speak: String? = nil, items: [ItemRecord] = []) -> Reply {
        Reply(text: text, subText: subText, badge: badge, badgeColorHex: color, speakText: speak ?? text, matchedItems: items)
    }
}
