import Combine
import Foundation

/// In-memory log shown on screen. Log visibility is a hard requirement of
/// this experiment app: every FFI call and its result must be readable on
/// the device, since there is no Mac console to fall back to.
///
/// @MainActor: mutated from view actions and read by SwiftUI, so all access
/// is main-actor isolated (Swift 6 concurrency).
@MainActor
final class LogStore: ObservableObject {
    @Published private(set) var lines: [String] = []

    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    init() {
        // Seed startup lines here (main-actor isolated init) instead of
        // ContentView.onAppear, so the first log lines never depend on
        // view-lifecycle closure isolation.
        append("WatchBridgeIOS 脚手架启动")
        append("核心版本：\(WBCore.version())")
        append("路线 A：登录 → 注册手表 UDID → 主/表分别签名 → 装 iPhone 宿主 → Watch App 推表")
    }

    func append(_ message: String) {
        let stamp = timeFormatter.string(from: Date())
        lines.append("[\(stamp)] \(message)")
    }

    func clear() {
        lines.removeAll()
    }
}
