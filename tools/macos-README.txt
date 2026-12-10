To The Unknown for macOS
========================

1. Unzip ToTheUnknown-macos.zip and move "To The Unknown.app" into Applications.
2. The game is not notarised by Apple, so the first start needs one extra step:
   right-click (or Ctrl-click) the app, choose "Open", then "Open" again.
   On macOS 15 and newer: open it once, then System Settings > Privacy & Security,
   scroll down and press "Open Anyway".
   If macOS says the app "is damaged", run this once in Terminal:
       xattr -dr com.apple.quarantine "/Applications/To The Unknown.app"
3. After that it starts like any other app.

The game runs on Intel and Apple Silicon Macs (macOS 11 or newer on Apple Silicon,
10.13 or newer on Intel). Saved games and settings are kept in
~/Library/Application Support/to-the-unknown/

LICENSE.txt and the licenses folder name the authors of the art, sounds and fonts.
