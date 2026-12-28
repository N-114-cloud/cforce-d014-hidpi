import CoreGraphics
import Foundation

struct Mode: Equatable, Codable {
  var id: Int32, w: Int, h: Int, pw: Int, ph: Int, hz: Double, usable: Bool
  var targetSize: Bool {
    usable && w == 2560 && h == 1440 && pw == 5120 && ph == 2880 && abs(hz - 120) < 0.1
  }
}
struct Signal: Equatable, Codable {
  var w: Int, h: Int, hz: Double
  var target: Bool { w == 3840 && h == 2160 && abs(hz - 120) < 0.1 }
}
struct Panel: Equatable, Codable {
  var id: UInt32, v: UInt32, p: UInt32, main: Bool, mirrored: Bool, angle: Int, x: Int, y: Int
  var mode: Mode, signal: Signal, fixed: Bool
}
struct Snapshot: Equatable, Codable {
  var primary: Panel, secondary: Panel, catalog: String
  var identitiesOK: Bool {
    primary.v == 0x61a9 && primary.p == 0x300c && secondary.v == 0x3092 && secondary.p == 0xd014
      && primary.main && !secondary.main && primary.id != secondary.id
      && !primary.mirrored && !secondary.mirrored && primary.angle == 0
  }
}

extension Snapshot {
  var approvedBase: Bool {
    let a = primary
    let b = secondary
    return identitiesOK && a.mode.targetSize && a.fixed && a.signal.target && a.x == 0 && a.y == 0
      && b.mode.w == 900 && b.mode.h == 1440 && b.mode.pw == 900 && b.mode.ph == 1440
      && b.mode.usable && abs(b.mode.hz - 60) < 0.05 && b.angle == 270 && b.x == 2560 && b.y == 0
      && b.fixed && b.signal.w == 1440 && b.signal.h == 900 && abs(b.signal.hz - 60) < 0.05
  }
}
func dimensions(_ m: Mode?) -> Bool {
  guard let m else { return false }
  return m.w == 810 && m.h == 1440 && m.pw == 1620 && m.ph == 2880
}

// The only auto-repairable layout is the unmirrored fallback observed after wake.
struct WakeLayout {
  var sameDevices: Bool, originalModes: Bool, unmirrored: Bool
  var panel: CGRect, source: CGRect
  var detached: Bool {
    sameDevices && originalModes && unmirrored
      && panel == CGRect(x: 2560, y: 0, width: 900, height: 1440)
      && source == CGRect(x: -810, y: 0, width: 810, height: 1440)
  }
}
enum WakeAction { case wait, repair, stop }
struct WakeGate {
  private var asleep = false
  private var deadline: Double = -.infinity
  private var lastRepair: Double = -.infinity
  private var healthySince: Double?
  private var misses = 0
  private var detachedSamples = 0

  mutating func sleep() {
    asleep = true
    misses = 0
    detachedSamples = 0
    healthySince = nil
    deadline = -.infinity
  }
  mutating func wake(at time: Double) {
    asleep = false
    deadline = time + 300
    misses = 0
    detachedSamples = 0
    healthySince = nil
  }
  mutating func step(at time: Double, valid: Bool, layout: WakeLayout?) -> WakeAction {
    if asleep { wake(at: time) }
    if valid {
      misses = 0
      detachedSamples = 0
      if let since = healthySince {
        if time - since >= 30 { deadline = -.infinity }
      } else { healthySince = time }
      return .wait
    }
    healthySince = nil
    misses += 1
    detachedSamples = layout?.detached == true ? detachedSamples + 1 : 0
    guard misses >= 3 else { return .wait }
    guard time <= deadline, time - lastRepair >= 180 else { return .stop }
    // Allow a short period for the display link to settle during wake.
    if detachedSamples < 3 { return misses < 6 ? .wait : .stop }
    deadline = -.infinity
    lastRepair = time
    misses = 0
    detachedSamples = 0
    return .repair
  }
}
