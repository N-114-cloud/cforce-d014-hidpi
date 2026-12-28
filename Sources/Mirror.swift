import AppKit
import Darwin

typealias ID = CGDirectDisplayID
func logLine(_ s: String) {
  print(s)
  fflush(stdout)
}
func ensure(_ ok: Bool, _ why: String) throws { if !ok { throw Problem(why) } }
func tick(_ d: Double) { RunLoop.current.run(until: Date().addingTimeInterval(d)) }
func now() -> Double { ProcessInfo.processInfo.systemUptime }
func current(_ id: ID) -> Mode? { CGDisplayCopyDisplayMode(id).map(describe) }
func online() -> [ID] {
  var n: UInt32 = 0
  var a = [ID](repeating: 0, count: 10)
  guard CGGetOnlineDisplayList(UInt32(a.count), &a, &n) == .success else { return [] }
  return Array(a.prefix(Int(n)))
}
func desc(_ d: ID) -> String {
  let m = current(d)
  return
    "id=\(d) \(CGDisplayVendorNumber(d)).\(CGDisplayModelNumber(d)) mode=\(m?.id ?? -1) \(m?.w ?? 0)x\(m?.h ?? 0) @\(m?.hz ?? 0) pixels \(m?.pw ?? 0)x\(m?.ph ?? 0) rot=\(CGDisplayRotation(d)) frame=\(CGDisplayBounds(d)) mirror=\(CGDisplayIsInMirrorSet(d)) source=\(CGDisplayMirrorsDisplay(d)) leader=\(CGDisplayPrimaryDisplay(d)) awake=\(CGDisplayIsAsleep(d)==0) active=\(CGDisplayIsActive(d))"
}
func dumpState() {
  logLine(online().map(desc).joined(separator: "\n"))
  for s in NSScreen.screens {
    logLine(
      "screen \(s.localizedName) \(s.frame) scale=\(s.backingScaleFactor) refresh=\(s.minimumRefreshInterval)...\(s.maximumRefreshInterval)"
    )
  }
  logLine("wire \(String(describing:try? Screens.signals()))")
}
func isPrimaryOK(_ b: Snapshot) -> Bool {
  let p = b.primary
  let d = p.id
  return CGMainDisplayID() == d && CGDisplayIsActive(d) != 0 && CGDisplayIsAsleep(d) == 0
    && CGDisplayVendorNumber(d) == p.v && CGDisplayModelNumber(d) == p.p
    && CGDisplayRotation(d) == 0 && CGDisplayIsInMirrorSet(d) == 0 && current(d) == p.mode
    && CGDisplayBounds(d) == CGRect(x: 0, y: 0, width: 2560, height: 1440)
}
func isPhysical(_ b: Snapshot) -> Bool {
  let p = b.secondary
  let d = p.id
  return d != CGMainDisplayID() && CGDisplayIsOnline(d) != 0 && CGDisplayIsAsleep(d) == 0
    && CGDisplayVendorNumber(d) == p.v && CGDisplayModelNumber(d) == p.p
    && CGDisplayRotation(d) == 270
}
func sourceOK(_ m: Mode?) -> Bool {
  guard let a = m else { return false }
  return a.w == 810 && a.h == 1440 && a.pw == 1620 && a.ph == 2880 && abs(a.hz - 60) < 0.05
    && a.usable
}
func at60(_ m: Mode?) -> Bool {
  guard let m else { return false }
  return abs(m.hz - 60) < 0.05
}
func tempConfig(submit: Bool, _ block: (CGDisplayConfigRef) throws -> Void) throws {
  var c: CGDisplayConfigRef?
  guard CGBeginDisplayConfiguration(&c) == .success, let c else { throw Problem("无法开启临时配置") }
  do { try block(c) } catch {
    CGCancelDisplayConfiguration(c)
    throw error
  }
  let result =
    submit ? CGCompleteDisplayConfiguration(c, .forAppOnly) : CGCancelDisplayConfiguration(c)
  try ensure(result == .success, "临时配置失败 \(result.rawValue)")
}
func set(_ result: CGError, _ msg: String) throws {
  try ensure(result == .success, "\(msg) \(result.rawValue)")
}
func wires(_ b: Snapshot) throws -> Bool {
  let io = try Screens.signals()
  guard let f = io["12434.53268"] else { return false }
  return io["25001.12300"] == b.primary.signal && f.w == 3840 && f.h == 2160
    && abs(f.hz - 60) < 0.05
}
func geometry(_ b: Snapshot, _ v: ID) -> Bool {
  let q = b.secondary.id
  return isPrimaryOK(b) && isPhysical(b) && Set(online()) == Set([b.primary.id, q, v])
    && CGDisplayIsInMirrorSet(q) != 0 && CGDisplayIsInMirrorSet(v) != 0
    && (CGDisplayMirrorsDisplay(q) == v || CGDisplayPrimaryDisplay(q) == v)
    && CGDisplayIsActive(v) != 0 && CGDisplayRotation(v) == 0 && sourceOK(current(v))
    && CGDisplayBounds(v) == CGRect(x: 2560, y: 0, width: 810, height: 1440) && at60(current(q))
    && dimensions(current(q)) && CGDisplayBounds(q) == CGDisplayBounds(v)
}
func edge(_ b: Snapshot, _ v: ID) throws {
  var failures = 0
  for i in 0..<1440 {
    for x in [2559.5, 2560.5] {
      var n: UInt32 = 0
      var ids = [ID](repeating: 0, count: 4)
      let r = CGGetDisplaysWithPoint(CGPoint(x: x, y: Double(i) + 0.5), 4, &ids, &n)
      let which = Set(ids.prefix(Int(n)))
      if r != .success
        || (x < 2560
          ? which != Set([b.primary.id]) : (!which.contains(v) || which.contains(b.primary.id)))
      {
        failures += 1
      }
    }
  }
  logLine("EDGE 2880 tested, \(failures) failures")
  try ensure(failures == 0, "两屏未对齐")
}
func show(_ b: Snapshot, _ v: ID) throws {
  let q = b.secondary.id
  try ensure(v != 0 && v != q && v != b.primary.id && CGDisplayIsMain(v) == 0, "临时屏身份错误")
  let waitUntil = now() + 4
  repeat { tick(0.15) } while now() < waitUntil && (!online().contains(v) || !sourceOK(current(v)))
  try ensure(
    isPrimaryOK(b) && isPhysical(b) && CGDisplayIsInMirrorSet(q) == 0
      && Set(online()) == Set([v, q, b.primary.id]), "临时屏连接后布局异常")

  try ensure(
    sourceOK(current(v)) && CGDisplayIsInMirrorSet(v) == 0 && current(q) == b.secondary.mode
      && CGDisplayBounds(q) == CGRect(x: 2560, y: 0, width: 900, height: 1440), "虚拟显示器模式不匹配")
  for apply in [false, true] {
    try ensure(
      isPrimaryOK(b) && isPhysical(b) && CGDisplayIsMain(v) == 0 && CGDisplayIsOnline(v) != 0,
      "配置提交前屏幕改变")
    try tempConfig(submit: apply) { c in
      try set(CGConfigureDisplayMirrorOfDisplay(c, q, v), "副屏镜像")
    }
  }
  let syncEnd = now() + 3
  repeat { tick(0.08) } while now() < syncEnd && CGDisplayMirrorsDisplay(q) != v
  if isPrimaryOK(b) && isPhysical(b) && CGDisplayIsInMirrorSet(q) != 0
    && (CGDisplayMirrorsDisplay(q) == v || CGDisplayPrimaryDisplay(q) == v)
    && CGDisplayBounds(v).origin != CGPoint(x: 2560, y: 0)
  {
    try tempConfig(submit: true) { c in try set(CGConfigureDisplayOrigin(c, v, 2560, 0), "副屏位置") }
  }
  let limit = now() + 4.0
  var valid = false
  repeat {
    tick(0.2)
    try ensure(isPrimaryOK(b), "主屏发生变化")
    if geometry(b, v) && ((try? wires(b)) == true) {
      valid = true
      break
    }
  } while now() < limit
  try ensure(valid, "实际尺寸、旋转、镜像或信号不符合要求")
  try edge(b, v)
  logLine("已启用 CFORCE 810×1440 HiDPI @ 60 Hz，主屏保持 2560×1440 HiDPI @ 120 Hz")
}

func wakeLayout(_ b: Snapshot, _ v: ID) -> WakeLayout {
  let q = b.secondary.id
  let matched = Set(online()) == Set([b.primary.id, q, v])
    && isPrimaryOK(b) && isPhysical(b) && CGDisplayIsActive(q) != 0
    && CGDisplayVendorNumber(v) == 0x5a53 && CGDisplayModelNumber(v) == 0x0810
    && CGDisplayIsActive(v) != 0 && CGDisplayIsMain(v) == 0 && CGDisplayRotation(v) == 0
  return WakeLayout(
    sameDevices: matched, originalModes: current(q) == b.secondary.mode && sourceOK(current(v)),
    unmirrored: CGDisplayIsInMirrorSet(q) == 0 && CGDisplayIsInMirrorSet(v) == 0,
    panel: CGDisplayBounds(q), source: CGDisplayBounds(v))
}
