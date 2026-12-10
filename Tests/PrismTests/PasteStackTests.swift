import AppKit
import Testing
@testable import Prism

/// The paste stack must never change what a normal ⌘V pastes: after a stack paste the
/// pasteboard has to hold exactly what the user had copied. These tests use a private,
/// uniquely named pasteboard and a fake ⌘V; the real clipboard is never touched.
@MainActor
@Suite("Paste stack", .serialized)
struct PasteStackTests {

    private func makePasteboard() -> NSPasteboard {
        NSPasteboard.withUniqueName()
    }

    private func item(_ text: String, sensitive: Bool = false) -> StackItem {
        StackItem(kind: .text, text: text, isSensitive: sensitive)
    }

    // MARK: Queue

    @Test func fifoByDefaultAndReverse() {
        var queue = StackQueue()
        for t in ["one", "two", "three"] { queue.append(item(t)) }
        #expect(queue.ordered(reverse: false).map(\.text) == ["one", "two", "three"])
        #expect(queue.ordered(reverse: true).map(\.text) == ["three", "two", "one"])
        #expect(queue.popNext(reverse: false)?.text == "one")
        #expect(queue.popNext(reverse: true)?.text == "three")
        #expect(queue.popNext(reverse: false)?.text == "two")
        #expect(queue.popNext(reverse: false) == nil)
        #expect(queue.isEmpty)
    }

    @Test func removeByID() {
        var queue = StackQueue()
        let a = item("a"), b = item("b")
        queue.append(a); queue.append(b)
        #expect(queue.remove(id: a.id)?.text == "a")
        #expect(queue.remove(id: a.id) == nil)
        #expect(queue.ordered(reverse: false).map(\.text) == ["b"])
    }

    @Test func sensitiveItemsAreMaskedInTheUI() {
        let token = "ghp_" + "a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6qA3f"
        let entry = item("export TOKEN=" + token, sensitive: true)
        #expect(!entry.displayText.contains(token))
        #expect(entry.text?.contains(token) == true) // the real value is still what gets pasted
    }

    // MARK: Snapshot

    @Test func snapshotRoundTripKeepsEveryTypeAndItem() {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        let custom = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        let first = NSPasteboardItem()
        first.setString("secret", forType: .string)
        first.setData(Data(), forType: custom)
        let second = NSPasteboardItem()
        second.setString("https://example.com", forType: .URL)
        pb.clearContents()
        pb.writeObjects([first, second])

        let snapshot = PasteboardSnapshot(pb)
        pb.clearContents()
        pb.setString("something else", forType: .string)
        snapshot.restore(to: pb)

        #expect(pb.pasteboardItems?.count == 2)
        #expect(pb.pasteboardItems?.first?.string(forType: .string) == "secret")
        #expect(pb.pasteboardItems?.first?.types.contains(custom) == true)
        #expect(pb.pasteboardItems?.last?.string(forType: .URL) == "https://example.com")
    }

    // MARK: Paster

    private final class Recorder {
        var pastes = 0
        var ownWrites = 0
        /// What the pasteboard held when ⌘V was "pressed".
        var pastedTexts: [String?] = []
    }

    private func makePaster(_ pb: NSPasteboard, _ recorder: Recorder, delay: Duration = .milliseconds(20),
                            excluded: Bool = false, now: @escaping () -> Date = { Date() }) -> StackPaster {
        StackPaster(pasteboard: pb, restoreDelay: delay,
                    onOwnWrite: { recorder.ownWrites += 1 },
                    isFromExcludedApp: { excluded },
                    now: now,
                    postPaste: {
                        recorder.pastes += 1
                        recorder.pastedTexts.append(pb.string(forType: .string))
                    })
    }

    @Test func pasteRestoresTheUsersClipboard() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.declareTypes([.rtf, .string], owner: nil)
        pb.setString("what I copied", forType: .string)
        pb.setData(Data("{\\rtf1 what I copied}".utf8), forType: .rtf)

        let recorder = Recorder()
        let paster = makePaster(pb, recorder)
        paster.paste(item("stack item"), simulatePaste: true)
        #expect(pb.string(forType: .string) == "stack item")
        await paster.pendingRestore?.value

