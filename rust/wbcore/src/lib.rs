//! wbcore — WatchBridge route-A on-device core.
//!
//! SCAFFOLD ONLY. This crate currently exports the C ABI declared in
//! `include/wbcore.h` and nothing else: every operation validates its
//! arguments and then returns `WB_NOT_IMPLEMENTED` with an explicit message.
//! It must never pretend to succeed.
//!
//! TODO(core): wire up the vendored isideload crate. Source of truth for the
//! vendored copy (read-only reference, do NOT vendor into this repo yet):
//!   ~/workspace/watchbridge-eval/repo/vendor/isideload
//! Planned integration points, one per exported function:
//!   - `wb_login`          -> isideload/src/auth/ (apple_account.rs,
//!                            grandslam.rs; anisette via remote_v3 provider)
//!   - `wb_register_watch` -> isideload/src/sideload/sideloader.rs
//!                            `ensure_device_registered(.., DeveloperDeviceType::Watchos)`
//!   - `wb_sign`           -> sideloader.rs `sign_app` (host + Watch/*.app
//!                            separate profiles) + sideload/sign.rs
//!                            (apple-codesign, explicit nested Watch/*.app signing)
//!   - `wb_install_host`   -> sideload/install.rs (AFC + installation_proxy),
//!                            with the transport swapped from usbmuxd to a
//!                            loopback provider (SideStore/SideInstaller style)
//! Route A deliberately does NOT port companion-proxy direct watch install
//! (sideload/watch_install.rs); the system Watch app pushes the companion.
//! See ~/workspace/watchbridge-eval/REPORT.md for the full assessment.
//!
//! FFI convention (mirrors wbcore.h): return an i32 status code; on failure
//! write a NUL-terminated UTF-8 message into the caller's err_buf. Inputs are
//! borrowed C strings valid only during the call; no ownership crosses the
//! boundary, so there is no free function to get wrong.

use std::ffi::CStr;
use std::os::raw::{c_char, c_int};
use std::ptr;

/// Success.
pub const WB_OK: c_int = 0;
/// Scaffold stub: core logic not wired up yet.
pub const WB_NOT_IMPLEMENTED: c_int = 1;
/// Null or empty required argument.
pub const WB_INVALID_ARG: c_int = 2;
/// Login paused waiting for a two-factor code (wb_submit_2fa resumes it).
pub const WB_NEEDS_2FA: c_int = 3;

static VERSION: &[u8] = b"wbcore 0.1.0 (scaffold, core not implemented)\0";

/// Static version string. Never null; caller must not free it.
#[no_mangle]
pub extern "C" fn wb_version() -> *const c_char {
    VERSION.as_ptr() as *const c_char
}

/// Write `msg` into `err_buf` as a NUL-terminated string, truncating to fit.
/// No-op when the buffer is null or zero-length.
fn write_err(err_buf: *mut c_char, err_buf_len: usize, msg: &str) {
    if err_buf.is_null() || err_buf_len == 0 {
        return;
    }
    let bytes = msg.as_bytes();
    // Reserve one byte for the NUL terminator.
    let n = bytes.len().min(err_buf_len - 1);
    // SAFETY: caller guarantees err_buf points to err_buf_len writable bytes
    // (see wbcore.h); n < err_buf_len, and we write the terminator at n.
    unsafe {
        ptr::copy_nonoverlapping(bytes.as_ptr(), err_buf as *mut u8, n);
        *err_buf.add(n) = 0;
    }
}

/// Read a required C string argument. Returns Err(status) after filling
/// err_buf when the pointer is null, not valid UTF-8, or empty.
fn require_str<'a>(
    arg: *const c_char,
    name: &str,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> Result<&'a str, c_int> {
    if arg.is_null() {
        write_err(err_buf, err_buf_len, &format!("{name} is null"));
        return Err(WB_INVALID_ARG);
    }
    // SAFETY: caller guarantees arg is a NUL-terminated C string valid for
    // the duration of the call (see wbcore.h).
    let s = match unsafe { CStr::from_ptr(arg) }.to_str() {
        Ok(s) => s,
        Err(_) => {
            write_err(err_buf, err_buf_len, &format!("{name} is not valid UTF-8"));
            return Err(WB_INVALID_ARG);
        }
    };
    if s.is_empty() {
        write_err(err_buf, err_buf_len, &format!("{name} is empty"));
        return Err(WB_INVALID_ARG);
    }
    Ok(s)
}

