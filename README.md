# GTA6 中文字幕（iOS 副屏版）

> 把 iPad 变成 GTA6 的实时中文字幕副屏：离线声纹识别，四大数据库全部内置，支持 PS5 串流内部音频直接出字幕。

---

## 这是什么

GTA6 里的电台节目、电台歌曲、路人 NPC 闲聊、警用无线电全是英文语音。这个 App 通过**声学指纹比对**，在本地实时判断正在播放的是哪一段音频，然后把对应的中文字幕显示出来——**不联网、不上传音频、不依赖云端 ASR**。

它面向的使用场景很具体：**PS5 在电视上跑游戏，iPad 摆在旁边当字幕副屏**。

## 功能特性

### 四大数据库全部内置，装完即用

| 库 | 内容 | 音轨 | 字幕 |
|---|---|---:|---:|
| `radio` | 电台节目 | 5,056 | 33,397 |
| `music` | 电台音乐 | 798 | 32,172 |
| `npc` | 路人对话 | 35,485 | 82,134 |
| `police` | 警用无线电 | 1,128,302 | 1,112,193 |

合计 **116 万+ 音轨**。其中警频库 **2.05 GB** 随 IPA 一起内置，**不再需要手动导入 zip**——这是同类方案里最麻烦的一步，本项目彻底去掉。

### 两种识别音源

- **PS5 串流音频（推荐）**：通过 Remote Play 协议直接取游戏内部音频，纯音频模式不传画面，识别准确率远高于外放收音
- **麦克风识别**：不需要任何串流配置，把 iPad 放在电视/音箱附近即可

### 为"副屏"设计的字幕显示

- **双域同屏**：警频/NPC（前景）与电台/音乐（背景）可同时显示两行；**警频在上、字号更大，电台在下、约 58% 字号**
- **全屏字幕模式**：黑底、超大字号、居中，摆在电视旁一眼可读，点任意位置退出
- **字号可调**：60%～200% 无级调节，实时预览并持久保存
- **配色区分**：警频蓝 / NPC 绿 / 电台粉
- 深色**液态玻璃**界面（`ultraThinMaterial` 毛玻璃卡片 + 渐变描边 + 柔光投影）

### 识别状态实时可见

锁定状态（监听中 / 切换中 / 已锁定 / 信号丢失）、当前电台与曲目、置信度、音量 dB、匹配耗时、串流音频块计数——出问题时能直接看出卡在哪一层。

## 技术架构

```
PS5 ──RemotePlay──> chiaki-ng ──Opus──> 解码 ──PCM 48k──> 识别引擎 ──> 字幕
                                                  ▲
                                          麦克风 ─┘（可选）
```

