import AppKit
import DearMeCore
import SwiftUI

/// What a note window shows: the paper you type on, and a small bar of tools under it.
struct NoteView: View {
    let model: NoteModel
    var actions: NoteActions?
    let close: () -> Void

    static let paperSide: CGFloat = 320
    /// Room around the paper for its shadow.
    static let margin: CGFloat = 28
    static let toolsHeight: CGFloat = 40
    static let gap: CGFloat = 14
    static let windowSize = NSSize(width: paperSide + 2 * margin,
                                   height: paperSide + 2 * margin + gap + toolsHeight)

    private var tint: NoteTint { model.note.tint }
    private var ink: Color { Color(hex: tint.ink) }
    private var writing: Font { Font(NoteRenderer.font(for: model.note.writing, size: NoteEditor.fontSize) as CTFont) }

    var body: some View {
        VStack(spacing: Self.gap) {
            paper
            tools
        }
        .padding(Self.margin)
        .frame(width: Self.windowSize.width, height: Self.windowSize.height, alignment: .top)
        .onAppear { DispatchQueue.main.async { model.editor?.window?.makeFirstResponder(model.editor) } }
    }

    // MARK: The paper

    private var paper: some View {
        ZStack(alignment: .topLeading) {
            PaperShape()
                .fill(Color(hex: tint.paper))
                .shadow(color: .black.opacity(0.3), radius: 12, y: 7)
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                drawPattern(in: &context, rect: rect)
                context.fill(Path(NoteGeometry.strip(in: rect, yDown: true)), with: .color(Color(hex: tint.strip)))
            }
            .clipShape(PaperShape())
            .allowsHitTesting(false)
            FoldShape()
                .fill(Color(hex: tint.fold))
                .shadow(color: .black.opacity(0.22), radius: 3, x: -1, y: -1)
                .allowsHitTesting(false)
            header
            editor
        }
        .frame(width: Self.paperSide, height: Self.paperSide)
    }

    /// The glue strip doubles as the title bar: a close button, the note's name, and a place to drag the window by.
    private var header: some View {
        ZStack {
            WindowDragHandle()
            Text(model.title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(ink.opacity(0.7))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 36)
                .allowsHitTesting(false)
            HStack {
                Button(action: close) {
                    Circle().fill(ink.opacity(0.3)).frame(width: 13, height: 13)
                        .overlay(Image(systemName: "xmark").font(.system(size: 7, weight: .black))
                            .foregroundStyle(Color(hex: tint.strip)))
                }
                .buttonStyle(.plain)
                .help("Close")
                .accessibilityLabel("Close")
                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(height: Self.paperSide * NoteGeometry.stripFraction)
    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            if model.note.text.isEmpty {
                Text("Dear me,")
                    .font(writing)
                    .foregroundStyle(ink.opacity(0.35))
                    .padding(.leading, 4)
                    .allowsHitTesting(false)
            }
            NoteEditor(model: model)
        }
        .padding(EdgeInsets(top: Self.paperSide * NoteGeometry.stripFraction + 10, leading: 17, bottom: 20, trailing: 17))
    }

    private func drawPattern(in context: inout GraphicsContext, rect: CGRect) {
        let top = rect.height * NoteGeometry.stripFraction
        let gap: CGFloat = 30
        let faint = GraphicsContext.Shading.color(ink.opacity(0.16))
        switch model.note.paper {
        case .plain:
            break
        case .lined:
            for y in stride(from: top + gap + 12, to: rect.maxY, by: gap) {
                context.fill(Path(CGRect(x: 0, y: y, width: rect.width, height: 1)), with: faint)
            }
        case .grid:
            for y in stride(from: top + gap, to: rect.maxY, by: gap) {
                context.fill(Path(CGRect(x: 0, y: y, width: rect.width, height: 1)), with: faint)
            }
            for x in stride(from: gap, to: rect.maxX, by: gap) {
                context.fill(Path(CGRect(x: x, y: top, width: 1, height: rect.height - top)), with: faint)
            }
        case .dots:
            for y in stride(from: top + gap, to: rect.maxY, by: gap) {
                for x in stride(from: gap, to: rect.maxX, by: gap) {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1.6, y: y - 1.6, width: 3.2, height: 3.2)),
                                 with: .color(ink.opacity(0.3)))
                }
            }
        }
    }

    // MARK: The tools

    private var tools: some View {
        HStack(spacing: 4) {
            ForEach(NoteColour.allCases, id: \.self) { colour in
                swatch(Color(hex: colour.tint.paper), name: colour.name,
                       isOn: model.note.custom == nil && model.note.colour == colour) { model.setColour(colour) }
            }
            swatch(AngularGradient(colors: [.red, .yellow, .green, .blue, .purple, .red], center: .center),
                   name: "Your own colour", isOn: model.note.custom != nil) { ColourPicker.shared.pick(for: model) }
            Divider().frame(height: 18).padding(.horizontal, 3)
            Menu {
                Picker("Paper", selection: Binding(get: { model.note.paper }, set: { model.setPaper($0) })) {
                    ForEach(NotePaper.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "squareshape.split.3x3").frame(width: 22)
            }
            .help("Paper")
            .accessibilityLabel("Paper")
            Menu {
                Picker("Writing", selection: Binding(get: { model.note.writing }, set: { model.setWriting($0) })) {
                    ForEach(NoteWriting.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "textformat").frame(width: 22)
            }
            .help("Writing")
            .accessibilityLabel("Writing")
            Button { model.editor?.toggleList() } label: {
                Image(systemName: "checklist").frame(width: 22)
            }
            .buttonStyle(.plain)
            .help("Checklist")
            .accessibilityLabel("Checklist")
            Divider().frame(height: 18).padding(.horizontal, 3)
            place
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .font(.system(size: 14, weight: .medium))
        .padding(.horizontal, 12)
        .frame(height: Self.toolsHeight)
        .background(Capsule().fill(Color(nsColor: .windowBackgroundColor)).shadow(color: .black.opacity(0.22), radius: 8, y: 3))
        .overlay(Capsule().strokeBorder(.primary.opacity(0.1), lineWidth: 0.5))
    }

    private func swatch(_ fill: some ShapeStyle, name: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(fill)
                .overlay(Circle().strokeBorder(.black.opacity(0.2), lineWidth: 0.5))
                .frame(width: 17, height: 17)
                .padding(2.5)
                .overlay(Circle().strokeBorder(.primary, lineWidth: isOn ? 1.5 : 0))
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// A placed note can be shown in its folder. A loose one has no folder yet, so it gets places to go instead.
    @ViewBuilder
    private var place: some View {
        if model.isLoose, let actions {
            Menu {
                Button("Put on Desktop") { actions.putOnDesktop(FoundNote(url: model.url, note: model.note)) }
                Button("Move to…") { actions.chooseFolder(for: FoundNote(url: model.url, note: model.note)) }
            } label: {
                Image(systemName: "tray.and.arrow.up").frame(width: 22)
            }
            .help("Put this note in a folder")
            .accessibilityLabel("Put this note in a folder")
        } else {
            Button { model.showInFinder() } label: {
                Image(systemName: "folder").frame(width: 22)
            }
            .buttonStyle(.plain)
            .help("Show in Finder")
            .accessibilityLabel("Show in Finder")
        }
    }
}

/// The system's colour window, for a note colour of the user's own.
final class ColourPicker: NSObject {
    static let shared = ColourPicker()
    private weak var model: NoteModel?

    func pick(for model: NoteModel) {
        self.model = model
        let panel = NSColorPanel.shared
        panel.showsAlpha = false
        panel.color = NSColor(Color(hex: model.note.tint.paper))
        panel.setTarget(self)
        panel.setAction(#selector(changed(_:)))
        panel.level = .floating
        panel.orderFront(nil)
    }

    @objc private func changed(_ sender: NSColorPanel) {
        guard let colour = sender.color.usingColorSpace(.sRGB) else { return }
        func byte(_ part: CGFloat) -> UInt32 { UInt32((min(max(part, 0), 1) * 255).rounded()) }
        model?.setCustom(byte(colour.redComponent) << 16 | byte(colour.greenComponent) << 8 | byte(colour.blueComponent))
    }
}

private nonisolated struct PaperShape: Shape {
    func path(in rect: CGRect) -> Path { Path(NoteGeometry.paper(in: rect, yDown: true)) }
}

private nonisolated struct FoldShape: Shape {
    func path(in rect: CGRect) -> Path { Path(NoteGeometry.fold(in: rect, yDown: true)) }
}

/// A patch of the window you can drag it by. The window has no title bar, so the glue strip stands in for one.
private struct WindowDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ view: NSView, context: Context) {}

    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

extension Color {
    /// A colour from 0xRRGGBB.
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}