/// Shared stub body: arguments already validated, core not implemented yet.
fn not_implemented(what: &str, err_buf: *mut c_char, err_buf_len: usize) -> c_int {
    write_err(
        err_buf,
        err_buf_len,
        &format!("not implemented: {what} (scaffold stub, vendored isideload not wired up yet)"),
    );
    WB_NOT_IMPLEMENTED
}

/// Log in to Apple developer services.
///
/// TODO(core): isideload auth (apple_account.rs / grandslam.rs) + remote_v3
/// anisette. The password is borrowed for this call only and must never be
/// persisted in plaintext; session tokens, if stored at all, go to Keychain
/// via the Swift side, not to disk from here.
#[no_mangle]
pub extern "C" fn wb_login(
    apple_id: *const c_char,
    password: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(code) = require_str(apple_id, "apple_id", err_buf, err_buf_len) {
        return code;
    }
    if let Err(code) = require_str(password, "password", err_buf, err_buf_len) {
        return code;
    }
    not_implemented("wb_login", err_buf, err_buf_len)
}

/// Register the paired Apple Watch UDID in the developer team.
///
/// TODO(core): sideloader.rs `ensure_device_registered` with
/// `DeveloperDeviceType::Watchos`. Needs the session from `wb_login`, so the
/// real implementation must keep session state inside this crate (or return
/// an opaque handle) — decide when wiring up; the scaffold keeps no state.
#[no_mangle]
pub extern "C" fn wb_register_watch(
    watch_udid: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(code) = require_str(watch_udid, "watch_udid", err_buf, err_buf_len) {
        return code;
    }
    not_implemented("wb_register_watch", err_buf, err_buf_len)
}

/// Re-sign the companion IPA at `ipa_path` (host + Watch/*.app separately).
///
/// TODO(core): sideloader.rs `sign_app` — register host/watch App IDs,
/// request the watchOS provisioning profile containing the watch UDID, then
/// sign.rs (apple-codesign) signing Watch/*.app first, host second.
#[no_mangle]
pub extern "C" fn wb_sign(
    ipa_path: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(code) = require_str(ipa_path, "ipa_path", err_buf, err_buf_len) {
        return code;
    }
    not_implemented("wb_sign", err_buf, err_buf_len)
}

/// Install the signed host app onto this iPhone via loopback lockdown.
///
/// TODO(core): install.rs AFC upload + installation_proxy, transport swapped
/// to a loopback provider (WireGuard loopback / RPPairing, SideInstaller
/// style). Route A stops here: the system Watch app pushes the companion.
#[no_mangle]
pub extern "C" fn wb_install_host(
    ipa_path: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(code) = require_str(ipa_path, "ipa_path", err_buf, err_buf_len) {
        return code;
    }
    not_implemented("wb_install_host", err_buf, err_buf_len)
}

/// Submit a two-factor code after `wb_login` returned `WB_NEEDS_2FA`.
///
/// TODO(core): resume the paused isideload auth flow with this code. The
/// login state machine must live in crate-global state between the two
/// calls (single user, single session — a Mutex<Option<..>> is enough).
#[no_mangle]
pub extern "C" fn wb_submit_2fa(
    code: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(status) = require_str(code, "code", err_buf, err_buf_len) {
        return status;
    }
    not_implemented("wb_submit_2fa", err_buf, err_buf_len)
}

/// Point the core at a pairing file for the loopback install channel.
///
/// TODO(core): parse lockdown/RPPairing plist, keep host_id/system_buid and
/// certificates for the loopback provider used by `wb_install_host`.
/// iOS 27 can self-pair on-device (SideInstaller precedent); older setups
/// import a computer-made file once.
#[no_mangle]
pub extern "C" fn wb_set_pairing_file(
    path: *const c_char,
    err_buf: *mut c_char,
    err_buf_len: usize,
) -> c_int {
    if let Err(status) = require_str(path, "path", err_buf, err_buf_len) {
        return status;
    }
    not_implemented("wb_set_pairing_file", err_buf, err_buf_len)
}
