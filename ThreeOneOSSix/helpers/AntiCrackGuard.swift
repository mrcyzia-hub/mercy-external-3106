import Foundation
import Darwin
import MachO
import UIKit

@_silgen_name("ptrace")
private func mrcy_ptrace(_ request: Int32, _ pid: pid_t, _ addr: UnsafeMutableRawPointer?, _ data: Int32) -> Int32

/// Anti-crack / anti-tamper guard.
///
/// Protections integrated with the license gate:
///  - refuses debugger attachment for this process (`PT_DENY_ATTACH`)
///  - detects injected hooking frameworks (Substrate / Substitute / Frida /
///    Cycript / SSL kill-switches / Flex loader) loaded into the process
///  - validates the expected bundle identity for the two signed variants
///    (Demon External = com.qingtang.3106, 3105 External = legacy 3105 id)
///  - the license session itself is verified server-side (see LicenseManager)
enum AntiCrackGuard {
    /// Bundle IDs this binary is legitimately packaged with.
    static let expectedBundleIDs: Set<String> = [
        "com.qingtang.3106",
        "com.apple.mobile.MobileHouseArrest"
    ]

    private static let suspiciousImageFragments: [String] = [
        "substrate", "substitute", "frida", "cycript", "sslkillswitch",
        "liberty", "choicy", "tweakinject", "flexloader", "hookkit",
        "ellekit", "dopamine", "fridagadget", "gadget", "flex", "libhooker", "tweakloader"
    ]

    /// Dynamic linker injection / hooking environment variables.
    private static let suspiciousEnvKeys: [String] = [
        "DYLD_INSERT_LIBRARIES", "DYLD_FRAMEWORK_PATH", "DYLD_LIBRARY_PATH",
        "DYLD_FORCE_FLAT_NAMESPACE", "FRIDA_GADGET", "FRIDA_AGENT"
    ]

    static func hasSuspiciousEnvironment() -> Bool {
        let env = ProcessInfo.processInfo.environment
        for key in suspiciousEnvKeys {
            if let value = env[key], !value.isEmpty { return true }
        }
        return env.keys.contains(where: { $0.uppercased().hasPrefix("FRIDA") })
    }

    /// Marks the process as non-debuggable. Safe to call once at launch.
    static func hardenProcess() {
        // PT_DENY_ATTACH = 31 on Darwin.
        _ = mrcy_ptrace(31, 0, nil, 0)
    }

    static func bundleIsValid() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        return expectedBundleIDs.contains(id)
    }

    static func hasInjectedHookLibrary() -> Bool {
        let count = _dyld_image_count()
        guard count > 0 else { return false }
        for index in 0..<count {
            guard let raw = _dyld_get_image_name(index) else { continue }
            let name = String(cString: raw).lowercased()
            if suspiciousImageFragments.contains(where: { name.contains($0) }) {
                return true
            }
        }
        return false
    }

    static func isDebuggerAttached() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard result == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
        #endif
    }

    /// Returns a blocking reason when the running process must not show the
    /// panel (tampered build), otherwise nil.
    static func securityVerdict() -> String? {
        if isDebuggerAttached() {
            return "A debugger was detected. Close debugging tools and relaunch ZYVEX EXTERNAL."
        }
        if hasSuspiciousEnvironment() || hasInjectedHookLibrary() {
            return "A hooking framework was detected in this process."
        }
        if !bundleIsValid() {
            return "This build's identity does not match an official package."
        }
        return nil
    }
}
