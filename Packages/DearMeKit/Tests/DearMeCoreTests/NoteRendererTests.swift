import AppKit
import Testing
@testable import DearMeCore

struct NoteRendererTests {
    /// How many pixels of a picture are not fully see-through.
    private func inkedPixels(_ rep: NSBitmapImageRep) -> Int {
        var count = 0
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.05 {
                count += 1
            }
        }
        return count
    }

    @Test func drawsEveryIconSize() {
        let note = Note(text: "Ask Lena for the stats slides", colour: .blue, tilt: -1)
        for size in NoteRenderer.iconSizes {
            let rep = NoteRenderer.bitmap(of: note, pixels: size.pixels)
            #expect(rep.pixelsWide == size.pixels)
            // The paper covers most of the square at every size.
            #expect(inkedPixels(rep) > size.pixels * size.pixels / 2)
        }
        #expect(NoteRenderer.icon(for: note).representations.count == NoteRenderer.iconSizes.count)
        #expect(NoteRenderer.icns(for: note).prefix(4) == Data("icns".utf8))
    }

    @Test func theTextShowsOnBigIconsOnly() {
        let blank = Note(text: "", colour: .yellow, tilt: 0)
        var written = blank
        written.text = "Final versions only"
        #expect(NoteRenderer.bitmap(of: blank, pixels: 256).tiffRepresentation
            != NoteRenderer.bitmap(of: written, pixels: 256).tiffRepresentation)
        #expect(NoteRenderer.bitmap(of: blank, pixels: 32).tiffRepresentation
            == NoteRenderer.bitmap(of: written, pixels: 32).tiffRepresentation)
    }

    @Test func everyPaperLooksDifferent() {
        let pictures = NotePaper.allCases.map { paper in
            NoteRenderer.bitmap(of: Note(colour: .green, paper: paper, tilt: 0), pixels: 128).tiffRepresentation
        }
        #expect(Set(pictures).count == NotePaper.allCases.count)
    }

    @Test func tickedItemsAreStruckThrough() {
        let text = NoteText.attributed("☑ Done\n☐ Open", writing: .marker, size: 20, ink: .black)
        #expect(text.attribute(.strikethroughStyle, at: 3, effectiveRange: nil) != nil)
        #expect(text.attribute(.strikethroughStyle, at: 0, effectiveRange: nil) == nil)   // the box itself stays clear
        #expect(text.attribute(.strikethroughStyle, at: 10, effectiveRange: nil) == nil)
    }

    @Test func aColourOfYourOwnIsDrawn() {
        let named = NoteRenderer.bitmap(of: Note(colour: .yellow, tilt: 0), pixels: 64)
        let own = NoteRenderer.bitmap(of: Note(colour: .yellow, custom: 0x20b2aa, tilt: 0), pixels: 64)
        #expect(named.tiffRepresentation != own.tiffRepresentation)
    }

    @Test func longTextIsDrawnSmaller() {
        let box = CGSize(width: 200, height: 160)
        let short = NoteRenderer.fittingFontSize(for: "Hi", writing: .marker, in: box, largest: 60, smallest: 12)
        let long = NoteRenderer.fittingFontSize(for: String(repeating: "a long note ", count: 12), writing: .marker,
                                                in: box, largest: 60, smallest: 12)
        #expect(short == 60)
        #expect(long < short)
        #expect(long >= 12)
    }

    @Test func everyWritingHasAFont() {
        let names = NoteWriting.allCases.map { NoteRenderer.font(for: $0, size: 20).fontName }
        #expect(Set(names).count == NoteWriting.allCases.count)
    }
}
