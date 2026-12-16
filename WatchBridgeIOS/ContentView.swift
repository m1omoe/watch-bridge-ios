import SwiftUI

/// Minimal experiment shell for WatchBridge route A.
///
/// Four buttons map 1:1 onto the wbcore FFI calls (login / register watch /
/// sign / install host). The core is a scaffold stub right now, so every call
/// returns WB_NOT_IMPLEMENTED (or WB_INVALID_ARG for empty input) and the log
/// says so plainly — nothing here pretends to succeed.
///
/// The password lives only in this view's @State and in the borrowed C string
/// for the duration of the login call. It is never written to disk, never
/// logged, and the field is cleared as soon as login is tapped.
struct ContentView: View {
    @StateObject private var log = LogStore()
    @State private var appleID = ""
    @State private var password = ""
    @State private var watchUDID = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                inputFields
                actionButtons
                Text("密码仅在本机内存中使用，绝不落盘、绝不进日志。当前为脚手架：核心未实现，按钮只会返回 not-implemented。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                logView
            }
            .padding()
            .navigationTitle("WatchBridgeIOS")
        }
    }

    private var inputFields: some View {
        VStack(spacing: 8) {
            TextField("Apple ID", text: $appleID)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
            SecureField("密码（仅本机使用）", text: $password)
                .textContentType(.password)
                .textFieldStyle(.roundedBorder)
            TextField("手表 UDID", text: $watchUDID)
                .font(.system(.body, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button("登录") { loginTapped() }
                Button("注册手表") { registerWatchTapped() }
            }
            HStack(spacing: 8) {
                Button("签名") { signTapped() }
                Button("装宿主") { installHostTapped() }
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(busy)
    }

    private var logView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("日志").font(.headline)
                Spacer()
                Button("清空") { log.clear() }
                    .font(.footnote)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(log.lines.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(8)
                }
                .background(Color.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .onChange(of: log.lines.count) { _, newCount in
                    // Use the closure parameter only; do not read the
                    // main-actor-isolated log from inside this closure.
                    if newCount > 0 {
                        withAnimation {
                            proxy.scrollTo(newCount - 1, anchor: .bottom)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Button actions (all run on the main actor; FFI hops off it)

    @MainActor
    private func loginTapped() {
        let id = appleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = password
        password = "" // clear the field immediately; `secret` dies with the call
        log.append("登录：apple_id=\(id.isEmpty ? "(空)" : id)，密码不记录")
        run("登录") { WBCore.login(appleID: id, password: secret) }
    }

    @MainActor
    private func registerWatchTapped() {
        let udid = watchUDID.trimmingCharacters(in: .whitespacesAndNewlines)
        log.append("注册手表：udid=\(udid.isEmpty ? "(空)" : udid)")
        run("注册手表") { WBCore.registerWatch(watchUDID: udid) }
    }

    @MainActor
    private func signTapped() {
        // Scaffold has no IPA picker yet; pass an empty path so the core
        // reports WB_INVALID_ARG instead of faking a signing run.
        log.append("签名：脚手架尚无 IPA 选择，传空路径（预期 invalid-arg）")
        run("签名") { WBCore.sign(ipaPath: "") }
    }

    @MainActor
    private func installHostTapped() {
        log.append("装宿主：脚手架尚无 IPA 选择，传空路径（预期 invalid-arg）")
        run("装宿主") { WBCore.installHost(ipaPath: "") }
    }

    /// Run one FFI call off the main actor and log the outcome back on it.
    /// `work` must be @Sendable; it captures only value types (String).
    @MainActor
    private func run(_ label: String, _ work: @escaping @Sendable () -> WBResult) {
        busy = true
        log.append("▶ \(label) 开始")
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { work() }.value
            let detail = result.message.isEmpty ? "" : " — \(result.message)"
            log.append("■ \(label) 结束：code=\(result.code)（\(WBCore.statusName(result.code))）\(detail)")
            busy = false
        }
    }
}
