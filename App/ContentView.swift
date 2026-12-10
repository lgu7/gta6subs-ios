import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: PackStore
    @StateObject private var engine = EngineCore()
    @StateObject private var stream = StreamController()

    @State private var host: String = ""
    @State private var psnId: String = ""
    @State private var pin: String = ""

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    subtitlePanel
                    sourcePanel
                    streamPanel
                    packPanel
                }
                .padding()
            }
            .navigationTitle("GTA6 中文字幕")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("重新扫描") { store.reload() }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear {
            store.reload()
            stream.engine = engine
        }
    }

    // MARK: - 字幕区

    private var subtitlePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(engine.view.stateLabel)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.25))
                    .cornerRadius(6)
                Spacer()
                Text(String(format: "%.0f dB · 置信 %.0f%%",
                            engine.view.levelDb, engine.view.confidence * 100))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Text(engine.view.trackName.isEmpty ? "—" : engine.view.trackName)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(engine.view.subtitle.isEmpty ? "（等待识别…）" : engine.view.subtitle)
                .font(.system(size: 26, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(4)
                .minimumScaleFactor(0.6)
            if !engine.view.sourceText.isEmpty {
                Text(engine.view.sourceText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
        .background(Color.black.opacity(0.85))
        .foregroundColor(.white)
        .cornerRadius(14)
    }

    // MARK: - 音源

    private var sourcePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("识别音源")
                .font(.footnote)
                .foregroundColor(.secondary)
            Text(engine.view.statusText)
                .font(.footnote)
                .foregroundColor(engine.view.running ? .green : .secondary)
            if !engine.view.packName.isEmpty {
                Text(engine.view.packName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 10) {
                Button("麦克风识别") {
                    engine.start()
                }
                .buttonStyle(.bordered)

                Button("停止全部") {
                    engine.stop()
                    stream.stop()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
    }

    // MARK: - PS5 串流

    private var streamPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PS5 串流（只用音频）")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer()
                Text(stream.streaming ? "串流中" : (stream.registered ? "已注册" : "未连接"))
                    .font(.caption2)
                    .foregroundColor(stream.streaming ? .green : .secondary)
            }

            TextField("PS5 的 IPv4，例如 192.168.1.105", text: $host)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            TextField("PSN Account-ID（留空也可先试）", text: $psnId)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            TextField("配对码 PIN（PS5 设置→系统→远程游玩→关联设备）", text: $pin)
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)

            Text(stream.status)
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                Button("注册") {
                    stream.register(host: host, psnId: psnId, pin: pin)
                }
                .buttonStyle(.bordered)

                Button("连接并出字幕") {
                    stream.connect(host: host, psnId: psnId)
                }
                .buttonStyle(.borderedProminent)

                Button("断开") {
                    stream.stop()
                }
                .buttonStyle(.bordered)
            }

            if !stream.registKeyHex.isEmpty {
                Text("regist key: \(stream.registKeyHex)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }

            if !stream.logLines.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(stream.logLines.suffix(12), id: \.self) { line in
                        Text(line)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
    }

    // MARK: - 资源库

    private var packPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("内置资源")
                .font(.footnote)
                .foregroundColor(.secondary)
            if store.packs.isEmpty {
                Text(store.lastError.isEmpty ? "没有找到资源库" : store.lastError)
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ForEach(store.packs) { pack in
                    HStack {
                        Text(pack.id).font(.subheadline)
                        Spacer()
                        Text("\(pack.files.count) 文件 · \(pack.sizeText)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView().environmentObject(PackStore())
    }
}
