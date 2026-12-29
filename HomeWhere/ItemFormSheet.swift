import SwiftUI

struct ItemFormSheet: View {
    let titleText: String
    let confirmTitle: String
    let initialName: String
    let initialLocation: String
    let initialRoomIndex: Int
    let onSave: (String, String, RoomCategory?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var location: String
    @State private var roomIndex: Int

    init(titleText: String, confirmTitle: String, initialName: String, initialLocation: String, initialRoomIndex: Int = 0, onSave: @escaping (String, String, RoomCategory?) -> Void) {
        self.titleText = titleText
        self.confirmTitle = confirmTitle
        self.initialName = initialName
        self.initialLocation = initialLocation
        self.initialRoomIndex = initialRoomIndex
        self.onSave = onSave
        _name = State(initialValue: initialName)
        _location = State(initialValue: initialLocation)
        _roomIndex = State(initialValue: initialRoomIndex)
    }

    private var options: [String] {
        ["自动归类（根据位置识别）"] + RoomCategory.allCases.map { $0.displayName }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("物品名称")) {
                    TextField("例如：钥匙", text: $name)
                }
                Section(header: Text("存放位置（越具体越好找）")) {
                    TextField("例如：客厅茶几第二个抽屉", text: $location)
                }
                Section(header: Text("所属空间")) {
                    Picker("所属空间", selection: $roomIndex) {
                        ForEach(0..<options.count, id: \.self) { i in
                            Text(options[i]).tag(i)
                        }
                    }
                    .pickerStyle(.menu)
                    Text("选“自动归类”会根据位置里的房间或家具关键词自动识别空间。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle(titleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(confirmTitle) {
                        let roomOverride: RoomCategory? = roomIndex <= 0 ? nil : RoomCategory.allCases[roomIndex - 1]
                        onSave(name.trimmingCharacters(in: .whitespaces), RoomClassifier.normalizeLocation(location), roomOverride)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || location.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
