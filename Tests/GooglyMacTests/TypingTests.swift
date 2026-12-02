import XCTest
@testable import GooglyMac

/// A repeatable random source, so the pacing tests are deterministic.
private struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class TypingTests: XCTestCase {
    func testShortPhrasesGoAtAWatchablePace() {
        var rng = SplitMix(state: 1)
        let text = "hello from Bluey"
        let delays = TypingPace.delays(for: text, using: &rng)
        XCTAssertEqual(delays.count, text.count)  // one keystroke at a time, never a burst
        let average = Double(delays.reduce(0, +)) / Double(delays.count)
        XCTAssert((90...220).contains(average), "average \(average) ms per letter")
        XCTAssert(delays.allSatisfy { $0 >= 4 })
    }

    func testPunctuationAndSpacesGetLittlePauses() {
        var rng = SplitMix(state: 7)
        let text = String(repeating: "ab, cd. ", count: 8)
        let delays = TypingPace.delays(for: text, using: &rng)
        func mean(_ where: (Character) -> Bool) -> Double {
            let picked = zip(text, delays).filter { `where`($0.0) }.map { Double($0.1) }
            return picked.reduce(0, +) / Double(picked.count)
        }
        let letters = mean { $0.isLetter }
        XCTAssertGreaterThan(mean { $0 == " " }, letters)
        XCTAssertGreaterThan(mean { $0 == "," || $0 == "." }, mean { $0 == " " })
    }

    func testLongTextStillTypesLetterByLetterButFinishesInTime() {
        var rng = SplitMix(state: 3)
        let text = String(repeating: "The quick brown fox jumps over the lazy dog. ", count: 12)  // 540 characters
        let delays = TypingPace.delays(for: text, using: &rng)
        XCTAssertEqual(delays.count, text.count)
        // The phone gives up on a tool after 12 s; typing must leave room for the click and the reply.
        XCTAssertLessThanOrEqual(Double(delays.reduce(0, +)), TypingPace.maxTotal + Double(text.count))
        XCTAssertEqual(TypingPace.delays(for: "", using: &rng), [])
    }

    @MainActor func testInstructionsSendTypeThisHereToThePointer() {
        XCTAssert(RealtimeHost.computerGuide.contains("type_here"))
        XCTAssert(RealtimeHost.computerGuide.contains("click_here"))
        let names = RealtimeHost.tools.compactMap { $0["name"] as? String }
        if Settings.shared.computerControl {
            XCTAssert(names.contains("type_here") && names.contains("click_here"))
        }
    }
}
