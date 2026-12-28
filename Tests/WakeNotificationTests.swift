import AppKit

func now() -> Double { ProcessInfo.processInfo.systemUptime }
func logLine(_ s: String) { print(s) }
@main struct NotificationTests {
  static func main() {
    let detached = WakeLayout(sameDevices: true, originalModes: true, unmirrored: true,
       panel: CGRect(x: 2560, y: 0, width: 900, height: 1440),
       source: CGRect(x: -810, y: 0, width: 810, height: 1440))
    for notification in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification,
                         NSWorkspace.didActivateApplicationNotification] {
      let local = NotificationCenter()
      let observer = WakeMonitor(center: local)
      local.post(name: notification, object: nil)
      let start = now() + 157
      let responses = [0.0,2,4,6,8,10].map { offset in
        observer.policy.step(at: start+offset, valid: false, layout: detached)
      }
      if notification == NSWorkspace.didActivateApplicationNotification {
        precondition(!responses.contains(.repair) && responses[2] == .stop)
      } else {
        precondition(responses == [.wait,.wait,.repair,.wait,.wait,.stop])
      }
    }
    print("3 local notification sequences passed")
  }
}
