## Install

1. Download `Moorings-__VERSION__.dmg`, open it, and drag Moorings to Applications.
2. Open Moorings. macOS blocks the first launch because this build isn't notarized yet:
   - macOS 15 or later: open System Settings › Privacy & Security, scroll down, and click **Open Anyway**.
   - macOS 13–14: right-click Moorings in Applications, choose **Open**, then **Open** again.
3. From the menu-bar icon, choose **Open Accessibility Settings…** and turn Moorings on.

After an update, Accessibility access has to be granted again: in System Settings › Privacy & Security › Accessibility, remove Moorings with **–**, then turn it back on.

To check the download, compare `shasum -a 256 Moorings-__VERSION__.dmg` with `Moorings-__VERSION__.dmg.sha256`.
