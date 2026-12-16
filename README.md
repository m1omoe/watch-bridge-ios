# WatchBridgeIOS（路线 A 本机测试 App · 脚手架）

WatchBridge 路线 A 的 iPhone 本机验证 App 最小脚手架：Apple ID 登录 → 注册手表 UDID →
主/表分别申请描述文件并重签名 → 回环装 iPhone 宿主 → 系统 Watch App 推表。
背景与可行性评估见 `../REPORT.md`。

> **当前状态：只有脚手架，核心未实现。** SwiftUI 壳、Rust FFI 表面、Xcode 工程、CI
> 流水线齐全；四个按钮调用 Rust 核心后只会返回 `WB_NOT_IMPLEMENTED`
> （空输入返回 `WB_INVALID_ARG`），日志区会如实显示，绝不假装成功。
> vendored isideload 尚未接入，接入点以 TODO 注释标在 `rust/wbcore/src/lib.rs`。

## 结构

```
app/
├── WatchBridgeIOS.xcodeproj/     Xcode 工程（objectVersion 77，同步文件夹组）
│   └── xcshareddata/xcschemes/WatchBridgeIOS.xcscheme   共享 scheme
├── WatchBridgeIOS/               SwiftUI 壳（同步文件夹，新增文件自动入 target）
│   ├── WatchBridgeIOSApp.swift   @main 入口
│   ├── ContentView.swift         输入框 + 四按钮 + 日志滚动区
│   ├── LogStore.swift            @MainActor 日志存储（日志可见是硬要求）
│   ├── WBCore.swift              wbcore C ABI 的 Swift 封装
│   ├── WatchBridgeIOS-Bridging-Header.h   #import "wbcore.h"
│   └── Info.plist                空文件，真实 plist 由 build settings 生成
├── rust/wbcore/                  Rust 核心 crate（staticlib → libwbcore.a）
│   ├── Cargo.toml
│   ├── include/wbcore.h          FFI 头文件（单一事实源）
│   └── src/lib.rs                C ABI 导出（当前全是 not-implemented 桩）
└── Libs/                         libwbcore.a 的期望位置（构建时拷入，不入库）
```

关键约定：

- App 名 `WatchBridgeIOS`，bundle id `com.m1omoe.watchbridgeios`，
  deployment target iOS 17.0，仅 iPhone（`TARGETED_DEVICE_FAMILY = 1`）。
- FFI 约定：返回 `int32` 状态码（0 成功 / 1 未实现 / 2 参数无效 /
  3 需 2FA，`wb_submit_2fa` 续跑），失败信息写入
  调用方提供的错误缓冲；输入是借用 C 字符串，无所有权跨界，无 free 函数。
- 工程链接 `Libs/libwbcore.a`（Frameworks 阶段显式引用 +
  `LIBRARY_SEARCH_PATHS = $(SRCROOT)/Libs`）；
  `HEADER_SEARCH_PATHS = $(SRCROOT)/rust/wbcore/include` 让 bridging header
  直接引用 crate 里的 `wbcore.h`，不复制一份。
- 密码只存在于界面 `@State` 和登录调用期间的借用 C 字符串：不落盘、不进日志，
  点登录即清空输入框。

## 构建

### CI（无 Mac 的主路线）

1. 新建空仓库，把本目录（`app/`）的**内容**作为仓库根目录推上去
   （即仓库根有 `WatchBridgeIOS.xcodeproj`、`WatchBridgeIOS/`、`rust/`、`Libs/`）。
2. 把 `../build.yml` 的内容粘贴到仓库的 `.github/workflows/build.yml`
   （路径必须一字不差，放在 `.github/build.yml` 不会触发）。
3. push 源码到 `main` 或手动 Run workflow（只改 workflow 文件本身不触发
   构建，paths 过滤所致，属预期行为）。流水线：装 Rust `aarch64-apple-ios`
   target → `cargo build --release` → 拷 `libwbcore.a` 到 `Libs/` →
   `xcodebuild CODE_SIGNING_ALLOWED=NO` → 打包未签名 IPA → upload-artifact。
4. 下载 artifact `WatchBridgeIOS-unsigned`，用 SideStore / 自有证书签名装机。
   打包步骤会打印包内 `CFBundleIdentifier` / `MinimumOSVersion` /
   `CFBundleDisplayName` 三个值，核对无误再装。

### 本地（有 Mac 时）

```sh
rustup target add aarch64-apple-ios
cargo build --release --target aarch64-apple-ios --manifest-path rust/wbcore/Cargo.toml
mkdir -p Libs
cp rust/wbcore/target/aarch64-apple-ios/release/libwbcore.a Libs/
xcodebuild -project WatchBridgeIOS.xcodeproj -scheme WatchBridgeIOS \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  ARCHS=arm64 CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
# 未签名 IPA：把 build/Build/Products/Release-iphoneos/WatchBridgeIOS.app
# 放进 Payload/ 后 zip，改名 .ipa
```

注意：模拟器（`aarch64-apple-ios-sim` / x86_64）没有编 `libwbcore.a`，
当前只支持真机 arm64 构建；要跑模拟器需另编对应 target 的静态库。

## 后续接入（未做）

按 `rust/wbcore/src/lib.rs` 里的 TODO 逐个接 vendored isideload
（参考副本在 `~/workspace/watchbridge-eval/repo/vendor/isideload`，只读，
尚未 vendor 进本仓库）：`wb_login` 接 auth + anisette，`wb_register_watch`
接 `ensure_device_registered(Watchos)`，`wb_sign` 接 `sign_app` + apple-codesign，
`wb_install_host` 接 AFC + installation_proxy（传输层换回环 provider）。
签名/装宿主还需要 IPA 文件选择 UI，当前按钮传空路径、如实报 invalid-arg。
`wb_submit_2fa` / `wb_set_pairing_file` 的 Swift 封装已备好，但界面尚无
2FA 输入框与 pairing 文件导入入口，接真核心时一并补。
