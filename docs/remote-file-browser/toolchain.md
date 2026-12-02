# 工具链安装记录（Windows x64）

> 安装时间：2026-12-01 23:00–23:45（Asia/Shanghai）
> 安装原则：官方推荐方式 + 默认安装位置；能复用已装组件就复用（不重复装 VS）。

## 0. 结果一览

| 组件 | 版本 | 安装方式 | 默认位置 |
| --- | --- | --- | --- |
| rustup | 1.29.3 | `winget install Rustlang.Rustup` | `%USERPROFILE%\.rustup` |
| Rust（stable-x86_64-pc-windows-msvc） | rustc/cargo 1.100.1 | `rustup toolchain install` | `%USERPROFILE%\.rustup\toolchains\stable-x86_64-pc-windows-msvc` |
| rustfmt / clippy | 1.11.0 / 0.1.100 | 随工具链 | 同上 |
| FVM | 4.3.2 | `scoop install fvm`（extras 桶） | `%USERPROFILE%\scoop\apps\fvm\current` |
| Flutter（仓库钉住版本） | 3.41.9（Dart 3.11.5） | `fvm install`（读 `.fvmrc`） | `%USERPROFILE%\fvm\versions\3.41.9` |
| flutter_rust_bridge_codegen | 2.12.0（与 `Cargo.toml` 的 `=2.12.0` 一致） | `cargo install flutter_rust_bridge_codegen --version 2.12.0 --locked` | `%USERPROFILE%\.cargo\bin` |
| cargo-expand | 1.0.129 | 由 codegen 自动安装（缺失时它自己 `cargo install`） | `%USERPROFILE%\.cargo\bin` |
| MSVC + Windows SDK | MSVC 14.52.37025 / SDK 10.0.26100.0 | **复用已装** Visual Studio Community 2026（18.12.1） | `C:\Program Files\Microsoft Visual Studio\18\Community` |
| JDK（Flutter 使用） | Zulu 21.0.12（`flutter config --jdk-dir`） | 复用已装 scoop `zulu21-jdk` | `%USERPROFILE%\scoop\apps\zulu21-jdk\current` |
| Android SDK | build-tools 36.0.0 / platforms android-36 + android-37.0 / NDK 28.2.13676358 | cmdline-tools + `sdkmanager`（许可已接受） | `C:\Users\Steve\AppData\Local\Android\Sdk` |
| Android cmdline-tools | 19.0（classic，位于 `cmdline-tools/latest`）；23.0（新版，`cmdline-tools/new`） | 官方 zip 解包 | 同上 |
| Rust Android targets | aarch64 / armv7 / x86_64 / i686 `-linux-android(eabi)` | `rustup target add` | `%USERPROFILE%\.rustup\toolchains\...\lib\rustlib\` |

`flutter doctor`：Flutter / Windows / Android toolchain / Chrome / Visual Studio / Network 全绿。

## 1. 关键决策与踩过的坑

1. **不需要安装 VS Build Tools**：winget 装 `Microsoft.VisualStudio.2022.BuildTools` 失败（非提权环境，`setup.exe` 退出码 1）。
   查 `vswhere` 发现机器上已有 **Visual Studio Community 2026（18.12.1）**，且带
   `Microsoft.VisualStudio.Component.VC.Tools.x86.x64`（MSVC 14.52）与 Windows 10 SDK 10.0.26100。
   Rust 的 msvc 目标与 Flutter Windows 构建都能直接用它，所以放弃 Build Tools（省 ~5 GB 与一次提权）。
2. **代理是必需的**：直连 `static.rust-lang.org` / `github.com` 时 rustup 与 fvm 的 git clone 会长时间停滞。
   系统代理（Clash Verge）在 `127.0.0.1:13751`，配置进用户环境变量后一次通过（rust 1.3 GB / Flutter 1.2 GB 均在数分钟内完成）。
3. **Android cmdline-tools 新旧并存**：新版（23.0）把 `sdkmanager --licenses` 移除了，`flutter doctor` 会报
   “Android license status unknown”。处理办法：把 classic 版（19.0）放到 `cmdline-tools/latest`，新版挪到 `cmdline-tools/new`。
4. **JDK 版本**：机器默认 `JAVA_HOME` 是 Zulu **25**，而仓库 CI 用 **21**（AGP/Gradle 8.14 对 25 未验证）。
   用 `flutter config --jdk-dir=...zulu21-jdk\current` 让 Flutter/Gradle 走 21，**没有改全局 `JAVA_HOME`**（避免影响你其它项目）。
5. **Rust 工具链首次安装损坏**：winget 的 `rustup-init` 与手动 `rustup toolchain install` 并发写同一目录，
   导致 `missing manifest in toolchain`。清空 `%USERPROFILE%\.rustup\toolchains\stable-x86_64-pc-windows-msvc` 后重装即好。

## 2. 网络代理（**临时使用，不要持久化**）

直连 `github.com` / `static.rust-lang.org` 可能很慢，构建时**只给当前会话**设代理即可：

```powershell
# 仅当前 PowerShell 会话有效
$env:HTTP_PROXY = 'http://127.0.0.1:13751'
$env:HTTPS_PROXY = 'http://127.0.0.1:13751'
$env:NO_PROXY = 'localhost,127.0.0.1,::1'
```

- **不要**写进用户环境变量（`setx`）或 `git config --global http.proxy`：它会影响之后所有工具，
  且用户换网络后不会自动失效。本机曾短暂设置过，已在交付后全部还原（用户环境变量、git 全局配置、
  `~/.gradle/gradle.properties` 均已清除）。
- Gradle wrapper 下载时 JVM 不读环境变量，需要时用 `GRADLE_OPTS` 临时传：
  `$env:GRADLE_OPTS='-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=13751 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=13751'`（同样只对当前会话有效）。
- LocalSend 自身测局域网传输不要走代理：Rust 客户端本来就 `no_proxy()`
  （`packages/core/src/http/client/mod.rs:283`），不受影响。

## 3. 验证过的命令与结果

```powershell
# Rust：core crate（含新增 fs 模块）编译通过
cd D:\AI\AAA\localsend\packages\core
cargo check --features full          # Finished dev profile（0 error）
cargo test  --features full --lib http::server::fs
#   running 9 tests ... test result: ok. 9 passed; 0 failed
#   覆盖：绝对路径/..、Windows 保留名与盘符、控制字符、Unicode 归一化、
#         Range 解析（前后缀/越界/多段/非法头）、常量时间比较、root id 校验、头字段清洗

