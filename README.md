<p align="center">
  <img src="screenshots/banner.png" width="100%" alt="Dear Me: the app icon, a yellow sticky note on folder blue, with six sticky notes in different colours around it">
</p>

<h3 align="center">Leave a note right where the mess is.<br>It sits in the folder next to your files, and you can read it without opening it.</h3>

<p align="center">
  <a href="https://github.com/germanndarian/DearMe/releases/latest/download/DearMe.dmg"><img src="screenshots/button-download.png" height="68" alt="Download for macOS"></a>
  <a href="https://dariangermann.com/"><img src="screenshots/button-website.png" height="68" alt="Website"></a>
</p>

<p align="center"><sub>Free and open source&nbsp;&nbsp;·&nbsp;&nbsp;macOS 26 or later&nbsp;&nbsp;·&nbsp;&nbsp;Apple silicon and Intel&nbsp;&nbsp;·&nbsp;&nbsp;Never goes online</sub></p>

<br>

<img src="screenshots/1-finder.png" width="100%" alt="A Finder window with three sticky notes between the folders: a blue one saying Ask Lena for the stats slides, a pink one with a deadline and a checklist, and a yellow one saying Final versions only, drafts go in Old">

A folder can't tell you anything about itself. Which version is the final one? What can be deleted, and when? Dear Me is a small menu bar app that lets you stick a note into any folder, the way you would stick one on a real binder: "Final versions only. Drafts go in Old." "Delete after the tax return."

Each note is a real file whose icon is a drawing of the note. So Finder shows it in every view and on the Desktop, you can move, copy, rename and AirDrop it like any file, and the space bar shows it big.

## How you use it

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="screenshots/2-panel.png" alt="The Dear Me panel: a pad of seven blank notes in different colours, then every note grouped under Loose, Desktop, Downloads and Semester 3">
      <p><b>One panel for every note.</b> The menu bar icon opens a pad of blank notes and every note on your Mac, grouped by the folder it is in. Drag a colour into a Finder window, or click one to write first and place it later.</p>
    </td>
    <td width="50%" valign="top">
      <img src="screenshots/3-note.png" alt="An open note in a coral colour of its own with a deadline and a checklist of four items, two of them ticked and struck through">
      <p><b>A sticky window to write in.</b> Double-click a note in Finder and it opens right there. It saves as you type, and its icon in Finder redraws itself.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="screenshots/4-search.png" alt="The panel with lena typed into the search field, showing the one note that mentions Lena">
      <p><b>Search.</b> Finds a note by what it says or what it is called, wherever it is.</p>
    </td>
    <td width="50%" valign="top">
      <img src="screenshots/5-settings.png" alt="Settings: the colour, paper and writing of new notes, the shortcut for a new note, and open at login">
      <p><b>Make it yours.</b> Seven colours or one of your own, four papers, four kinds of writing, and checklists you can tick.</p>
    </td>
  </tr>
</table>

## What it does

- **Notes in folders.** Drag a blank note from the pad into any Finder window or onto the Desktop. It opens for typing where it lands.
- **Write first, place later.** Click a colour, press **New note**, or press ⌃⌥N in any app. The note waits under **Loose** until you drag it somewhere. When it goes into a folder, it is named after its first line.
- **Readable in Finder.** What you write is drawn onto the file's icon, in your colour, paper and writing. At Finder's usual icon size about five to seven words read well.
- **Everything in one place.** The panel lists every note by folder. Click a note to open it, click a folder's name to open the folder, and right-click a note to show it in Finder, recolour it, put it on the Desktop, move it or throw it away.
- **Checklists.** The checklist button turns lines into items. Return goes on with the list, and a click on a box ticks it and strikes the line through.
- **Plain files.** A note is a small `.dearme` file holding its text as JSON, so your notes are yours, with or without Dear Me. It goes to the Trash like any file, and comes back out of it.
- **Quiet.** No account, no sync, no window of its own, and it never goes online.

## Get Dear Me

1. [Download DearMe.dmg](https://github.com/germanndarian/DearMe/releases/latest/download/DearMe.dmg), open it and drag Dear Me to Applications.
2. Open Dear Me. It isn't notarized, so macOS stops it the first time: open System Settings, then **Privacy & Security**, and click **Open Anyway**.
3. Look for the small note in the menu bar.

The first time Dear Me lists notes in your Desktop, Documents or Downloads folder, macOS asks whether it may look in there. It only reads files that end in `.dearme`.

Dear Me runs on macOS 26 or later, natively on Apple silicon and Intel.

## Good to know

- **The drawn icon lives on the Mac.** It travels with copies, moves, AirDrop and zip files made in Finder. On disks that aren't Mac-formatted, in zip files opened on Windows, and on some cloud drives it can get lost. The note's text stays in the file, and Dear Me draws the icon again when you open the note.
- **A note weighs about 100 to 150 KB**, nearly all of it the icon.
- **Finding notes** uses Spotlight, plus a list of the notes Dear Me made or opened itself. A note you copy to a place Spotlight doesn't look in (some external disks) shows up in the panel once you have opened it.
- **Updates are manual.** Dear Me doesn't update itself: a new version is a new download from the [releases page](https://github.com/germanndarian/DearMe/releases).

## Build from source

Requires macOS 26 or later, Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
./build.sh            # build/Dear Me.app, for Apple silicon and Intel
./build.sh --dmg      # also build/DearMe.dmg, with its install window
./build.sh --install  # copy it to /Applications and open it
swift test --package-path Packages/DearMeKit
```

The app is ad-hoc signed, so a copy downloaded from elsewhere is stopped once by macOS, as above.

## How it works

- `Packages/DearMeKit` is the core, with tests: what a note is, how it is stored, drawn and found. `App/` is the menu bar icon, the panel, the note window and Settings on top of it.
- A note's icon is set in two steps. macOS sets it first, because that is what makes an open Finder window redraw. Then Dear Me writes the same picture into the file's resource fork again with five sizes only, because macOS stores far more than a note needs.
- A note is saved in place, never through a temporary file: replacing the file would drop the icon and any Finder tags.
- Dragging a note out of the panel is a file promise. Finder answers with the place it was dropped at, and Dear Me puts the note exactly there.

<details>
<summary><b>Trying it without touching real folders</b></summary>

<br>

Start `build/Dear Me.app/Contents/MacOS/Dear Me` with `DEARME_HOME=<folder>` and that folder stands in for your home folder: notes are only looked for in it, loose notes live in it, settings are kept apart and no shortcut is taken. Debug builds have more switches, for typing into a note, ticking a box and taking pictures of the windows; they are listed in `CLAUDE.md`.

</details>

## License

Dear Me is released under the [MIT License](LICENSE).
