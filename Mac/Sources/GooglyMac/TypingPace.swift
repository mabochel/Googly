import Foundation

/// How Bluey types: one character at a time at a natural, slightly uneven pace, with little pauses after spaces
/// and longer ones after punctuation, like a person (or a careful kid) at a keyboard. Short phrases go slowly
/// enough to watch; longer text speeds up but still goes letter by letter. The whole thing always finishes in
/// `maxTotal`, because the phone gives up waiting for a tool after 12 seconds.
enum TypingPace {
    static let maxTotal = 8_500.0  // milliseconds

    /// Milliseconds to wait after each character of `text`.
    static func delays(for text: String, using rng: inout some RandomNumberGenerator) -> [Int] {
        let characters = Array(text)
        guard !characters.isEmpty else { return [] }
        let base: Double = characters.count <= 80 ? 115 : characters.count <= 250 ? 75 : 45
        var raw = characters.map { character -> Double in
            var ms = base * .random(in: 0.65...1.35, using: &rng)
            if character == " " { ms += base * .random(in: 0.3...0.8, using: &rng) }
            if ".,!?;:".contains(character) { ms += base * .random(in: 1.5...2.6, using: &rng) }
            if character == "\n" { ms += base * 2.5 }
            return ms
        }
        let total = raw.reduce(0, +)
        if total > maxTotal { raw = raw.map { $0 * maxTotal / total } }
        return raw.map { max(4, Int($0.rounded())) }
    }

    static func delays(for text: String) -> [Int] {
        var rng = SystemRandomNumberGenerator()
        return delays(for: text, using: &rng)
    }
}
