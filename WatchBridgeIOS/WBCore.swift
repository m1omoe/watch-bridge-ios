import Foundation

/// Result of one wbcore FFI call. Sendable so it can cross from the detached
/// worker task back to the main actor for logging.
struct WBResult: Sendable {
    let code: Int32
    let message: String

    var isOK: Bool { code == 0 }
}

/// Swift wrapper over the wbcore C ABI (rust/wbcore/include/wbcore.h, pulled
/// in via WatchBridgeIOS-Bridging-Header.h).
///
/// All functions are nonisolated and synchronous: callers run them on a
/// detached task so a future blocking core (network login, signing, install)
/// never freezes the UI. Arguments are borrowed C strings for the call only;
/// in particular the password is never stored by this wrapper.
enum WBCore {
    static func version() -> String {
        // wb_version returns a pointer to static storage; never freed.
        String(cString: wb_version())
    }

    static func statusName(_ code: Int32) -> String {
        switch code {
        case 0: return "WB_OK"
        case 1: return "WB_NOT_IMPLEMENTED"
        case 2: return "WB_INVALID_ARG"
        case 3: return "WB_NEEDS_2FA"
        default: return "WB_UNKNOWN(\(code))"
        }
    }

    static func login(appleID: String, password: String) -> WBResult {
        appleID.withCString { idPtr in
            password.withCString { passwordPtr in
                call { errBuf, errBufLen in
                    wb_login(idPtr, passwordPtr, errBuf, errBufLen)
                }
            }
        }
    }

    static func submit2FA(code: String) -> WBResult {
        code.withCString { codePtr in
            call { errBuf, errBufLen in
                wb_submit_2fa(codePtr, errBuf, errBufLen)
            }
        }
    }

    static func setPairingFile(path: String) -> WBResult {
        path.withCString { pathPtr in
            call { errBuf, errBufLen in
                wb_set_pairing_file(pathPtr, errBuf, errBufLen)
            }
        }
    }

    static func registerWatch(watchUDID: String) -> WBResult {
        watchUDID.withCString { udidPtr in
            call { errBuf, errBufLen in
                wb_register_watch(udidPtr, errBuf, errBufLen)
            }
        }
    }

    static func sign(ipaPath: String) -> WBResult {
        ipaPath.withCString { pathPtr in
            call { errBuf, errBufLen in
                wb_sign(pathPtr, errBuf, errBufLen)
            }
        }
    }

    static func installHost(ipaPath: String) -> WBResult {
        ipaPath.withCString { pathPtr in
            call { errBuf, errBufLen in
                wb_install_host(pathPtr, errBuf, errBufLen)
            }
        }
    }

    /// Shared call shape: allocate the error buffer, invoke, decode.
    private static func call(
        _ body: (UnsafeMutablePointer<CChar>, Int) -> Int32
    ) -> WBResult {
        var errBuffer = [CChar](repeating: 0, count: 512)
        let code = errBuffer.withUnsafeMutableBufferPointer { buffer -> Int32 in
            // baseAddress is non-nil for a non-empty buffer.
            body(buffer.baseAddress!, buffer.count)
        }
        let message = String(cString: errBuffer)
        return WBResult(code: code, message: message)
    }
}
