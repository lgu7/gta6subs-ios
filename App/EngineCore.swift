import Foundation
import SQLite3

struct EnginePack {
    let id: String
    let dir: URL
    let fpIndex: URL
    let subtitles: URL
}

final class EngineCore: ObservableObject {
    @Published var statusText: String = "未启动"
    @Published var running: Bool = false
    @Published var packSummary: String = ""

    private var indexHandles: [UnsafeMutableRawPointer] = []
    private var session: UnsafeMutableRawPointer?
    private let sampleRate: Int32 = 48000
    private let channels: Int32 = 2

    deinit {
        stopEngine()
    }

    // MARK: - discovery

    func discoverPacks() -> [EnginePack] {
        let fm = FileManager.default
        let root = Bundle.main.bundleURL.appendingPathComponent("packs", isDirectory: true)
        var out: [EnginePack] = []
        guard let list = try? fm.contentsOfDirectory(at: root,
                                                     includingPropertiesForKeys: nil,
                                                     options: [.skipsHiddenFiles]) else {
            return out
        }
        for dir in list.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else { continue }
            let fp = dir.appendingPathComponent("fp_index.bin")
            let db = dir.appendingPathComponent("subtitles.sqlite")
            guard fm.fileExists(atPath: fp.path), fm.fileExists(atPath: db.path) else { continue }
            out.append(EnginePack(id: dir.lastPathComponent, dir: dir, fpIndex: fp, subtitles: db))
        }
        return out
    }

    // MARK: - sqlite

    func readDurations(_ path: URL) -> [Double] {
        var db: OpaquePointer?
        guard sqlite3_open_v2(path.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            return []
        }
        defer { sqlite3_close(db) }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "select n, duration from tracks", -1, &stmt, nil) == SQLITE_OK,
              let stmt else {
            return []
        }
        defer { sqlite3_finalize(stmt) }

        var map: [Int64: Double] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            let n = sqlite3_column_int64(stmt, 0)
            let d = sqlite3_column_double(stmt, 1)
            if n >= 1 { map[n] = d }
        }
        guard let maxN = map.keys.max(), maxN > 0 else { return [] }
        var arr = [Double](repeating: 0, count: Int(maxN))
        for (n, d) in map {
            let idx = Int(n) - 1
            if idx >= 0 && idx < arr.count { arr[idx] = d }
        }
        return arr
    }

    // MARK: - lifecycle

    func stopEngine() {
        if let s = session {
            gs_session_destroy(s)
            session = nil
        }
        for h in indexHandles {
            gs_index_close(h)
        }
        indexHandles.removeAll()
        running = false
    }

    func startEngine() {
        stopEngine()
        statusText = "正在加载索引…"

        let packs = discoverPacks()
        guard !packs.isEmpty else {
            statusText = "安装包内没有可用的资源库"
            return
        }

        var handles: [UnsafeMutableRawPointer] = []
        var roles: [Int32] = []
        var policePack: EnginePack?
        var policeDurations: [Double] = []
        var policeIndex: Int32 = -1
        var totalTracks = 0

        for (i, pack) in packs.enumerated() {
            let durs = readDurations(pack.subtitles)
            totalTracks += durs.count
            if pack.id == "police" {
                policePack = pack
                policeDurations = durs
                policeIndex = Int32(i)
                continue
            }
            var err = [CChar](repeating: 0, count: 256)
            let handle = pack.fpIndex.path.withCString { cpath in
                gs_index_open(cpath, &err, 256)
            }
            guard let handle else {
                statusText = "索引打开失败：\(pack.id) — \(String(cString: err))"
                for h in handles { gs_index_close(h) }
                return
            }
            if !durs.isEmpty {
                durs.withUnsafeBufferPointer { buf in
                    gs_index_set_durations(handle, buf.baseAddress, Int32(durs.count))
                }
            }
            handles.append(handle)
            roles.append(pack.id == "npc" ? 1 : 0)
        }

        var rawHandles: [UnsafeMutableRawPointer?] = handles.map { Optional($0) }
        var newSession: UnsafeMutableRawPointer?
        rawHandles.withUnsafeMutableBufferPointer { hbuf in
            roles.withUnsafeBufferPointer { rbuf in
                newSession = gs_session_create(hbuf.baseAddress, rbuf.baseAddress,
                                               Int32(roles.count), sampleRate, channels)
            }
        }
        guard let sess = newSession else {
            statusText = "识别会话创建失败"
            for h in handles { gs_index_close(h) }
            return
        }
        session = sess
        indexHandles = handles

        gs_session_configure(sess, -55.0, 9, 1.55, 1.0)
        gs_session_configure_advanced(sess, 2, 0)

        var policeNote = "未挂载警频"
        if let pp = policePack {
            var err = [CChar](repeating: 0, count: 512)
            let ok = pp.fpIndex.path.withCString { fp in
                pp.dir.path.withCString { dir in
                    policeDurations.withUnsafeBufferPointer { dbuf in
                        gs_session_attach_police(sess, fp, dir, dbuf.baseAddress,
                                                 Int32(policeDurations.count), policeIndex,
                                                 &err, 512)
                    }
                }
            }
            if ok != 0 {
                gs_session_set_police_enabled(sess, 1)
                policeNote = "警频已挂载（\(policeDurations.count) 条音轨）"
            } else {
                policeNote = "警频挂载失败：\(String(cString: err))"
            }
        }

        running = true
        packSummary = packs.map { $0.id }.joined(separator: " + ")
        statusText = "引擎已启动 · \(packs.count) 个库 / \(totalTracks) 条音轨 · " + policeNote
    }

    func stepSnapshot() -> [Double] {
        guard let sess = session else { return [] }
        var out = [Double](repeating: 0, count: 24)
        out.withUnsafeMutableBufferPointer { buf in
            gs_session_step(sess, Date().timeIntervalSince1970, buf.baseAddress)
        }
        return out
    }
}
