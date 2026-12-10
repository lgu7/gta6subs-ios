import Foundation
import Combine

/// 管理 PS5 串流连接：注册 → 建流 → 把串流音频喂给识别引擎。
/// 只处理音频，不接收画面（本 App 定位是副屏字幕机）。
final class StreamController: NSObject, ObservableObject {
    @Published var status: String = "未连接"
    @Published var registered: Bool = false
    @Published var streaming: Bool = false
    @Published var nickname: String = ""
    @Published var logLines: [String] = []

    private let client = GSStreamClient()
    private(set) var registKey: Data?
    private(set) var morning: Data?
    weak var engine: EngineCore?

    private var pendingHost: String = ""
    private var pendingPsnId: String = ""
    private var audioBlocks: Int = 0
    private let keyStoreKey = "gs.regist.key"
    private let morningStoreKey = "gs.regist.morning"
    private let hostStoreKey = "gs.regist.host"
    private let psnStoreKey = "gs.regist.psn"

    override init() {
        super.init()
        client.delegate = self
        if let saved = UserDefaults.standard.data(forKey: keyStoreKey),
           let savedMorning = UserDefaults.standard.data(forKey: morningStoreKey) {
            registKey = saved
            morning = savedMorning
            registered = true
            pendingHost = UserDefaults.standard.string(forKey: hostStoreKey) ?? ""
            pendingPsnId = UserDefaults.standard.string(forKey: psnStoreKey) ?? ""
            status = "已加载上次的 regist key"
        }
    }

    var registKeyHex: String {
        guard let key = registKey else { return "" }
        return key.map { String(format: "%02x", $0) }.joined()
    }

    func register(host: String, psnId: String, pin: String) {
        guard !host.isEmpty else { status = "请先填 PS5 的 IP"; return }
        guard !psnId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            status = "PSN Account-ID 必填，不能留空"
            return
        }
        guard pin.count >= 4 else { status = "请填 PS5 上显示的 8 位配对码"; return }
        pendingHost = host
        pendingPsnId = psnId
        status = "注册中… 现在去打开 PS5 的「关联设备」画面，最多等 60 秒"
        append("注册 host=\(host) psn=\(psnId.isEmpty ? "(空)" : psnId)")
        client.registerHost(host, psnId: psnId, pin: pin, ps5: true)
    }

    func connect(host: String, psnId: String, bitrate: Int = 4, codec: Int = 0) {
        guard let key = registKey, let morningData = morning else {
            status = "还没有 regist key / morning，先点注册"
            return
        }
        status = "正在连接…"
        engine?.startStreamSession()
        append("建流 host=\(host) bitrate=\(bitrate)Mbps")
        client.connectHost(host, registKey: key, morning: morningData, psnId: psnId, ps5: true, bitrate: Int32(bitrate), codec: Int32(codec))
    }

    func stop() {
        client.stop()
        streaming = false
        status = "已停止"
    }

    private func append(_ line: String) {
        let stamp = String(format: "%.0f", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 10000))
        logLines.append("[\(stamp)] \(line)")
        if logLines.count > 120 { logLines.removeFirst(logLines.count - 120) }
    }
}

extension StreamController: GSStreamDelegate {
    func streamLog(_ message: String) {
        append(message)
    }

    func streamStateChanged(_ state: String) {
        status = state
        if state.contains("已连接") {
            streaming = true
        }
        if state.contains("结束") || state.contains("失败") {
            streaming = false
        }
    }

    func streamRegistered(_ registKey: Data, morning: Data, nickname: String) {
        self.registKey = registKey
        self.morning = morning
        self.registered = true
        self.nickname = nickname
        UserDefaults.standard.set(registKey, forKey: keyStoreKey)
        UserDefaults.standard.set(morning, forKey: morningStoreKey)
        UserDefaults.standard.set(pendingHost, forKey: hostStoreKey)
        UserDefaults.standard.set(pendingPsnId, forKey: psnStoreKey)
        append("regist key = \(registKeyHex)")
        // 不要立刻建流：PS5 还停在「配对设备」画面时会拒绝控制会话（RP-Application-Reason 80108bff）
        status = "注册成功！现在请在 PS5 上按 PS 键退出配对画面，再点「连接并出字幕」"
    }

    func streamAudioScaled(_ samples: UnsafePointer<Float>, frames: Int32, channels: Int32) {
        let count = Int(frames) * Int(channels)
        guard count > 0 else { return }
        audioBlocks += 1
        if audioBlocks == 1 {
            append("收到第一批串流音频：\(frames) 帧 / \(channels) 声道")
        }
        if audioBlocks % 40 == 0 {
            status = "串流音频接收中…（已收到 \(audioBlocks) 块音频）"
        }
        let buffer = Array(UnsafeBufferPointer(start: samples, count: count))
        engine?.pushStreamPCM(buffer, frames: Int(frames), channels: Int(channels))
    }

    func streamVideoNAL(_ data: UnsafePointer<UInt8>, size: Int) {
        // 不需要画面
    }
}