- **识别引擎**：C++20 离线声纹引擎，11025 Hz / 512 FFT / 256 hop，多尺度窗口（2.35 s / 4.5 s）+ 4 相位 STFT + EQ 抽峰 + MCRA 降噪 + GCC-PHAT 波束
- **警频匹配**：WVT1 变体互相关 + SPF1 频谱模板校验 + 频带包络 NCC 三层验证
- **串流**：基于 [chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)，手动 IP 注册 + 8 字节 PSN Account-ID + `RP-Key` 作为 `morning` 参与控制会话密钥协商；视频压到 360p30 只保音频
- **界面**：SwiftUI，iOS 16+，全深色，横竖屏自适应
- **工程**：[XcodeGen](https://github.com/yonaskolb/XcodeGen) 生成工程，GitHub Actions 云端编译未签名 IPA

## 下载

| 渠道 | 文件 | 说明 |
|---|---|---|
| **GitHub Release** | `GTA6Subs-M5-full-unsigned.ipa` | **完整包（1.97 GB）**，四库全内置，装完即用 |
| GitHub Release | `GTA6Subs-slim-unsigned.ipa` | 瘦包（7 MB），不含资源库，需自行注入 |
| **百度网盘**（国内分流） | `GTA6Subs-M5-full-unsigned.ipa` | <https://pan.baidu.com/s/1Dl3BQliqc2I-jWvf27R9iw?pwd=4882> 提取码：`4882` |
| **夸克网盘**（国内分流） | `GTA6Subs-M5-full-unsigned.ipa` | <https://pan.quark.cn/s/1225afb051be> |

> 国内网络访问 GitHub 下载大文件可能很慢，**建议优先走百度网盘或夸克网盘分流**。
> 两个网盘里的文件与 Release 中的完整包**完全一致**，下载后可直接签名安装。

## 安装

本项目产出的是**未签名 IPA**，需要自行签名安装（TrollStore / 自有开发者证书 / 其他签名工具均可）。

```text
1. 下载你自行构建的 GTA6Subs-full-unsigned.ipa
2. 用 TrollStore 或签名工具安装
3. 打开 App，引擎会自动挂载四个内置库
```

> 安装 2 GB 完整包时，TrollStore 解包 + 安装的峰值占用约 4 GB，请预留空间。

## 使用

### 麦克风模式

直接点「麦克风识别」，允许麦克风权限即可。

### PS5 串流模式

1. PS5：`设置 → 系统 → 远程游玩 → 启用远程游玩`
2. 同一菜单进入 `关联设备`，记下 8 位配对码（**画面要保持打开**）
3. App 内填写：PS5 的 IPv4、PSN Account-ID、配对码 → 点「注册」
4. 看到「注册成功：<主机名>」后，**在 PS5 上按 PS 键退出配对画面**
5. 点「连接并出字幕」

**PSN Account-ID** 支持两种写法：
- 十进制（例如 `4138393227595002510`）
- Base64（8 字节，12 字符、以 `=` 结尾，例如 `jrKu37aGbjk=`）—— **推荐**，这是 PS5 实际校验的形式

## 从源码构建

### 云端编译（无需 Mac）

推送到 GitHub 后，`Actions → build-ipa → Run workflow`：

- `build` 任务：生成 App 并打包成不含资源库的瘦 IPA（约 7 MB）
- `chiaki` 任务（仅手动触发）：交叉编译 arm64-iOS 版 chiaki-ng 及其依赖，产出静态库工件

### 本地注入资源库

瘦 IPA 需要注入资源库才能运行：

```powershell
python tools/inject_packs.py `
  --app-ipa  GTA6Subs-unsigned.ipa `
  --base-ipa <含 radio/music/npc 的底包.ipa> `
  --police   <police_pack 目录> `
  --out      GTA6Subs-full-unsigned.ipa
```

资源库来源见下方「数据来源」。

### 目录结构

```
App/          SwiftUI 界面、音频采集、引擎封装
Engine/       C++ 识别引擎 + C 桥接层（从 Android 版移植）
Streaming/    chiaki-ng 的 ObjC++ 桥接与串流控制
third_party/  chiaki 头文件（静态库由 CI 工件提供，不入库）
tools/        patch_chiaki.py / inject_packs.py
cmake/        FindOpus.cmake 等构建辅助
```

## 已知限制

- **PS5 自动扫描不可用**：iOS 发送 UDP 广播需要 `com.apple.developer.networking.multicast` 受管权限，非开发者签名无法获得。**必须手动填写 IP**（只需填一次）。
- 配对码每次进入「关联设备」都会变化，注册时必须使用最新那个。
- PS5 串流音频是单路混音，双域分离效果取决于当时的混音；只有一路时就是单行显示。
- 仅支持 iOS 16 及以上、arm64 设备。

## 数据来源与鸣谢

**本项目的全部字幕数据与声学指纹数据库，均来自原作者 [liusihang](https://github.com/liusihang) 的开源项目 [Veyra-LocalizationPlus](https://github.com/liusihang/Veyra-LocalizationPlus)。**

- 原项目：<https://github.com/liusihang/Veyra-LocalizationPlus>（GPL-3.0）
- 原作者相关视频：**BV1fhCNzBEze**
- 音频指纹与字幕数据库的整理、听译、校对、声学建模工作均由原作者团队完成；本项目**只做识别与显示**，不重新生成任何字幕数据。

同时感谢：

- [cuicui-V5/gtavi-radio-zh-android](https://github.com/cuicui-V5/gtavi-radio-zh-android)：C++ 识别引擎与资源包格式（本项目的 iOS 引擎即移植自该项目）
- [chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)：PS5 Remote Play 协议栈

## AI 辅助创作声明

**本项目由 AI 辅助创作**：代码编写、移植、调试、构建流水线搭建与问题定位均在 AI 辅助下完成，作者负责需求定义、实机验证与最终决策。

## 许可证

本项目以 **AGPL-3.0** 发布（见 [LICENSE](LICENSE)）。原因：串流部分链接了 AGPL-3.0 的 chiaki-ng，因此整体需遵循 AGPL-3.0——**若你分发本项目的修改版或二进制，必须一并提供完整源码**。

第三方组件与数据的许可说明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 免责声明

本项目仅供**个人学习与技术研究**使用，不提供任何游戏资源或字幕数据的下载。游戏音频、字幕文本及相关素材的版权归原权利人所有；若相关权利人提出异议，本项目将立即停止分发相关数据与代码。

请勿将本项目用于商业用途。
