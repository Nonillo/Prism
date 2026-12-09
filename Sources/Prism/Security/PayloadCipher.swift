import Foundation
import CryptoKit

/// AES-256-GCM sealing for history and snippet payloads, plus a keyed content hash so
/// duplicate detection doesn't need a plaintext-derived digest on disk.
///
/// Sealed format: 1 version byte (`0x01`) followed by CryptoKit's combined
/// representation (12-byte nonce ‖ ciphertext ‖ 16-byte tag).
nonisolated struct PayloadCipher: Sendable {
    enum CipherError: Error { case unsupportedFormat }

    static let formatVersion: UInt8 = 1

    let key: SymmetricKey

    init(key: SymmetricKey) { self.key = key }

    static func randomKey() -> SymmetricKey { SymmetricKey(size: .bits256) }

    func seal(_ plaintext: Data) throws -> Data {
        guard let combined = try AES.GCM.seal(plaintext, using: key).combined else {
            throw CipherError.unsupportedFormat
        }
        var output = Data([Self.formatVersion])
        output.append(combined)
        return output
    }

    func open(_ sealed: Data) throws -> Data {
        guard sealed.first == Self.formatVersion else { throw CipherError.unsupportedFormat }
        let box = try AES.GCM.SealedBox(combined: sealed.dropFirst())
        return try AES.GCM.open(box, using: key)
    }

    func seal(string: String) throws -> Data { try seal(Data(string.utf8)) }

    func openString(_ sealed: Data) throws -> String {
        String(decoding: try open(sealed), as: UTF8.self)
    }

    /// HMAC-SHA256 over `domain` and `data`, hex-encoded.
    func contentHash(_ domain: String, _ data: Data) -> String {
        var hmac = HMAC<SHA256>(key: key)
        hmac.update(data: Data(domain.utf8))
        hmac.update(data: Data([0]))
        hmac.update(data: data)
        return Data(hmac.finalize()).map { String(format: "%02x", $0) }.joined()
    }
}

/// Plaintext content of a history item, stored sealed as one blob.
/// Image bytes and thumbnails are sealed separately (they are large and loaded lazily).
nonisolated struct ClipPayload: Codable, Sendable, Equatable {
    var text: String?
    var rtfData: Data?
    var filePaths: [String] = []
    var colorHex: String?

    static let empty = ClipPayload()

    func encoded() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> ClipPayload {
        try PropertyListDecoder().decode(ClipPayload.self, from: data)
    }

    var byteCount: Int {
        (text?.utf8.count ?? 0) + (rtfData?.count ?? 0) + filePaths.reduce(0) { $0 + $1.utf8.count }
            + (colorHex?.utf8.count ?? 0)
    }
}
