import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: PackStore
    @StateObject private var engine = EngineCore()

    var body: some View {
        NavigationView {
            List {
                Section {
                    if store.packs.isEmpty {
                        Text(store.lastError.isEmpty ? "没有找到资源库" : store.lastError)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(store.packs) { pack in
                            PackRow(pack: pack)
                        }
                    }
                } header: {
                    Text("内置资源")
                }

                Section {
                    Text(engine.statusText)
                        .font(.footnote)
                        .foregroundColor(engine.running ? .green : .secondary)
                    Button(engine.running ? "重新加载引擎" : "启动识别引擎") {
                        engine.startEngine()
                    }
                } header: {
                    Text("识别引擎")
                }

                Section {
                    Text(store.bundlePath)
                        .font(.caption2)
                        .textSelection(.enabled)
                } header: {
                    Text("安装包路径")
                }
            }
            .navigationTitle("GTA6 字幕")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("重新扫描") { store.reload() }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear { store.reload() }
    }
}

struct PackRow: View {
    let pack: PackSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(pack.id)
                    .font(.headline)
                Spacer()
                Text(pack.format)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Text("\(pack.files.count) 个文件 · \(pack.sizeText)")
                .font(.caption)
                .foregroundColor(.secondary)
            if pack.tracks > 0 {
                Text("音轨 \(pack.tracks) · 字幕 \(pack.cues)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView().environmentObject(PackStore())
    }
}
