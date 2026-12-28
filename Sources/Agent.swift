import AppKit
import Darwin

// The process that creates a virtual display may still have the pre-creation mode list.
// A second process owns the app-scoped mirror. Its exit restores the session's desktop.
enum Agent {
  static let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
  static func base() throws -> Snapshot {
    let b = try Screens.capture()
    try ensure(b.approvedBase && isPrimaryOK(b) && isPhysical(b), "当前屏幕配置不同，保持不变")
    return b
  }
  static func snapshot() throws -> Snapshot {
    let b = try base()
    let m = try Screens.allModes(b.secondary.id).filter { describe($0) == b.secondary.mode }
    try ensure(m.count == 1, "无法识别恢复档位")
    try tempConfig(submit: false) { c in
      try set(CGConfigureDisplayWithDisplayMode(c, b.secondary.id, m[0], nil), "核验恢复档位")
      try set(CGConfigureDisplayOrigin(c, b.secondary.id, 2560, 0), "核验恢复位置")
    }
    let other = try base()
    try ensure(b == other, "连接状态正在变化")
    return b
  }
  static func start(_ args: [String], output: Pipe? = nil) throws -> Process {
    let p = Process()
    p.executableURL = executable
    p.arguments = args
    if let output { p.standardOutput = output }
    try p.run()
    return p
  }
  static func probe() throws -> String? {
    let pipe = Pipe()
    let p = try start(["--base"], output: pipe)
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { return nil }
    let b = try JSONDecoder().decode(Snapshot.self, from: data)
    return b.approvedBase ? data.base64EncodedString() : nil
  }
  static func cycle(_ data: String) throws -> Int32 {
    alarm(25)
    let v = startPortrait()
    try ensure(v != 0, "创建 CFORCE 虚拟屏失败")
    defer {
      stopPortrait()
      alarm(0)
    }
    tick(1.15)
    let p = try start(["--mirror", String(v), data, String(getpid())])
    alarm(0)
    while p.isRunning { autoreleasepool { tick(2.5) } }
    tick(0.5)
    return p.terminationStatus
  }
  static func preview() throws {
    let b = try snapshot()
    alarm(85)
    let v = startPortrait()
    try ensure(v != 0, "创建虚拟竖屏失败")
    defer {
      stopPortrait()
      alarm(0)
    }
    tick(1.15)
    let encoded = try JSONEncoder().encode(b).base64EncodedString()
    let child = try start(["--mirror", String(v), encoded, String(getpid()), "limited"])
    while child.isRunning { autoreleasepool { tick(0.25) } }
    tick(0.7)
    try ensure(child.terminationStatus == 0, "预览已提前结束")
  }
  static func serve() throws {
    var attempts = [Double]()
    var initialDeadline = now() + 120
    var missing = false
    while true {
      // Do not repeatedly change modes if the user makes a change or the link is unstable.
      if online().count != 2 {
        missing = true
        tick(4)
        continue
      }
      if missing {
        initialDeadline = now() + 90
        missing = false
      }
      guard let data = try probe() else {
        if now() > initialDeadline {
          logLine("布局不匹配，停止自动调整")
          return
        }
        tick(5)
        continue
      }
      attempts = attempts.filter { now() - $0 < 180 }
      try ensure(attempts.count < 3, "短时间多次断连，停止重试")
      attempts.append(now())
      let result = try cycle(data)
      if result != 42 { return }
      logLine("显示器已断开，等待原设备")
      tick(3)
      initialDeadline = now() + 90
    }
  }
  static func work(_ v: ID, _ bytes: Data, _ parent: pid_t) throws {
    alarm(18)
    let b = try JSONDecoder().decode(Snapshot.self, from: bytes)
    try ensure(
      b.approvedBase && v != 0 && getppid() == parent && CGDisplayVendorNumber(v) == 0x5a53
        && CGDisplayModelNumber(v) == 0x0810, "未确认连接")
    logLine("\(Date()) 连接前匹配已知独立布局=\(wakeLayout(b, v).detached)")
    try show(b, v)
    if CommandLine.arguments.last == "limited" {
      alarm(64)
      let deadline = now() + 60
      while now() < deadline {
        tick(0.5)
        try ensure(geometry(b, v) && (try? wires(b)) == true, "模式变化，自动结束预览")
      }
      return
    }
    alarm(0)
    let monitor = WakeMonitor()
    logLine("\(Date()) CFORCE 1.2 唤醒监测已启动")
    var nextSignal = now() + 10
    while getppid() == parent {
      tick(2)
      let awake = autoreleasepool { () -> Bool in
        let ids = online()
        if !ids.contains(b.primary.id) || !ids.contains(b.secondary.id) {
          exit(42)
        }
        return CGDisplayIsAsleep(b.primary.id) == 0 && CGDisplayIsAsleep(b.secondary.id) == 0
      }
      if !awake {
        monitor.policy.sleep()
        nextSignal = 0
        continue
      }
      let aligned = autoreleasepool { geometry(b, v) }
      var valid = aligned
      if aligned && now() >= nextSignal {
        valid = autoreleasepool { (try? wires(b)) == true }
        if valid { nextSignal = now() + 180 }
      }
      let state = valid ? nil : autoreleasepool { wakeLayout(b, v) }
      switch monitor.policy.step(at: now(), valid: valid, layout: state) {
      case .wait: continue
      case .stop:
        logLine("\(Date()) 停止镜像，几何匹配=\(aligned)，布局=\(String(describing: state))")
        return
      case .repair:
        // Reconfirm the live hardware and the detached pair before reusing the existing source.
        guard getppid() == parent, wakeLayout(b, v).detached else {
          if geometry(b, v) { continue }
          logLine("\(Date()) 副屏状态变化，取消本次恢复")
          return
        }
        logLine("\(Date()) 唤醒后副屏回到 900×1440，虚拟屏在左侧，重新连接一次")
        alarm(18)
        try show(b, v)
        alarm(0)
        nextSignal = now() + 10
        logLine("\(Date()) 已复核唤醒后的副屏与交界线")
      }
    }
  }
}
@main struct Entry {
  static func main() {
    let args = CommandLine.arguments
    do {
      switch args.dropFirst().first {
      case "--base":
        alarm(8)
        let d = try JSONEncoder().encode(Agent.snapshot())
        FileHandle.standardOutput.write(d)
      case "--serve": try Agent.serve()
      case "--preview": try Agent.preview()
      case "--mirror":
        guard args.count == 5 || (args.count == 6 && args[5] == "limited"), let v = ID(args[2]),
          let data = Data(base64Encoded: args[3]),
          let owner = pid_t(args[4])
        else { exit(2) }
        try Agent.work(v, data, owner)
      case "--status": dumpState()
      case "--check":
        _ = try Agent.snapshot()
        logLine("已确认主屏 4K 120 Hz，副屏已恢复 900×1440 60 Hz，旋转 270°。")
      default: exit(2)
      }
    } catch {
      if args.dropFirst().first != "--base" { logLine("停止：\(error.localizedDescription)") }
      exit(1)
    }
  }
}
