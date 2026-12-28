import AppKit
import CryptoKit
import IOKit

struct Problem: LocalizedError {
  let message: String
  init(_ text: String) { message = text }
  var errorDescription: String? { message }
}
func describe(_ m: CGDisplayMode) -> Mode {
  Mode(
    id: m.ioDisplayModeID, w: m.width, h: m.height, pw: m.pixelWidth, ph: m.pixelHeight,
    hz: m.refreshRate, usable: m.isUsableForDesktopGUI())
}
enum Screens {
  typealias Record = [String: Any]
  static func signals() throws -> [String: Signal] {
    try autoreleasepool { try readOutputModes() }
  }
  // Avoid asking a subprocess to serialize all framebuffer properties.
  private static func readOutputModes() throws -> [String: Signal] {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOMobileFramebufferShim"),
      &iterator) == KERN_SUCCESS else { throw Problem("无法枚举输出设备。") }
    defer { IOObjectRelease(iterator) }
    var result = [String: Signal]()
    while true {
      let entry = IOIteratorNext(iterator)
      guard entry != IO_OBJECT_NULL else { break }
      defer { IOObjectRelease(entry) }
      func value(_ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
      }
      guard let attrs = value("DisplayAttributes") as? Record,
        let product = attrs["ProductAttributes"] as? Record,
        let v = product["LegacyManufacturerID"] as? UInt32, let p = product["ProductID"] as? UInt32,
        let active = value("DPTimingModeId") as? Int, let timings = value("TimingElements") as? [Record],
        let t = timings.first(where: { $0["ID"] as? Int == active }),
        t["IsVirtual"] as? Bool == false, t["IsInterlaced"] as? Bool == false,
        let hor = t["HorizontalAttributes"] as? Record,
        let vert = t["VerticalAttributes"] as? Record,
        let w = hor["Active"] as? Int, let h = vert["Active"] as? Int,
        let raw = vert["SyncRate"] as? Double,
        w > 0, h > 0, raw > 0
      else { continue }
      guard value("DPTimingModeId") as? Int == active else {
        throw Problem("显示器信号正在改变。")
      }
      let key = "\(v).\(p)"
      guard result[key] == nil else { throw Problem("检测到同型号的多个输出，已停止。") }
      result[key] = Signal(w: w, h: h, hz: raw / 65536.0)
    }
    guard IOIteratorIsValid(iterator) != 0 else { throw Problem("显示器连接正在改变。") }
    return result
  }
  static func allModes(_ id: UInt32) throws -> [CGDisplayMode] {
    let opts = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
    guard let list = CGDisplayCopyAllDisplayModes(id, opts) as? [CGDisplayMode], !list.isEmpty
    else {
      throw Problem("无法读取系统可用的显示模式。")
    }
    return list
  }
  static func digest(_ list: [CGDisplayMode]) -> String {
    let rows = list.map { m in
      "\(m.ioDisplayModeID) \(m.width) \(m.height) \(m.pixelWidth) \(m.pixelHeight) \(m.refreshRate) \(m.ioFlags) \(m.isUsableForDesktopGUI())"
    }.sorted().joined(separator: "\n")
    let version = ProcessInfo.processInfo.operatingSystemVersionString
    return SHA256.hash(data: Data((version + "\n" + rows).utf8)).map { String(format: "%02x", $0) }
      .joined()
  }
  static func capture() throws -> Snapshot {
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &count) == .success, count == 2,
      NSScreen.screens.count == 2
    else {
      throw Problem("请接好小米与 CFORCE 两块屏幕，退出镜像后重新检测。")
    }
    let io = try signals()
    var main: Panel?
    var secondary: Panel?
    for s in NSScreen.screens {
      guard let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32,
        CGDisplayIsActive(id) != 0, CGDisplayIsAsleep(id) == 0, CGDisplayIsBuiltin(id) == 0,
        let mode = CGDisplayCopyDisplayMode(id)
      else { throw Problem("请唤醒两块外接屏幕后重新检测。") }
      let v = CGDisplayVendorNumber(id)
      let p = CGDisplayModelNumber(id)
      let frame = CGDisplayBounds(id)
      guard let signal = io["\(v).\(p)"] else { throw Problem("未能确认显示器的实际信号，未切换。") }
      let low = s.minimumRefreshInterval
      let high = s.maximumRefreshInterval
      let fixed =
        low > 0 && high > 0 && abs(1 / low - 1 / high) < 0.1
        && abs(1 / high - mode.refreshRate) < 0.1
      let panel = Panel(
        id: id, v: v, p: p, main: CGDisplayIsMain(id) != 0,
        mirrored: CGDisplayIsInMirrorSet(id) != 0, angle: Int(CGDisplayRotation(id)),
        x: Int(frame.minX), y: Int(frame.minY), mode: describe(mode), signal: signal, fixed: fixed)
      if v == 0x61a9 && p == 0x300c { main = panel }
      if v == 0x3092 && p == 0xd014 { secondary = panel }
    }
    guard let primary = main, let side = secondary else { throw Problem("找不到配对的小米和 CFORCE。") }
    return Snapshot(primary: primary, secondary: side, catalog: digest(try allModes(primary.id)))
  }
}
