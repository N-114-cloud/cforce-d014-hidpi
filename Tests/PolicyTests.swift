import Foundation

@main struct Test {
  static func main() throws {
    var count = 0
    let b = try JSONDecoder().decode(
      Snapshot.self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/baseline.json")))
    func test(_ expected: Bool = false, _ mutate: (inout Snapshot) -> Void) {
      var x = b
      mutate(&x)
      precondition(x.approvedBase == expected, "test \(count+1) failed")
      count += 1
    }
    test(true) { _ in }
    test(true) {
      $0.primary.id = 20
      $0.secondary.id = 32
      $0.secondary.mode.id = 150
    }
    test { $0.primary.main = false }
    test { $0.primary.v = 123 }
    test { $0.primary.p = 120 }
    test { $0.primary.mirrored = true }
    test { $0.primary.mode.hz = 60 }
    test { $0.primary.mode.pw = 2560 }
    test { $0.primary.fixed = false }
    test { $0.primary.signal.hz = 60 }
    test { $0.secondary.main = true }
    test { $0.secondary.mirrored = true }
    test { $0.secondary.v = 123 }
    test { $0.secondary.p = 100 }
    test { $0.secondary.mode.hz = 50 }
    test { $0.secondary.fixed = false }
    test { $0.secondary.angle = 90 }
    test { $0.secondary.angle = 0 }
    test { $0.secondary.x = 0 }
    test { $0.secondary.y = 40 }
    test { $0.secondary.signal.w = 1920 }
    test { $0.secondary.id = $0.primary.id }
    test { $0.secondary.mode.ph = 2880 }
    test { $0.secondary.mode.w = 810 }
    let m = Mode(id: 5, w: 810, h: 1440, pw: 1620, ph: 2880, hz: 60, usable: true)
    precondition(dimensions(m))
    count += 1
    var x = m
    x.pw = 810
    precondition(!dimensions(x))
    count += 1
    x = m
    x.h = 1504
    precondition(!dimensions(x))
    count += 1
    precondition(!dimensions(nil))
    count += 1
    print("Pass: \(count) checks")
  }
}
