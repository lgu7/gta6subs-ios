import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: PackStore
    @StateObject private var engine = EngineCore()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    subtitlePanel
                    controlPanel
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
        .onAppear { store.reload() }
    }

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
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
        .background(Color.black.opacity(0.85))
        .foregroundColor(.white)
        .cornerRadius(14)
    }

    private var controlPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("识别引擎")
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
            Button(engine.view.running ? "停止" : "开始识别（麦克风）") {
                if engine.view.running {
                    engine.stop()
                } else {
                    engine.start()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
    }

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
