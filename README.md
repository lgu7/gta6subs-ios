# GTA6 字幕 iOS（自建版）

内置四大资源库（radio / music / npc / police）的离线音纹字幕 App，支持麦克风收音与 PS5 串流音频识别。
目标：安装后警频**无需导入**，直接从 App 包内读取。

## 目录

```
App/                      Swift 源码
  GTA6SubsApp.swift       入口
  ContentView.swift       主界面（资源库状态）
  PackStore.swift         从 bundle 读取 packs/*/manifest.json
project.yml               XcodeGen 工程定义
.github/workflows/build.yml  云端编译未签名 IPA
```

## 在 GitHub 上编译

1. 新建一个仓库（Private 即可），把本目录所有文件上传上去（保留 `.github/workflows/build.yml`）。
2. 进入仓库 → **Actions** → 左侧 `build-ipa` → **Run workflow**。
3. 约 5~10 分钟后，在该次运行页面底部 **Artifacts** 下载 `GTA6Subs-ipa`。
4. 本地产物是不含资源库的瘦包，需要用 `tools/inject_packs.py` 把 `packs/` 注入后再签名安装。

## 本地注入资源库

```powershell
python tools\inject_packs.py `
  --app-ipa  GTA6Subs-unsigned.ipa `
  --base-ipa D:\gta6\GTA6RadioSubs-unsigned.ipa `
  --police   D:\gta6\police_pack `
  --out      D:\gta6\GTA6Subs-full-unsigned.ipa
```

## 里程碑

- M1 工程骨架 / 云端编译 / 包内四库识别状态（当前）
- M2 C++ 识别引擎 + 麦克风采音 + 字幕渲染
- M3 chiaki-ng 串流 + 串流内音频接入识别
