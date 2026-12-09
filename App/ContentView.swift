import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: PackStore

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
                    Text("安装包路径")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Text(store.bundlePath)
                        .font(.caption2)
                        .textSelection(.enabled)
                } header: {
                    Text("调试信息")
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