cargo test --features full
#   127 个测试：126 通过，1 失败
#   失败的是 model::transfer::tests::formats_nanosecond_timestamp —— Windows 的
#   SystemTime 只有 100 ns 精度（123456789 ns → 1234567），该测试在 Linux CI 才成立，
#   与本次 fs 改动无关（transfer.rs 未被修改）。

# FRB 层
cd D:\AI\AAA\localsend\packages\localsend_isolates\rust
cargo check                          # Finished dev profile（0 error）

# Flutter
cd D:\AI\AAA\localsend\app
fvm flutter pub get                  # Got dependencies in D:\AI\AAA\localsend
fvm flutter --version                # Flutter 3.41.9 • Dart 3.11.5
fvm flutter analyze                  # No issues found! (ran in 34.9s)

# FRB codegen（已实际跑通）
cd ..\packages\localsend_isolates
flutter_rust_bridge_codegen generate
#   Done!
#   新生成：lib/rust/api/fs.dart、lib/rust/api/fs.freezed.dart、rust/src/frb_generated.rs 增量
#   已就地改写：lib/rust/api/server.dart（新增 RsServerEvent.fsRequest / respondFs /
#              setFileBrowser / startServer 的 fileBrowser 参数）
#   注意：codegen 生成的 Dart 未经格式化（因为 dart 不在 PATH），需再跑一次
#         fvm dart format lib（packages/localsend_isolates 下，page_width 150）
```

## 4. 日常命令速查

```powershell
# 让当前会话拿到全部工具
$env:Path = "$env:USERPROFILE\.cargo\bin;$env:USERPROFILE\scoop\shims;$env:Path"

# Rust
cd D:\AI\AAA\localsend\packages\core
cargo test   --features full
cargo clippy --features full
cargo fmt

# Flutter / Dart（务必用 fvm，系统没有全局 flutter）
cd D:\AI\AAA\localsend\app
fvm flutter pub get
fvm dart run build_runner build --delete-conflicting-outputs
fvm dart run slang
fvm flutter analyze
fvm flutter test

# FRB 重新生成绑定（改了 packages/localsend_isolates/rust/src/api/*.rs 之后必跑）
cd D:\AI\AAA\localsend\packages\localsend_isolates
flutter_rust_bridge_codegen generate

# 构建
cd D:\AI\AAA\localsend\app
fvm flutter build windows --release
fvm flutter build apk --release          # cargokit 会自动用 NDK 28.2 交叉编译 Rust
```

Android 交叉编译需要的环境（cargokit 会读取）：

```powershell
$env:ANDROID_HOME    = 'C:\Users\Steve\AppData\Local\Android\Sdk'
$env:ANDROID_NDK_HOME = 'C:\Users\Steve\AppData\Local\Android\Sdk\ndk\28.2.13676358'
$env:JAVA_HOME       = 'C:\Users\Steve\scoop\apps\zulu21-jdk\current'
```

### Windows 安装包（Inno Setup）

仓库自带的 `support/scripts/compile_windows_exe-inno.iss` 可直接出安装包（不需要 VS/签名）：

```powershell
# 1) 安装 Inno Setup（winget 会装到当前用户，无需管理员）
winget install --id JRSoftware.InnoSetup --exact

