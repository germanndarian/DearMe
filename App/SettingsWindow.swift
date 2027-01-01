import AppKit
import DearMeCore
import SwiftUI

/// The Settings window. Dear Me has no Dock icon, so it comes forward by itself when opened.
final class SettingsWindow {
    private let settings: AppSettings
    private let login: LoginItem
    private var window: NSWindow?

    init(settings: AppSettings, login: LoginItem) {
        self.settings = settings
        self.login = login
    }

    func show() {
        login.refresh()
        if window == nil {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Dear Me Settings"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: SettingsView(settings: settings, login: login))
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let login: LoginItem

    var body: some View {
        Form {
            Section("New notes") {
                LabeledContent("Colour") {
                    HStack(spacing: 6) {
                        ForEach(NoteColour.allCases, id: \.self) { colour in
                            Button { settings.colour = colour } label: {
                                Circle()
                                    .fill(Color(hex: colour.tint.paper))
                                    .overlay(Circle().strokeBorder(.black.opacity(0.2), lineWidth: 0.5))
                                    .frame(width: 18, height: 18)
                                    .padding(2.5)
                                    .overlay(Circle().strokeBorder(.primary, lineWidth: settings.colour == colour ? 1.5 : 0))
                            }
                            .buttonStyle(.plain)
                            .help(colour.name)
                            .accessibilityLabel(colour.name)
                            .accessibilityAddTraits(settings.colour == colour ? .isSelected : [])
                        }
                    }
                }
                Picker("Paper", selection: $settings.paper) {
                    ForEach(NotePaper.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Writing", selection: $settings.writing) {
                    ForEach(NoteWriting.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Use the look I picked last", isOn: $settings.followsLastChoice)
                Text(settings.followsLastChoice
                     ? "When you change a note's colour, paper or writing, new notes look like that too."
                     : "New notes always look as set here.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section("Shortcut") {
                Toggle("New note from any app", isOn: $settings.shortcutIsOn)
                LabeledContent("Keys") {
                    ShortcutField(label: "New note", shortcut: $settings.shortcut)
                        .disabled(!settings.shortcutIsOn)
                }
            }
            Section {
                Toggle("Open Dear Me at login", isOn: Binding(get: { login.isOn }, set: { login.set($0) }))
            } footer: {
                Text("Dear Me \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
    }
}
