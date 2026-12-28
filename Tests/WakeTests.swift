import CoreGraphics
import Foundation

@main struct WakeTests {
  static func main() {
    var n = 0
    func test(_ v: Bool, _ name: String) { precondition(v, name); n += 1 }
    let detached = WakeLayout(sameDevices: true, originalModes: true, unmirrored: true,
                              panel: CGRect(x: 2560, y: 0, width: 900, height: 1440),
                              source: CGRect(x: -810, y: 0, width: 810, height: 1440))
    func failures(_ gate: inout WakeGate, _ l: WakeLayout?, _ start: Double) -> WakeAction {
      test(gate.step(at: start, valid: false, layout: l) == .wait, "early 1")
      test(gate.step(at: start + 2, valid: false, layout: l) == .wait, "early 2")
      var action = gate.step(at: start + 4, valid: false, layout: l)
      for delay in [6.0, 8.0, 10.0] where action == .wait {
        action = gate.step(at: start + delay, valid: false, layout: l)
      }
      return action
    }
    var gate = WakeGate()
    test(failures(&gate, detached, 0) == .stop, "no wake, user action")
    gate = WakeGate()
    gate.wake(at: 0)
    test(failures(&gate, detached, 157) == .repair, "15:01:21 wake, 15:04:02 exit")
    test(failures(&gate, detached, 164) == .stop, "no loop")
    gate.wake(at: 170)
    test(failures(&gate, detached, 172) == .stop, "duplicate notification throttle")
    gate.wake(at: 580)
    test(failures(&gate, detached, 590) == .repair, "new wake")
    gate = WakeGate()
    gate.wake(at: 1)
    test(failures(&gate, detached, 302) == .stop, "expired")
    for i in 0...7 {
      var copy = detached
      switch i {
      case 0: copy.sameDevices = false
      case 1: copy.originalModes = false
      case 2: copy.unmirrored = false
      case 3: copy.panel.origin.x += 1
      case 4: copy.panel.size.width = 1080
      case 5: copy.source.origin.x = 0
      case 6: copy.source.origin.y = 42
      default: copy.source.size.height = 1600
      }
      gate = WakeGate()
      gate.wake(at: 0)
      test(failures(&gate, copy, 20) == .stop, "reject changed layout \(i)")
    }
    gate = WakeGate()
    gate.wake(at: 0)
    test(failures(&gate, nil, 10) == .stop, "signal failure alone")
    gate = WakeGate()
    gate.sleep()
    test(gate.step(at: 1400, valid: false, layout: detached) == .wait, "wake detected by poll")
    test(gate.step(at: 1402, valid: true, layout: nil) == .wait, "transient restored")
    test(failures(&gate, detached, 1404) == .repair, "confirmed stable fallback")
    gate = WakeGate()
    gate.wake(at: 0)
    for t in stride(from: 2, through: 34, by: 2) {
      test(gate.step(at: Double(t), valid: true, layout: nil) == .wait, "healthy after wake")
    }
    test(failures(&gate, detached, 36) == .stop, "manual unmirror after settled wake")
    print("Wake policy: \(n) passed")
  }
}