# 2) 准备 payload：Release 产物 + 图标 + VC 运行库
$payload='D:\AI\AAA\inno-payload'; $out='D:\AI\AAA\inno-out'
Copy-Item 'D:\AI\AAA\localsend\app\build\windows\x64\runner\Release\*' $payload -Recurse -Force
Copy-Item 'D:\AI\AAA\localsend\app\assets\packaging\logo.ico' $payload -Force
Copy-Item 'D:\AI\AAA\localsend\support\build\windows\x64\*' $payload -Recurse -Force

# 3) 编译（未签名构建必须加这两个 /D 开关）
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" `
  "/DPayloadDir=$payload" "/DResultDir=$out" /DSkipSignTool /DSkipMsixHelper `
  'support\scripts\compile_windows_exe-inno.iss'
# 产物：D:\AI\AAA\inno-out\localsend.exe
```

- `/DSkipSignTool`：`.iss` 里 `SignTool=MySignTool`，不签就跳过；
- `/DSkipMsixHelper`：Windows 的 `Add-AppxPackage` 拒绝未签名 msix，未签名构建按脚本注释不打包该 helper；
- 静默验证安装：`localsend.exe /VERYSILENT /CURRENTUSER /DIR=<临时目录>`，之后 `unins000.exe /VERYSILENT` 卸载。

### 发布到 GitHub Releases

```powershell
gh release create v1.19.0-fs.1 --repo Kangmori/localsend `
  --title "..." --notes-file RELEASE_NOTES.md `
  LocalSend-1.19.0-remote-fs-win-x64-setup.exe `
  LocalSend-1.19.0-remote-fs-android-arm64.apk CHANGES.patch SHA256SUMS.txt
```
## 5. 构建期踩到的坑（Windows / Android）

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `connectivity_plus_plugin.cpp(...): error C2220: 以下警告被视为错误 / warning C4819` | 系统代码页 936，插件源码是 UTF-8 | 构建前 `$env:CL='/utf-8'`（MSBuild 会把它透传给 cl.exe） |
| `file INSTALL cannot find ".../app/windows/localsend_msix_helper.msix"` | 该 .msix 是发布流水线的构建产物，浅克隆里没有 | 用 Windows SDK 的 `makepri.exe` + `makeappx.exe` 从 `support/build/msix/content` 生成（命令见 [DELIVERY.md](DELIVERY.md#6-复现构建)） |
| Gradle wrapper 下载失败（`HttpURLConnection` 读超时） | JVM 不读 `HTTP_PROXY` 环境变量 | 当前会话设 `GRADLE_OPTS=-Dhttp(s).proxyHost/Port`（**不要**写 `~/.gradle/gradle.properties`，会让之后所有构建都走代理） |
| `GRADLE_OPTS` 里写 `-Dhttp.nonProxyHosts=localhost|127.0.0.1` 报「'127.0.0.1' 不是内部或外部命令」 | `|` 被 cmd 当成管道 | 去掉 nonProxyHosts，或改用 `\"` 转义 |
| `flutter build apk --release` 需要签名 | 仓库 `release` 构建类型强制用 `key.properties` | 生成侧载密钥 `app/android/localsend-sideload.jks` + `key.properties`（两者都在 `.gitignore` 里） |
| 只想出 arm64 包 | 默认打三种 ABI | `--target-platform android-arm64`（产出的 `libapp.so`/`libflutter.so`/Rust .so 只有 arm64-v8a） |

产物（`D:\AI\AAA\dist`）：`LocalSend-win-x64.zip`（25.8 MB）、`LocalSend-android-arm64.apk`（46.1 MB，arm64-v8a，侧载签名）。

## 6. 与"侧载安装"相关的说明

你说明会自行侧载，因此前一份文档里因为 Google Play 政策而否定
`MANAGE_EXTERNAL_STORAGE` 的结论**不再适用**。但设计仍然建议走 SAF，原因与政策无关：

- SAF 给的是**可持久化的目录授权**，用户能精确控制"共享哪个目录"，比整盘授权更符合"网盘"语义；
- `MANAGE_EXTERNAL_STORAGE` 在 Android 11+ 仍需用户在系统设置里手动开启，且对
  `/Android/data` 等目录依然无效；
- 我们的协议只把 `rootId` 发给对端，SAF 与整盘授权在这层抽象下**完全等价**，实现可以后加。

也就是说：侧载不影响当前协议设计，后续如果确实要"整盘浏览"，只需在应用侧多一个
`FsRootKind::Local`（Android 上直接 `dart:io` 读 `/storage/emulated/0`）的根，Rust 侧零改动。
