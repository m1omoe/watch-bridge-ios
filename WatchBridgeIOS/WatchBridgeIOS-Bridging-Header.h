/*
 * WatchBridgeIOS-Bridging-Header.h
 *
 * Exposes the wbcore C ABI to Swift. wbcore.h itself lives in
 * rust/wbcore/include/ (single source of truth, shared with the Rust crate);
 * the target's HEADER_SEARCH_PATHS points there, so this import resolves
 * without copying the header into the app folder.
 */

#import "wbcore.h"
