import Foundation
import Testing
@testable import Prism

@Suite("Transform")
struct TransformTests {

    // MARK: Case

    @Test func upperAndLowerKeepEmoji() {
        #expect(Transform.uppercase("héllo 👋 world") == "HÉLLO 👋 WORLD")
        #expect(Transform.lowercase("ÁRBOL 🌳 Tree") == "árbol 🌳 tree")
        #expect(Transform.uppercase("") == "")
    }

    @Test func titleCase() {
        #expect(Transform.titleCase("hello wORLD from prism") == "Hello World From Prism")
    }

    @Test func wordSplitting() {
        #expect(Transform.words(in: "parseHTTPResponse2xx") == ["parse", "HTTP", "Response2xx"])
        #expect(Transform.words(in: "  hello--world__again ") == ["hello", "world", "again"])
        #expect(Transform.words(in: "") == [])
        #expect(Transform.words(in: "🚀🚀") == [])
    }

    @Test func identifierCases() {
        #expect(Transform.camelCase("Hello world_example") == "helloWorldExample")
        #expect(Transform.camelCase("user ID number") == "userIdNumber")
        #expect(Transform.snakeCase("Hello worldExample") == "hello_world_example")
        #expect(Transform.kebabCase("Hello worldExample") == "hello-world-example")
        #expect(Transform.snakeCase("XMLHttpRequest") == "xml_http_request")
        #expect(Transform.camelCase("") == "")
        #expect(Transform.kebabCase("ship it 🚀 now") == "ship-it-now")
        #expect(Transform.camelCase("año nuevo") == "añoNuevo")
    }

    // MARK: Whitespace and lines

    @Test func whitespace() {
        #expect(Transform.trimWhitespace("  \n\thi there \n") == "hi there")
        #expect(Transform.singleLine("a  b\n\nc\t d\r\n e") == "a b c d e")
        #expect(Transform.singleLine("   ") == "")
    }

    @Test func sortAndDedupeLines() {
        #expect(Transform.sortLines("banana\nApple\ncherry\nitem10\nitem2") == "Apple\nbanana\ncherry\nitem2\nitem10")
        #expect(Transform.removeDuplicateLines("b\na\nb\nc\na") == "b\na\nc")
        #expect(Transform.removeDuplicateLines("") == "")
    }

    @Test func counts() {
        #expect(Transform.counts("Hello, world! Two lines\nhere") == .init(words: 5, characters: 28, lines: 2))
        #expect(Transform.counts("") == .init(words: 0, characters: 0, lines: 0))
        #expect(Transform.counts("👋🏽 hi").characters == 4)
    }

    // MARK: JSON

    @Test func prettyJSONKeepsOrderAndNumbers() throws {
        let input = #"{"b":1,"a":1.10,"c":[],"d":{"e":"x, y: {z}","f":[1e3,true,null]}}"#
        let expected = """
        {
          "b": 1,
          "a": 1.10,
          "c": [],
          "d": {
            "e": "x, y: {z}",
            "f": [
              1e3,
              true,
              null
            ]
          }
        }
        """
        #expect(Transform.prettyJSON(input) == expected)
        #expect(Transform.minifyJSON(expected) == input)
    }

    @Test func jsonEscapesAndUnicode() {
        let input = #"{ "q" : "say \"hi\" \\ ok", "emoji": "🎉" }"#
        #expect(Transform.minifyJSON(input) == #"{"q":"say \"hi\" \\ ok","emoji":"🎉"}"#)
    }

    @Test func invalidJSON() {
        #expect(Transform.prettyJSON("{\"a\": }") == nil)
        #expect(Transform.prettyJSON("not json") == nil)
        #expect(Transform.prettyJSON("42") == nil)        // only objects/arrays
        #expect(Transform.prettyJSON("\"text\"") == nil)
        #expect(Transform.minifyJSON("") == nil)
        #expect(Transform.isJSON("[1, 2]"))
        #expect(Transform.prettyJSON("[]") == "[]")
    }

    // MARK: Color

    @Test func colorFormats() throws {
        let c = try #require(Transform.rgb(fromHex: "#6B5CF6"))
        #expect(c == .init(r: 107, g: 92, b: 246))
        #expect(Transform.hexString(c) == "#6B5CF6")
        #expect(Transform.rgbFunction(c) == "rgb(107, 92, 246)")
        #expect(Transform.hslFunction(c) == "hsl(246, 90%, 66%)")
        #expect(Transform.swiftUIColor(c) == "Color(red: 0.420, green: 0.361, blue: 0.965)")
        #expect(Transform.hexLiteral(c) == "0x6B5CF6")
    }

    @Test func colorParsing() {
        #expect(Transform.rgb(fromHex: "#fff") == .init(r: 255, g: 255, b: 255))
        #expect(Transform.rgb(fromHex: "0x000000") == .init(r: 0, g: 0, b: 0))
        #expect(Transform.rgb(fromHex: "#12345") == nil)
        #expect(Transform.rgb(fromHex: "#GGGGGG") == nil)
        #expect(Transform.rgb(fromHex: "") == nil)
        #expect(Transform.hslFunction(.init(r: 128, g: 128, b: 128)) == "hsl(0, 0%, 50%)")
        #expect(Transform.hslFunction(.init(r: 255, g: 0, b: 0)) == "hsl(0, 100%, 50%)")
    }

