#!/usr/bin/env python3
"""Patch expo-modules-jsi for Xcode 26.2+ (expo/expo#52754).

The iOS Simulator build of ExpoModulesJSI fails with
  JavaScriptObject.swift:946:36: error: sending 'slot' risks causing data races
because the isolated closure captures a task-isolated pointer. The fix (proposed in the
issue and used by other projects through patch-package) passes the buffer address as a
UInt and rebuilds the pointer inside the isolated closure. Behaviour is unchanged: the
closure still runs synchronously on the same thread.

Run from the app folder (where node_modules lives). Safe to run twice.
"""
import sys
from pathlib import Path

REL = "node_modules/expo-modules-jsi/apple/Sources/ExpoModulesJSI/Runtime/Values/JavaScriptObject.swift"

OLD_DECL = """    // The isolated closure below runs synchronously on this thread.
    nonisolated(unsafe) let slot = buffer.baseAddress!
"""
NEW_DECL = """    // The isolated closure below runs synchronously on this thread.
    // Local patch for expo/expo#52754: hand the address to the isolated closure as a plain
    // integer, so it does not capture a task-isolated pointer (Xcode 26.2+ rejects that).
    let slot = buffer.baseAddress!
    let slotAddress = UInt(bitPattern: slot)
"""

OLD_USE = """      try JavaScriptActor.assumeIsolated {
        try encode(JavaScriptValue.Slot(slot), runtime)
      }
"""
NEW_USE = """      try JavaScriptActor.assumeIsolated {
        let isolatedSlot = UnsafeMutablePointer<facebook.jsi.Value>(bitPattern: slotAddress)!
        try encode(JavaScriptValue.Slot(isolatedSlot), runtime)
      }
"""


def main() -> int:
    path = Path(REL)
    if not path.is_file():
        print(f"note: {REL} not found, nothing to patch")
        return 0
    text = path.read_text(encoding="utf-8")
    if "slotAddress" in text:
        print("expo-modules-jsi already patched")
        return 0
    if OLD_DECL not in text or OLD_USE not in text:
        print("warning: expo-modules-jsi source does not match the known shape; left unchanged", file=sys.stderr)
        return 0
    path.write_text(text.replace(OLD_DECL, NEW_DECL).replace(OLD_USE, NEW_USE), encoding="utf-8")
    print("patched expo-modules-jsi JavaScriptObject.swift for Xcode 26.2+ (expo/expo#52754)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
