# Dear Me

Sticky notes that live in Finder folders. A note is a real file (`Title.dearme`) whose icon is a drawing
of the note, so it shows in every Finder view and on the Desktop without Dear Me drawing over Finder.
A menu bar app for macOS 26 and later, free and open source, never in the App Store (no sandbox).

## Layout

- `Packages/DearMeKit` holds `DearMeCore`: what a note is and how it is stored, drawn and found. No windows in here,
  and everything in it has tests.
  - `Note.swift`: the note and its colours (seven named ones, or one of the user's own), papers and kinds of
    writing. It reads leniently, so a note from a newer version still opens.
  - `NoteGeometry.swift`: the note's shape. The icon and the window both draw from it, so they match.
  - `NoteRenderer.swift` and `NoteText.swift`: draw a note as a picture and as an icns file, and style its text.
  - `Checklist.swift`: checklist items are lines that start with ☐ or ☑, so a note stays plain text.
  - `NoteFile.swift`: reads, writes, moves and trashes a note's file and puts its picture on the file's icon.
  - `IconFork.swift`: writes the icon into the file's resource fork by hand.
  - `Places.swift`: the folders Dear Me works with. `Places.contained(in:)` puts all of them inside one folder,
    for tests and try-outs.
  - `NoteGroups.swift` and `NoteFinder.swift`: sorting found notes into their folders, search, walking a folder,
    and the list of notes Dear Me knows itself.
- `App/` is the app on top of that:
  - `Main`, `AppDelegate`: startup. `NoteActions` is the one place that does things to notes (new, open, drop,
    move, trash, recolour); the panel, the menus, the shortcut and the note windows all go through it.
  - `NoteLibrary`: every note there is, from three sources: Spotlight, the notes Dear Me made or opened itself
    (`notes.json`, because Spotlight doesn't look everywhere), and the loose notes in Dear Me's own folder.
  - `StatusController`, `Panel`, `PopupWindow`, `DragTile`: the menu bar icon and its panel. A tile is dragged
    out as a file promise; Finder answers with the place, and `NoteActions` puts the note exactly there.
  - `NoteWindow`, `NoteView`, `NoteEditor`, `NoteModel`: the sticky window a note opens in. The editor is a real
    `NSTextView`, so a click on a box can tick it.
  - `SettingsWindow`, `AppSettings`, `HotKeys`, `Shortcut`, `LoginItem`: Settings, the shortcut for a new note
    and open at login. `PopupWindow`, `HotKeys`, `Shortcut` and `LoginItem` are the same code Bellboy uses.
- `App/Info.plist` is written by XcodeGen from `project.yml`. Change `project.yml`, not the plist.
- Loose notes (written, not placed in a folder yet) and `notes.json` live in
  `~/Library/Application Support/Dear Me/`.

## Rules that came from testing

- **A note is saved in place, never replaced.** A "safe save" (temp file, then rename) drops the icon and
  Finder tags. `NoteFile.write` writes over the same file and then cuts it to length, so it is never empty on the way.
- **The icon is set in two steps, and both are needed.** `NSWorkspace.setIcon` first, because it is the only
  way found that makes an open Finder window redraw. Then `IconFork.set` writes the same picture again with
  five sizes only, because macOS stores a full set with the large ones twice (about 250 KB a note).
- **The icon's pictures go in the Retina slots** (`ic11` to `ic14`, plus `ic07`). In the 1x slots a Retina
  screen ignored the large ones and blew up the 128 pixel picture, so the writing was blurry.
- **The file type is plain data, not text or JSON**, so Quick Look shows the icon, which is the note.
- **The icon is drawn again after every save** and when a note is opened without one.
- **A click on a note in the panel opens it.** "Show in Finder" is in the right-click menu: a single click that
  jumped to Finder would make a double-click impossible.
- **A loose note still called "Note" is named after its first line** when it goes into a folder.
- **Never try the app on real folders.** Run it with `DEARME_HOME` (below). Without it, the app asks Spotlight
  about the whole Mac, takes the global shortcut and writes to the real Application Support folder.
- No Claude attribution anywhere: not in commits, pull requests, releases, the README or the code.
- Plans, designs and notes about the project don't go in this repo. Only code, `CLAUDE.md`, the README and
  `screenshots/`.

## Git

- Commit as `dariangermann`. Subject in the imperative, a short body, no trailers.
- Work goes through pull requests. Never merge one without Darian's okay.

## Releasing

- Raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, run `./build.sh --dmg`, and publish a
  GitHub release tagged `v<version>` with `build/DearMe.dmg`. The README's Download button follows `latest`.
- Releases are ad-hoc signed and not notarized (no paid Apple account). There is no updater yet.
- `"Dear Me" --art .` from a debug build redraws the app icon (`App/Assets.xcassets`), the disk image's
  background (`Tools/DiskImage/`) and the README's banner, buttons and icon (`screenshots/`). The README's other
  pictures are `--snapshots` output and one real Finder screenshot of `--samples` notes.
- Publishing needs Darian's go-ahead.

## Build and test

```bash
xcodegen generate
xcodebuild -project DearMe.xcodeproj -scheme DearMe -configuration Debug -derivedDataPath build build
swift test --package-path Packages/DearMeKit
```

The app is `build/Build/Products/Debug/Dear Me.app`. Run `xcodegen generate` again after adding or
removing a file in `App/`.

## Looking at it without clicking

Debug builds only. Two commands, which write files and quit:

- `"Dear Me" --snapshots <folder>`: pictures of the icons, the note window, the panel and Settings, with
  made-up notes. Nothing appears on the screen.
- `"Dear Me" --samples <folder>`: a few made-up folders and notes with their icons, to try Finder and the
  panel on.

And switches for the running app, all environment variables:

- `DEARME_HOME=<folder>`: the folder stands in for the home folder. Notes are only looked for in it, loose
  notes and `notes.json` live in it, settings are kept apart, and no shortcut is taken.
- `DEARME_SPOTLIGHT=1`: with `DEARME_HOME`, finds notes by asking Spotlight about that folder, as the real app
  asks it about the whole Mac, instead of walking through the folder.
- `DEARME_PANEL=1`: opens the panel at the start and keeps it open.
- `DEARME_DO=<steps>`: runs steps one second apart, separated by `;`. `new:<colour>` (a click on the pad),
  `drop:<colour>:<folder>` (a pad note dropped into that folder), `move:<title>:<folder>` (a note dragged out
  of the panel), `desktop:<title>`, `colour:<title>:<colour>`, `trash:<title>`, `settings`, `quit`.
- `DEARME_TYPE=<text>`: types the text at the end of every note that opens, through the window's own text
  view. `\n` presses Return.
- `DEARME_TICK=<n>`: presses the mouse on the nth checklist box of every note that opens.
- `DEARME_SNAPSHOT=<folder>`: saves a picture of every note window two seconds after it opens, and with
  `DEARME_PANEL` a real picture of the panel, glass included.

```bash
H="$PWD/build/home"
"build/Build/Products/Debug/Dear Me.app/Contents/MacOS/Dear Me" --samples "$H/Documents"
DEARME_HOME="$H" DEARME_PANEL=1 DEARME_SNAPSHOT="$PWD/build/live" DEARME_DO="new:orange;drop:pink:$H/Documents/Flat" \
  "build/Build/Products/Debug/Dear Me.app/Contents/MacOS/Dear Me"
```

Start the binary itself for these, not `open`: started through `open`, the panel's picture came out blank.
`trash:` puts the note in the user's real Trash, so use it on one made-up note at most.

What these switches don't reach, and only a hand on the mouse can check: dragging a tile out of the panel
into a real Finder window, the colour window, the shortcut recorder, the global shortcut and open at login.