    // MARK: URL

    @Test func removesTrackingParameters() {
        let url = "https://example.com/a?utm_source=x&id=7&fbclid=abc&q=caf%C3%A9&UTM_Medium=y#section"
        #expect(Transform.removeTrackingParameters(url) == "https://example.com/a?id=7&q=caf%C3%A9#section")
        #expect(Transform.removeTrackingParameters("https://example.com/?gclid=1&mc_eid=2&igshid=3")
            == "https://example.com/")
        #expect(Transform.removeTrackingParameters("https://example.com/plain") == "https://example.com/plain")
        #expect(Transform.removeTrackingParameters("not a url") == nil)
        #expect(Transform.hasTrackingParameters(url))
        #expect(!Transform.hasTrackingParameters("https://example.com/?id=1"))
    }

    @Test func domain() {
        #expect(Transform.domain("https://www.example.co.uk/path?x=1") == "example.co.uk")
        #expect(Transform.domain("https://docs.swift.org") == "docs.swift.org")
        #expect(Transform.domain("nope") == nil)
    }

    // MARK: Encoding

    @Test func base64RoundTrip() {
        #expect(Transform.base64Encode("Hola 👋") == "SG9sYSDwn5GL")
        #expect(Transform.base64Decode("SG9sYSDwn5GL") == "Hola 👋")
        #expect(Transform.base64Decode("SG9sYQ") == "Hola")          // missing padding
        #expect(Transform.base64Decode("SG9s\nYQ==") == "Hola")      // line break
        #expect(Transform.base64Encode("") == "")
    }

    @Test func base64RejectsInvalidAndNonUTF8() {
        #expect(Transform.base64Decode("/w==") == nil)   // 0xFF is not valid UTF-8
        #expect(Transform.base64Decode("not base64!") == nil)
        #expect(Transform.base64Decode("") == nil)
        #expect(Transform.base64Decode("abcde") == nil)
    }

    @Test func urlEncoding() {
        #expect(Transform.urlEncode("a b&c=d/é🙂") == "a%20b%26c%3Dd%2F%C3%A9%F0%9F%99%82")
        #expect(Transform.urlDecode("a%20b%26c%3Dd%2F%C3%A9%F0%9F%99%82") == "a b&c=d/é🙂")
        #expect(Transform.urlDecode("no escapes") == nil)
        #expect(Transform.urlDecode("bad %ZZ escape") == nil)
        #expect(Transform.urlEncode("") == "")
    }

    @Test func fileName() {
        #expect(Transform.fileName("/Users/me/Documents/Report final.pdf") == "Report final.pdf")
    }
}

@Suite("Quick actions")
struct QuickActionTests {
    @Test func textActionsIncludeJSONOnlyWhenValid() {
        let json = QuickAction.actions(for: .text(#"{"a":1}"#))
        #expect(json.prefix(2) == [.prettyJSON, .minifyJSON])
        #expect(!QuickAction.actions(for: .text("hello")).contains(.prettyJSON))
    }

    @Test func decodersOnlyWhenTheyWouldSucceed() {
        #expect(QuickAction.actions(for: .text("SG9sYQ==")).contains(.base64Decode))
        #expect(!QuickAction.actions(for: .text("hello world")).contains(.base64Decode))
        #expect(QuickAction.actions(for: .text("a%20b")).contains(.urlDecode))
        #expect(!QuickAction.actions(for: .text("a b")).contains(.urlDecode))
    }

    @Test func actionsByKind() {
        #expect(QuickAction.actions(for: .color(hex: "#6B5CF6")).count == 5)
        #expect(QuickAction.actions(for: .color(hex: "nope")).isEmpty)
        #expect(QuickAction.actions(for: .files(["/tmp/a.txt"])) == [.revealInFinder, .copyPath, .copyFileName])
        #expect(QuickAction.actions(for: .none).isEmpty)
        let url = QuickAction.actions(for: .url("https://example.com/?utm_source=x"))
        #expect(url.contains(.removeTracking) && url.contains(.openURL) && url.contains(.copyDomain))
        #expect(!QuickAction.actions(for: .url("https://example.com/")).contains(.removeTracking))
    }

    @Test func results() {
        #expect(QuickAction.snakeCase.run(.text("Hello World")) == .text("hello_world"))
        #expect(QuickAction.colorRGB.run(.color(hex: "#FF0000")) == .text("rgb(255, 0, 0)"))
        #expect(QuickAction.copyDomain.run(.url("https://www.apple.com/mac")) == .copy("apple.com"))
        #expect(QuickAction.copyFileName.run(.files(["/a/b.txt", "/c/d.png"])) == .copy("b.txt\nd.png"))
        #expect(QuickAction.openURL.run(.url("https://example.com")) == .open(URL(string: "https://example.com")!))
        #expect(QuickAction.prettyJSON.run(.text("{oops")) == nil)
        if case .info = QuickAction.counts.run(.text("one two")) {} else { Issue.record("counts should be info") }
        #expect(QuickAction.uppercase.run(.color(hex: "#FFF")) == nil)
    }
}
