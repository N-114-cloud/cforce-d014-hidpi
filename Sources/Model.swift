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
