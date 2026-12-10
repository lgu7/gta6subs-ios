# 第三方组件与数据来源

本项目自身代码以 AGPL-3.0 发布，但**链接、移植或使用了以下第三方组件与数据**，其权利归各自作者所有。

## 1. 字幕数据与声学指纹数据库

- **来源**：[liusihang/Veyra-LocalizationPlus](https://github.com/liusihang/Veyra-LocalizationPlus)
- **作者**：[liusihang](https://github.com/liusihang)
- **原视频**：BV1fhCNzBEze
- **许可**：GPL-3.0（见上游仓库）
- **使用范围**：本项目使用的 `radio` / `music` / `npc` / `police` 四个资源包中的**全部字幕文本、音轨元数据与声学指纹索引**（`fp_index.bin`、`subtitles.sqlite`、`manifest.json`、`dct.*`、`spectral.*`）均来自该项目的整理与发布。

> 这些数据**不在本仓库中**。仓库只包含代码；资源库需由使用者自行从上游项目取得，并用 `tools/inject_packs.py` 注入。

## 2. C++ 识别引擎

- **来源**：[cuicui-V5/gtavi-radio-zh-android](https://github.com/cuicui-V5/gtavi-radio-zh-android)
- **使用范围**：`Engine/` 下的识别引擎源码移植自该 Android 项目（`app/src/main/cpp`），包括 `recognition_session`、`fp_index`、`audfprint_extractor`、`police_matcher`、`conversation_engine`、`mic_array_dsp`、`spectral_denoiser`、`tracker` 等。
- **许可**：见上游仓库。

## 3. chiaki-ng（PS5 串流协议栈）

- **来源**：[chiaki-ng/chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)
- **许可**：**AGPL-3.0-only-OpenSSL**
- **使用范围**：`Streaming/` 通过 ObjC++ 桥接调用 chiaki-ng 的 C 库；`third_party/chiaki/include` 为其头文件副本（静态库由 CI 构建工件提供，不入库）。
- **影响**：由于链接 AGPL-3.0 组件，本项目整体以 AGPL-3.0 发布。

## 4. 其他构建依赖（不随仓库分发）

| 组件 | 用途 | 许可 |
|---|---|---|
| opus | Opus 音频解码 | BSD-3-Clause |
| json-c | JSON 解析 | MIT |
| libcurl | HTTP | curl |
| OpenSSL | 加密 | Apache-2.0 |
| libevent | 事件循环 | BSD-3-Clause |
| miniupnpc | NAT 穿透 | BSD-3-Clause |
| nanopb / jerasure / gf-complete | 协议序列化与纠删码 | zlib / BSD |

## 免责声明

本项目不主张对上述第三方数据与组件的任何权利，也不随仓库分发这些数据。若相关权利人认为本项目存在不当使用，请通过 Issue 联系，将立即处理。
