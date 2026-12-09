import Foundation

struct PackSummary: Identifiable {
    let id: String
    let format: String
    let tracks: Int
    let cues: Int
    let bytes: Int64
    let files: [String]

    var sizeText: String {
        let gb = Double(bytes) / 1024.0 / 1024.0 / 1024.0
        if gb >= 1.0 { return String(format: "%.2f GB", gb) }
        let mb = Double(bytes) / 1024.0 / 1024.0
        return String(format: "%.1f MB", mb)
    }
}

final class PackStore: ObservableObject {
    @Published var packs: [PackSummary] = []
    @Published var bundlePath: String = ""
    @Published var lastError: String = ""
    @Published var scanned: Bool = false

    func reload() {
        var found: [PackSummary] = []
        var err = ""
        let fm = FileManager.default
        let root = Bundle.main.bundleURL.appendingPathComponent("packs", isDirectory: true)
        bundlePath = root.path

        var isDir: ObjCBool = false
        if fm.fileExists(atPath: root.path, isDirectory: &isDir), isDir.boolValue {
            let entries = (try? fm.contentsOfDirectory(at: root,
                                                       includingPropertiesForKeys: nil,
                                                       options: [.skipsHiddenFiles])) ?? []
            for dir in entries {
                var d: ObjCBool = false
                guard fm.fileExists(atPath: dir.path, isDirectory: &d), d.boolValue else { continue }
                let name = dir.lastPathComponent
                let files = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
                var format = ""
                var tracks = 0
                var cues = 0
                let manifest = dir.appendingPathComponent("manifest.json")
                if let data = try? Data(contentsOf: manifest),
                   let obj = try? JSONSerialization.jsonObject(with: data, options: []),
                   let dict = obj as? [String: Any] {
                    format = (dict["format"] as? String) ?? ""
                    tracks = (dict["tracks"] as? Int) ?? 0
                    cues = (dict["cues"] as? Int) ?? 0
                }
                var total: Int64 = 0
                for f in files {
                    let p = dir.appendingPathComponent(f)
                    if let attrs = try? fm.attributesOfItem(atPath: p.path),
                       let sz = attrs[FileAttributeKey.size] as? NSNumber {
                        total += sz.int64Value
                    }
                }
                found.append(PackSummary(id: name,
                                         format: format,
                                         tracks: tracks,
                                         cues: cues,
                                         bytes: total,
                                         files: files))
            }
        } else {
            err = "安装包内没有 packs 文件夹"
        }

        packs = found.sorted { $0.id < $1.id }
        lastError = err
        scanned = true
    }
}
