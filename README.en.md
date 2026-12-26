[Русский](README.md) · **English**

<div align="center">
  <img src="assets/icon.png" width="136" alt="A white kitten peeking over a blue tray">
  <h1>notchk1la</h1>
  <p><strong>A file shelf and clipboard history at your MacBook notch</strong></p>
  <p>macOS · Rust · AppKit · EN / RU · MIT</p>
  <img src="assets/demo.gif" width="576" alt="Files arriving on the shelf and text appearing in Clips">
  <p><a href="#install">Install</a> · <a href="#usage">Usage</a> · <a href="#privacy">Privacy</a></p>
</div>

Drag files from different Finder folders to the top of your screen. Open a chat and drag them out of the shelf. Need a link you copied earlier? Switch to **Clips**.

## Install

**[Download the Apple Silicon DMG](https://github.com/K1la0000/notchk1la/releases/download/v0.2.1/notchk1la-0.2.1-arm64.dmg)** · [Release notes and SHA-256](https://github.com/K1la0000/notchk1la/releases/tag/v0.2.1)

Open the disk image, drag the app into Applications and launch it there. The build targets macOS 13 or later and was tested on macOS 27. The app is ad hoc signed and has not been notarized by Apple. macOS may block the first launch. You can also build from source.

The interface follows your preferred language on first launch. Use the tray icon in the menu bar to switch between English and Russian.

## Usage

| Action | Result |
| --- | --- |
| Hover over the notch | Open the Files and Clips panel |
| Drop a file | Keep a reference to the original |
| Hover over a card | Read the full filename or scroll through the text |
| Click a card | Copy it and send ⌘V if an editable field is detected |
| Click × or the trash icon | Remove one entry or clear the tab. Original files stay on disk |

Each tab holds up to 50 entries. Scrolling starts at 11 cards. If you move an original file, add it again.

## Privacy

History stays in memory until you quit. The app reads the current clipboard on launch and does not upload history. Blank text and entries over 64 KiB in UTF-8 are skipped.

History stays active while the app runs. Some apps mark sensitive items, but the filter cannot identify every password.

Click to paste uses **Accessibility** permission. Choose **Set up click to paste…** in the menu bar. The guide shows you where to enable access and detects when it is granted. You can leave access off and paste manually with ⌘V. File attachments depend on the receiving app.

## Build and test

Install [Rust and Cargo](https://rustup.rs/) and Apple Command Line Tools with the macOS 26 SDK or newer. To install the tools, run `xcode-select --install`.

```sh
git clone https://github.com/K1la0000/notchk1la.git
cd notchk1la
./build.sh
open notchk1la.app
```

Run `cargo test` for the Rust history logic and `bash smoke.sh` for the AppKit tests. The latter requires Python 3 and a graphical macOS session. It uses a separate pasteboard. Run `./package.sh` to build a DMG and checksum in `dist/`.

[History](src/main.rs) · [Native UI](panel.m) · [File icons](Preview.h) · [App icon](assets/icon.svg)

[MIT License](LICENSE) · © 2026 K1la0000
