import AppKit

// All monitoring and display operations are performed by the mirror child's main run loop.
final class WakeMonitor: NSObject {
  var policy = WakeGate()
  private let center: NotificationCenter
  init(center: NotificationCenter = NSWorkspace.shared.notificationCenter) {
    self.center = center
    super.init()
    for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification] {
      center.addObserver(self, selector: #selector(didWake), name: name, object: nil)
    }
  }
  deinit { center.removeObserver(self) }
  @objc private func didWake(_ notification: Notification) {
    if !Thread.isMainThread {
      DispatchQueue.main.async { [weak self] in self?.recordWake() }
    } else {
      recordWake()
    }
  }
  private func recordWake() {
    policy.wake(at: now())
    logLine("\(Date()) 收到唤醒事件，检查 CFORCE 布局")
  }
}
