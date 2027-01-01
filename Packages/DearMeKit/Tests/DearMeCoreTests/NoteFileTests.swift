import AppKit
import Foundation
import Testing
@testable import DearMeCore

struct NoteFileTests {
    /// A fresh folder for one test, removed afterwards.
    private func inTemporaryFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("DearMeTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    private func attributeSize(_ name: String, of url: URL) -> Int {
        getxattr(url.path, name, nil, 0, 0, 0)
    }

    private func fileNumber(of url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.systemFileNumber] as? Int) ?? -1
    }

    @Test func writesTheNoteAndItsIcon() throws {
        try inTemporaryFolder { folder in
            let url = folder.appendingPathComponent("Deadline.dearme")
            let note = Note(text: "Hand in by Fri 15 Jan!", colour: .pink)
            let iconSet = try NoteFile.write(note, to: url)
            #expect(iconSet)
            let back = try NoteFile.read(url)
            #expect(back == note)
            #expect(attributeSize("com.apple.ResourceFork", of: url) > 0)
            let hidden = try url.resourceValues(forKeys: [.hasHiddenExtensionKey]).hasHiddenExtension
            #expect(hidden == true)
        }
    }

    @Test func savingAgainKeepsTheSameFileAndItsIcon() throws {
        try inTemporaryFolder { folder in
            let url = folder.appendingPathComponent("Note.dearme")
            var note = Note(text: "first")
            try NoteFile.write(note, to: url)
            let before = try fileNumber(of: url)

            // Something only a file kept in place holds on to, like a Finder tag.
            #expect(setxattr(url.path, "com.germanndarian.dearme.test", "kept", 4, 0, 0) == 0)

            note.text = "second, and quite a bit longer than the first"
            note.colour = .blue
            let iconSet = try NoteFile.write(note, to: url)
            #expect(iconSet)

            let after = try fileNumber(of: url)
            #expect(after == before)
            let back = try NoteFile.read(url)
            #expect(back == note)
            #expect(attributeSize("com.apple.ResourceFork", of: url) > 0)
            #expect(attributeSize("com.germanndarian.dearme.test", of: url) == 4)
        }
    }

    @Test func aShorterSaveLeavesNothingBehind() throws {
        try inTemporaryFolder { folder in
            let url = folder.appendingPathComponent("Note.dearme")
            var note = Note(text: String(repeating: "long ", count: 200))
            try NoteFile.write(note, to: url)
            note.text = "short"
            try NoteFile.write(note, to: url)
            let back = try NoteFile.read(url)
            #expect(back.text == "short")
        }
    }

    /// The icon pictures stored on a file, as icns slot names and their sizes in bytes.
    private func storedIcon(of url: URL) -> [(slot: String, bytes: Int)] {
        let size = attributeSize("com.apple.ResourceFork", of: url)
        guard size > 0 else { return [] }
        var bytes = [UInt8](repeating: 0, count: size)
        getxattr(url.path, "com.apple.ResourceFork", &bytes, size, 0, 0)
        func number(at i: Int) -> Int { bytes[i..<i + 4].reduce(0) { $0 << 8 | Int($1) } }
        let icns = number(at: 0) + 4
        var found: [(slot: String, bytes: Int)] = []
        var i = icns + 8
        while i + 8 <= icns + number(at: icns + 4) {
            let length = number(at: i + 4)
            guard length > 8 else { break }
            found.append((String(decoding: bytes[i..<i + 4], as: UTF8.self), length - 8))
            i += length
        }
        return found
    }

    @Test func theIconHoldsEachSizeOnce() throws {
        try inTemporaryFolder { folder in
            let url = folder.appendingPathComponent("Note.dearme")
            try NoteFile.write(Note(text: "Final versions only. Drafts go in Old"), to: url)
            #expect(storedIcon(of: url).map(\.slot) == ["ic11", "ic12", "ic07", "ic13", "ic14"])
        }
    }

    @Test func theIconStaysLight() throws {
        try inTemporaryFolder { folder in
            // The heaviest kind: long text on grid paper.
            let url = folder.appendingPathComponent("Note.dearme")
            let text = "Final versions only. Drafts go in Old. Ask Lena before you move anything in here."
            try NoteFile.write(Note(text: text, paper: .grid), to: url)
            let bytes = attributeSize("com.apple.ResourceFork", of: url)
            print("ICON BYTES", bytes, storedIcon(of: url))
            #expect(bytes < 160_000)
        }
    }

    @Test func macOSSeesTheCustomIcon() throws {
        try inTemporaryFolder { folder in
            let url = folder.appendingPathComponent("Note.dearme")
            try NoteFile.write(Note(text: "hello"), to: url)
            var info = [UInt8](repeating: 0, count: 32)
            #expect(getxattr(url.path, "com.apple.FinderInfo", &info, 32, 0, 0) == 32)
            #expect(info[8] & 0x04 != 0)     // has a custom icon
            #expect(info[9] & 0x10 != 0)     // extension hidden
        }
    }

    @Test func aNoteThatLostItsIconGetsItBack() throws {
        try inTemporaryFolder { folder in
            // What arrives after a plain zip: the text, and nothing else.
            let url = folder.appendingPathComponent("Travelled.dearme")
            let note = Note(text: "I came through a zip", colour: .green)
            try note.encoded().write(to: url)
            #expect(!NoteFile.hasIcon(url))

            let drawn = NoteFile.drawIcon(of: note, onto: url)
            #expect(drawn)
            #expect(NoteFile.hasIcon(url))
            let back = try NoteFile.read(url)
            #expect(back == note)
        }
    }

    @Test func findsAFreeName() throws {
        try inTemporaryFolder { folder in
            let first = NoteFile.freeURL(in: folder)
            #expect(first.lastPathComponent == "Note.dearme")
            try NoteFile.write(Note(), to: first)
            let second = NoteFile.freeURL(in: folder)
            #expect(second.lastPathComponent == "Note 2.dearme")
            try NoteFile.write(Note(), to: second)
            #expect(NoteFile.freeURL(in: folder).lastPathComponent == "Note 3.dearme")
        }
    }

    @Test func knowsANoteByItsName() {
        #expect(NoteFile.isNote(URL(fileURLWithPath: "/tmp/Deadline.dearme")))
        #expect(NoteFile.isNote(URL(fileURLWithPath: "/tmp/Deadline.DEARME")))
        #expect(!NoteFile.isNote(URL(fileURLWithPath: "/tmp/Deadline.txt")))
        #expect(NoteFile.title(of: URL(fileURLWithPath: "/tmp/Read me first.dearme")) == "Read me first")
    }
}
