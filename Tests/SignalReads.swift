import AppKit
@main struct TestSignalReads {
  static func main() throws {
    let expected = ["25001.12300": Signal(w:3840,h:2160,hz:120),
                    "12434.53268": Signal(w:3840,h:2160,hz:60)]
    for i in 1...200 {
      let sample = try Screens.signals()
      precondition(sample == expected, "unexpected output at sample \(i)")
      if i % 10 == 0 { RunLoop.current.run(until: Date().addingTimeInterval(0.02)) }
    }
    print("Read-only IOKit checks passed for both outputs, 200 samples")
  }
}
