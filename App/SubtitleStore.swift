import Foundation
import SQLite3

struct SubtitleCue {
    let start: Double
    let end: Double
    let zh: String
    let src: String
    let speaker: String
}

final class PackDatabase {
    let packId: String
    private var db: OpaquePointer?
    private let usesCanon: Bool

    init?(packId: String, path: String) {
        self.packId = packId
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            return nil
        }
        usesCanon = PackDatabase.columnExists(db: db, table: "tracks", column: "canon_id")
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    private static func columnExists(db: OpaquePointer?, table: String, column: String) -> Bool {
        guard let db else { return false }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "pragma table_info(\(table))", -1, &stmt, nil) == SQLITE_OK else {
            return false
        }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let c = sqlite3_column_text(stmt, 1) {
                if String(cString: c) == column { return true }
            }
        }
        return false
    }

    func title(forTrack n: Int) -> String {
        guard let db else { return "" }
        let sql = usesCanon
            ? "select coalesce(station_zh,'') from tracks where n=?"
            : "select coalesce(station_zh,'') || ' · ' || coalesce(title,'') from tracks where n=?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return "" }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(n))
        guard sqlite3_step(stmt) == SQLITE_ROW else { return "" }
        if let c = sqlite3_column_text(stmt, 0) {
            return String(cString: c)
        }
        return ""
    }

    func cues(forTrack n: Int) -> [SubtitleCue] {
        guard let db else { return [] }
        let sql: String
        if usesCanon {
            sql = """
            select c.a, c.b, coalesce(c.zh,''), coalesce(c.src,''), coalesce(c.speaker,'')
            from cue c join tracks t on t.canon_id = c.canon_id
            where t.n = ? order by c.a
            """
        } else {
            sql = """
            select a, b, coalesce(zh,''), coalesce(src,''), coalesce(speaker,'')
            from cue where n = ? order by a
            """
        }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(n))
        var out: [SubtitleCue] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let a = sqlite3_column_double(stmt, 0)
            let b = sqlite3_column_double(stmt, 1)
            let zh = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
            let src = sqlite3_column_text(stmt, 3).map { String(cString: $0) } ?? ""
            let spk = sqlite3_column_text(stmt, 4).map { String(cString: $0) } ?? ""
            out.append(SubtitleCue(start: a, end: b, zh: zh, src: src, speaker: spk))
        }
        return out
    }
}

final class SubtitleStore {
    private var databases: [String: PackDatabase] = [:]
    private var loadedPackId: String = ""
    private var loadedTrack: Int = -1
    private var loadedCues: [SubtitleCue] = []

    func configure(packs: [EnginePack]) {
        databases.removeAll()
        for pack in packs {
            if let db = PackDatabase(packId: pack.id, path: pack.subtitles.path) {
                databases[pack.id] = db
            }
        }
        loadedPackId = ""
        loadedTrack = -1
        loadedCues = []
    }

    func title(packId: String, track: Int) -> String {
        guard let db = databases[packId] else { return packId }
        if packId == "police" { return "警察无线电" }
        return db.title(forTrack: track)
    }

    func cue(packId: String, track: Int, position: Double) -> SubtitleCue? {
        guard let db = databases[packId] else { return nil }
        if packId != loadedPackId || track != loadedTrack {
            loadedPackId = packId
            loadedTrack = track
            loadedCues = db.cues(forTrack: track)
        }
        for cue in loadedCues {
            if position >= cue.start - 0.35 && position <= cue.end + 0.60 {
                return cue
            }
        }
        return nil
    }
}