        #expect(recorder.pastes == 1)
        #expect(recorder.pastedTexts == ["stack item"])
        #expect(pb.string(forType: .string) == "what I copied")
        #expect(pb.data(forType: .rtf) == Data("{\\rtf1 what I copied}".utf8))
        #expect(recorder.ownWrites == 2) // the stack write and the restore are both ignored by the monitor
    }

    @Test func rapidPastesRestoreTheOriginalNotAStackItem() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        let recorder = Recorder()
        let paster = makePaster(pb, recorder, delay: .milliseconds(150))
        paster.paste(item("first"), simulatePaste: true)
        await Task.yield()
        paster.paste(item("second"), simulatePaste: true)
        await paster.pendingRestore?.value

        #expect(pb.string(forType: .string) == "original")
        #expect(recorder.pastedTexts.last == "second")
    }

    @Test func aCopyMadeDuringThePasteWins() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        let recorder = Recorder()
        let paster = makePaster(pb, recorder, delay: .milliseconds(80))
        paster.paste(item("stack item"), simulatePaste: true)
        // The user copies something new before the restore runs.
        pb.clearContents()
        pb.setString("newer copy", forType: .string)
        await paster.pendingRestore?.value

        #expect(pb.string(forType: .string) == "newer copy")
        #expect(recorder.ownWrites == 1) // the user's copy is not marked as ours
    }

    @Test func withoutAccessibilityTheItemStaysOnTheClipboard() {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        let recorder = Recorder()
        let paster = makePaster(pb, recorder)
        paster.paste(item("next item"), simulatePaste: false)

        #expect(paster.pendingRestore == nil)
        #expect(recorder.pastes == 0)
        #expect(pb.string(forType: .string) == "next item")
    }

    @Test func emptyClipboardIsRestoredEmpty() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()

        let recorder = Recorder()
        let paster = makePaster(pb, recorder)
        paster.paste(item("stack item"), simulatePaste: true)
        await paster.pendingRestore?.value

        #expect(pb.string(forType: .string) == nil)
    }

    // MARK: Private clipboard contents

    @Test func concealedContentIsNeverRestored() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        let password = NSPasteboardItem()
        password.setString("hunter2-password", forType: .string)
        password.setData(Data(), forType: ClipboardMonitor.concealedType)
        pb.clearContents()
        pb.writeObjects([password])

        let recorder = Recorder()
        let paster = makePaster(pb, recorder)
        paster.paste(item("stack item"), simulatePaste: true)
        await paster.pendingRestore?.value

        #expect(recorder.pastedTexts == ["stack item"])
        #expect(pb.string(forType: .string) == nil)
        #expect((pb.pasteboardItems ?? []).isEmpty)
        #expect(paster.pending == nil)
    }

    @Test func transientAndAutoGeneratedAreNotRestoredEither() async {
        for marker in [ClipboardMonitor.transientType, ClipboardMonitor.autoGeneratedType] {
            let pb = makePasteboard()
            defer { pb.releaseGlobally() }
            pb.clearContents()
            pb.declareTypes([.string, marker], owner: nil)
            pb.setString("one-time code 123456", forType: .string)
            pb.setData(Data(), forType: marker)

            let paster = makePaster(pb, Recorder())
            paster.paste(item("stack item"), simulatePaste: true)
            await paster.pendingRestore?.value
            #expect(pb.string(forType: .string) == nil)
        }
    }

    @Test func copiesFromExcludedAppsAreNotRestored() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("copied in a password manager", forType: .string)

        let paster = makePaster(pb, Recorder(), excluded: true)
        paster.paste(item("stack item"), simulatePaste: true)
        await paster.pendingRestore?.value
        #expect(pb.string(forType: .string) == nil)
    }

    @Test func snapshotIsDroppedAfterRestore() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        let paster = makePaster(pb, Recorder())
        paster.paste(item("stack item"), simulatePaste: true)
        if case .restore = paster.pending {} else { Issue.record("expected a pending restore") }
        await paster.pendingRestore?.value
        #expect(paster.pending == nil)
        #expect(paster.pendingRestore == nil)
    }

    @Test func discardOnStopDropsTheSnapshot() {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        let paster = makePaster(pb, Recorder(), delay: .seconds(10))
        paster.paste(item("stack item"), simulatePaste: true)
        #expect(paster.pending != nil)
        paster.discard()
        #expect(paster.pending == nil)
        #expect(paster.pendingRestore == nil)
        paster.restoreNow() // nothing left to restore
        #expect(pb.string(forType: .string) == "stack item")
    }

    @Test func staleSnapshotsAreNotRestored() async {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        pb.clearContents()
        pb.setString("original", forType: .string)

        var clock = Date()
        let paster = makePaster(pb, Recorder(), now: { clock })
        paster.paste(item("stack item"), simulatePaste: true)
        clock = clock.addingTimeInterval(6)
        await paster.pendingRestore?.value
        #expect(pb.string(forType: .string) == "stack item")
        #expect(paster.pending == nil)
    }

    @Test func plainTextDropsFormatting() {
        let pb = makePasteboard()
        defer { pb.releaseGlobally() }
        let rich = StackItem(kind: .richText, text: "Bold", rtfData: Data("{\\rtf1 \\b Bold}".utf8))
        rich.write(to: pb, plainText: true)
        #expect(pb.data(forType: .rtf) == nil)
        #expect(pb.string(forType: .string) == "Bold")
        rich.write(to: pb)
        #expect(pb.data(forType: .rtf) != nil)
    }
}
