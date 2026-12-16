/*
 * wbcore.h — C ABI of the WatchBridge route-A on-device core (Rust staticlib).
 *
 * Single source of truth for the FFI surface. The Swift side imports this
 * header through WatchBridgeIOS-Bridging-Header.h (HEADER_SEARCH_PATHS points
 * at rust/wbcore/include); the Rust side exports exactly these symbols from
 * rust/wbcore/src/lib.rs. Keep all three in sync.
 *
 * Convention: every fallible call returns an int32 status code and, on
 * failure, writes a NUL-terminated UTF-8 explanation into the caller-provided
 * err_buf (truncated to err_buf_len, always NUL-terminated when
 * err_buf_len > 0). No ownership crosses the boundary: inputs are borrowed
 * C strings valid only for the duration of the call, outputs live in caller
 * memory. wb_version returns a pointer to static storage; do not free it.
 *
 * Status codes:
 *   WB_OK              (0)  success
 *   WB_NOT_IMPLEMENTED (1)  scaffold stub — core logic not wired up yet
 *   WB_INVALID_ARG     (2)  null/empty required argument
 *   WB_NEEDS_2FA       (3)  login paused: call wb_submit_2fa with the code
 */

#ifndef WBCORE_H
#define WBCORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define WB_OK 0
#define WB_NOT_IMPLEMENTED 1
#define WB_INVALID_ARG 2
#define WB_NEEDS_2FA 3

/* Static version string, e.g. "wbcore 0.1.0 (scaffold)". Never NULL. */
const char *wb_version(void);

/*
 * Log in to the Apple developer services with an Apple ID.
 * The password is borrowed for this call only; the core must not persist it
 * in plaintext (Keychain-only if ever stored, and only with user consent).
 */
int32_t wb_login(const char *apple_id, const char *password,
                 char *err_buf, size_t err_buf_len);

/*
 * Submit a two-factor code after wb_login returned WB_NEEDS_2FA.
 * Resumes the paused login; returns WB_OK when the session is established.
 */
int32_t wb_submit_2fa(const char *code, char *err_buf, size_t err_buf_len);

/*
 * Point the core at a pairing file (lockdown or RPPairing plist) used by
 * wb_install_host to reach this iPhone's lockdownd over the loopback VPN.
 * On iOS 27 the file can be produced on-device (self-pairing); otherwise it
 * is imported once from a computer-made file. Path is borrowed; the core
 * copies what it needs.
 */
int32_t wb_set_pairing_file(const char *path, char *err_buf, size_t err_buf_len);

/* Register the paired Apple Watch UDID in the developer team. */
int32_t wb_register_watch(const char *watch_udid,
                          char *err_buf, size_t err_buf_len);

/*
 * Re-sign the companion IPA at ipa_path: host app and Watch/*.app each get
 * their own provisioning profile (watch profile must contain the watch UDID).
 */
int32_t wb_sign(const char *ipa_path, char *err_buf, size_t err_buf_len);

/*
 * Install the signed host app onto this iPhone via the loopback lockdown
 * channel. The watch app itself is then pushed by the system Watch app
 * (route A); this function does not talk to the watch.
 */
int32_t wb_install_host(const char *ipa_path, char *err_buf, size_t err_buf_len);

#ifdef __cplusplus
}
#endif

#endif /* WBCORE_H */
