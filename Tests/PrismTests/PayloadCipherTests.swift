import Foundation
import CryptoKit
import Testing
@testable import Prism

@Suite("PayloadCipher")
struct PayloadCipherTests {
    let cipher = PayloadCipher(key: PayloadCipher.randomKey())

    @Test func roundTrip() throws {
        let payload = ClipPayload(text: "Hello, Prism ✨", rtfData: Data("{\\rtf1 hi}".utf8),
                                  filePaths: ["/tmp/a.txt"], colorHex: nil)
        let sealed = try cipher.seal(payload.encoded())
        #expect(sealed.first == PayloadCipher.formatVersion)
        #expect(try ClipPayload.decode(cipher.open(sealed)) == payload)
    }

    @Test func ciphertextHidesPlaintextAndIsRandomized() throws {
        let secret = Data("the quick brown fox jumps over the lazy dog".utf8)
        let a = try cipher.seal(secret)
        let b = try cipher.seal(secret)
        #expect(a != b)
        #expect(a.range(of: Data("quick brown".utf8)) == nil)
    }

    @Test func wrongKeyOrTamperingFails() throws {
        let sealed = try cipher.seal(Data("data".utf8))
        let other = PayloadCipher(key: PayloadCipher.randomKey())
        #expect(throws: (any Error).self) { try other.open(sealed) }
        var tampered = sealed
        tampered[tampered.count - 1] ^= 0xFF
        #expect(throws: (any Error).self) { try cipher.open(tampered) }
        #expect(throws: (any Error).self) { try cipher.open(Data([9, 1, 2, 3])) }
    }

    @Test func keyedContentHash() {
        let other = PayloadCipher(key: PayloadCipher.randomKey())
        let h1 = cipher.contentHash("text", Data("abc".utf8))
        #expect(h1 == cipher.contentHash("text", Data("abc".utf8)))
        #expect(h1 != cipher.contentHash("link", Data("abc".utf8)))
        #expect(h1 != other.contentHash("text", Data("abc".utf8)))
        #expect(h1.count == 64)
    }

    /// 200 typical items: sealing + opening everything (what a cold search does) stays well
    /// under the time of a single frame budget multiple.
    @Test func twoHundredItemsAreFast() throws {
        let items = (0..<200).map { i in
            ClipPayload(text: String(repeating: "Line \(i) of copied text. ", count: 20), rtfData: nil,
                        filePaths: [], colorHex: nil)
        }
        let start = ContinuousClock.now
        let sealed = try items.map { try cipher.seal($0.encoded()) }
        let sealTime = ContinuousClock.now - start
        let openStart = ContinuousClock.now
        let opened = try sealed.map { try ClipPayload.decode(cipher.open($0)) }
        let openTime = ContinuousClock.now - openStart
        #expect(opened == items)
        print("PayloadCipher: seal 200 = \(sealTime), open+decode 200 = \(openTime)")
        #expect(openTime < .milliseconds(100))
    }
}
