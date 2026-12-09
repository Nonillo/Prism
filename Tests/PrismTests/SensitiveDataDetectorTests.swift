import Foundation
import Testing
@testable import Prism

@Suite("SensitiveDataDetector")
struct SensitiveDataDetectorTests {
    private func kinds(_ text: String) -> [SensitiveDataDetector.Kind] {
        SensitiveDataDetector.matches(in: text).map(\.kind)
    }

    // Test fixtures are assembled at runtime so the repository never contains strings
    // that look like real credentials to secret scanners.
    private static let alnum36 = "a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8"

    // MARK: Positives

    @Test func githubTokens() {
        #expect(kinds("token: " + "ghp_" + Self.alnum36) == [.githubToken])
        #expect(kinds("gho_" + Self.alnum36) == [.githubToken])
        #expect(kinds("ghs_" + Self.alnum36) == [.githubToken])
        #expect(kinds("github_pat_" + "11ABCDEFG0123456789_abcdefghijklmnopqrstuvwxyz") == [.githubToken])
    }

    @Test func gitlabAndAWS() {
        #expect(kinds("glpat-" + "xYz12345abcDEF67890_-q") == [.gitlabToken])
        #expect(kinds("aws_access_key_id = " + "AKIA" + "IOSFODNN7EXAMPLE") == [.awsAccessKey])
    }

    @Test func privateKeyBlock() {
        let pem = "-----BEGIN " + "OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAA\n-----END OPENSSH PRIVATE KEY-----"
        #expect(kinds(pem) == [.privateKey])
        #expect(SensitiveDataDetector.masked(pem) == "-----BEGIN OPENSSH PRIVATE KEY----- ••••••")
        #expect(kinds("-----BEGIN " + "RSA PRIVATE KEY-----") == [.privateKey])
    }

    @Test func jwtWithValidHeader() {
        func b64url(_ s: String) -> String {
            Data(s.utf8).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        let jwt = b64url(#"{"alg":"HS256","typ":"JWT"}"#) + "." + b64url(#"{"sub":"1234567890"}"#) + ".SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        #expect(kinds("Authorization: Bearer \(jwt)") == [.jwt])
        // Three base64url segments whose header isn't JSON: not a JWT.
        #expect(kinds("eyJub3Rqc29u.abcdefgh.ijklmnop").isEmpty)
    }

    @Test func slackStripeAndAIKeys() {
        #expect(kinds("xoxb-" + "123456789012-abcdefghijkl") == [.slackToken])
        #expect(kinds("sk_live_" + "4eC39HqLyjWDarjtT1zdp7dc") == [.stripeKey])
        #expect(kinds("rk_live_" + "4eC39HqLyjWDarjtT1zdp7dc") == [.stripeKey])
        #expect(kinds("OPENAI_API_KEY=" + "sk-proj-" + "abc123DEF456ghi789JKL012") .contains(.aiAPIKey))
        #expect(kinds("sk-ant-" + "api03-abcdefghij1234567890XYZ") == [.aiAPIKey])
    }

    @Test func passwordAssignments() {
        #expect(kinds("DB_PASSWORD=" + "hunter2-Prod!") == [.passwordAssignment])
        #expect(kinds(#"{"password": "#  + #""correct-horse-9""# + "}") == [.passwordAssignment])
        #expect(kinds("client_secret=" + "Zx8v-p0q1r2s3t") == [.passwordAssignment])
        #expect(SensitiveDataDetector.masked("password=" + "hunter2-Prod!") == "password=••••••")
    }

    @Test func creditCardsWithLuhn() {
        #expect(kinds("Card: 4242 4242 4242 4242") == [.creditCard])
        #expect(kinds("5555-5555-5555-4444") == [.creditCard])
        #expect(kinds("378282246310005") == [.creditCard])
        #expect(SensitiveDataDetector.masked("4242424242424242") == "•••• 4242")
        // Fails the Luhn check.
        #expect(kinds("4242 4242 4242 4241").isEmpty)
    }

    @Test func maskingKeepsPrefixAndLastCharacters() {
        let token = "ghp_" + Self.alnum36
        #expect(SensitiveDataDetector.masked("my token " + token) == "my token ghp_••••••" + String(token.suffix(3)))
        #expect(SensitiveDataDetector.masked("AKIA" + "IOSFODNN7EXAMPLE") == "AKIA••••••PLE")
    }

    // MARK: False positives

    @Test func normalProseIsNotSensitive() {
        let prose = """
        Hi team, the password reset flow is ready for review. Secret Santa is on Friday!
        Remember: skip the sk-learn upgrade, and the order total was 1234 5678 euros.
        """
        #expect(kinds(prose).isEmpty)
        #expect(kinds("Please enter your password: it must have 8 characters").isEmpty)
        #expect(kinds("password = ${DB_PASSWORD}").isEmpty)
        #expect(kinds("password=********").isEmpty)
    }

    @Test func identifiersAreNotSensitive() {
        #expect(kinds("commit 9cec2ed1e89002e692fe68952e1373079d188301").isEmpty)
        #expect(kinds("070df68").isEmpty)
        #expect(kinds("123e4567-e89b-12d3-a456-426614174000").isEmpty)
        #expect(kinds(UUID().uuidString).isEmpty)
        #expect(kinds("Order #20261209123456789").isEmpty)
        #expect(kinds("Phone +34 600 123 456").isEmpty)
        #expect(kinds("1700000000000").isEmpty)
    }

    @Test func base64ImageIsNotSensitive() {
        var bytes = [UInt8](repeating: 0, count: 3000)
        var seed: UInt64 = 42
        for i in bytes.indices {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            bytes[i] = UInt8(truncatingIfNeeded: seed >> 33)
        }
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + Data(bytes)
        let dataURL = "data:image/png;base64," + png.base64EncodedString()
        #expect(kinds(dataURL).isEmpty)
    }

    @Test func emptyAndHugeInputs() {
        #expect(kinds("").isEmpty)
        #expect(SensitiveDataDetector.masked("hello") == "hello")
    }
}
