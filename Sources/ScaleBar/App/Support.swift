import Cocoa
import os

let log = Logger(subsystem: "local.scalebar", category: "app") // errors only; keys and user activity are never logged

let ourVendor: UInt32 = 0x5342 // "SB": marks our virtual displays

// Survives re-plugs (display IDs can change). TODO: two identical monitors without serial numbers share a key.
func displayKey(_ id: CGDirectDisplayID) -> String {
    "\(CGDisplayVendorNumber(id))-\(CGDisplayModelNumber(id))-\(CGDisplaySerialNumber(id))"
}

// Looks-like size for a stage, rounded to even.
func looks(_ w: Int, _ h: Int, _ s: Double) -> (w: Int, h: Int) {
    (Int((Double(w) / s / 2).rounded()) * 2, Int((Double(h) / s / 2).rounded()) * 2)
}

// Scales are built from whole hundredths so values saved in prefs compare exactly. The quarters (1.25x, 1.75x) are
// always included. allStages is everything any setting can produce.
func scaleSteps(_ step: Int) -> [Double] {
    Array(100...500).filter { (n: Int) in n % step == 0 || n % 25 == 0 }.map { (n: Int) in Double(n) / 100 }
}
let allStages = scaleSteps(5)
// Stages offered for a panel. limit 0 = automatic: the UI never gets smaller than ~60 points per inch (4K 24" tops out
// at 3x, 1440p 32" at 1.5x), with a 1280-point-wide minimum when the physical size is unknown (mm 0 or absurd).
func stages(forWidth w: Int, mm: Double, limit: Double = 0, step: Int = 10) -> [Double] {
    let ppi = mm > 50 ? Double(w) / (mm / 25.4) : 0
    return scaleSteps(step).filter { s in
        s == 1 || (limit > 0 ? s <= limit : ppi > 0 ? ppi / s >= 60 : Double(w) / s >= 1280)
    }
}
func nearest(_ s: Double, in list: [Double]) -> Double? { list.min { abs($0 - s) < abs($1 - s) } }

let scaleLimits: [Double] = [0, 2, 3, 4, 5], stepChoices = [5, 10, 25] // the choices in Settings
var scaleLimit: Double { let v = UserDefaults.standard.double(forKey: "maxScale"); return scaleLimits.contains(v) ? v : 0 }
var scaleStep: Int { let v = UserDefaults.standard.integer(forKey: "scaleStep"); return stepChoices.contains(v) ? v : 10 }
func panelStages(_ id: CGDirectDisplayID, width: Int) -> [Double] {
    stages(forWidth: width, mm: CGDisplayScreenSize(id).width, limit: scaleLimit, step: scaleStep)
}
let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"

// All settings default to on, except update checks.
func pref(_ k: String) -> Bool { UserDefaults.standard.object(forKey: k) as? Bool ?? (k != "autoUpdate") }

// Private APIs are weak-imported (ScaleBar-Bridging-Header.h). Check they exist before use, so a future macOS that drops them
// gets a clear "not supported" instead of a crash.
let virtualSupported = ["CGVirtualDisplay", "CGVirtualDisplayDescriptor", "CGVirtualDisplaySettings", "CGVirtualDisplayMode"]
    .allSatisfy { NSClassFromString($0) != nil }
    && (NSClassFromString("CGVirtualDisplay") as? NSObject.Type)?.instancesRespond(to: NSSelectorFromString("applySettings:")) == true
    && (NSClassFromString("CGVirtualDisplayDescriptor") as? NSObject.Type)?.instancesRespond(to: NSSelectorFromString("setDispatchQueue:")) == true
let ddcSupported: Bool = {
    let names: [String] = ["IOAVServiceCreateWithService", "IOAVServiceReadI2C", "IOAVServiceWriteI2C"]
    return names.allSatisfy { dlsym(UnsafeMutableRawPointer(bitPattern: -2), $0) != nil } // -2 = RTLD_DEFAULT
}()

// Dotted version compare: "1.10" > "1.9", "1.0" == "1.0.0".
func newer(_ a: String, than b: String) -> Bool {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
        if p != q { return p > q }
    }
    return false
}
