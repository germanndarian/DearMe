import Foundation
import Testing
@testable import DearMeCore

struct ChecklistTests {
    @Test func readsLines() {
        let lines = Checklist.lines(of: "Shopping\n☐ Milk\n☑ Bread\n")
        #expect(lines.map(\.done) == [nil, false, true, nil])
        #expect(lines[1].range == NSRange(location: 9, length: 6))
        #expect(Checklist.lines(of: "").count == 1)
    }

    @Test func ticksAndUnticks() {
        let text = "☐ Milk\n☑ Bread"
        #expect(Checklist.toggled(text, lineAt: 3) == "☑ Milk\n☑ Bread")
        #expect(Checklist.toggled(text, lineAt: 8) == "☐ Milk\n☐ Bread")
        #expect(Checklist.toggled("no list", lineAt: 2) == nil)
    }

    @Test func onlyTheBoxTakesAClick() {
        let text = "☐ Milk\nplain"
        #expect(Checklist.isBox(at: 0, in: text))
        #expect(!Checklist.isBox(at: 3, in: text))
        #expect(!Checklist.isBox(at: 7, in: text))
    }

    @Test func theListButtonMakesItems() {
        let made = Checklist.listToggled("Scan\nSign\nSend", selection: NSRange(location: 0, length: 14))
        #expect(made.text == "☐ Scan\n☐ Sign\n☐ Send")
        #expect(made.cursor == made.text.utf16.count)

        let one = Checklist.listToggled("Scan\nSign", selection: NSRange(location: 6, length: 0))
        #expect(one.text == "Scan\n☐ Sign")
        #expect(one.cursor == 8)

        let empty = Checklist.listToggled("", selection: NSRange(location: 0, length: 0))
        #expect(empty.text == "☐ ")
        #expect(empty.cursor == 2)
    }

    @Test func theListButtonTakesItemsAwayAgain() {
        let back = Checklist.listToggled("☐ Scan\n☑ Sign", selection: NSRange(location: 0, length: 13))
        #expect(back.text == "Scan\nSign")
        // Mixed lines become items; the ones that already are stay as they are.
        let mixed = Checklist.listToggled("☑ Scan\nSign", selection: NSRange(location: 0, length: 11))
        #expect(mixed.text == "☑ Scan\n☐ Sign")
    }

    @Test func returnContinuesTheList() {
        let next = Checklist.afterReturn("☐ Milk", at: 6)
        #expect(next?.text == "☐ Milk\n☐ ")
        #expect(next?.cursor == 9)
        // Return on an empty item ends the list.
        let ended = Checklist.afterReturn("☐ Milk\n☐ ", at: 9)
        #expect(ended?.text == "☐ Milk\n")
        #expect(ended?.cursor == 7)
        #expect(Checklist.afterReturn("plain", at: 5) == nil)
    }
}
