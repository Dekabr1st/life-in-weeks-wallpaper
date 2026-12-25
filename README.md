# Weeks — Life in Weeks wallpaper for Mac

**[По-русски](README.ru.md)** · [Privacy and permissions](PRIVACY.md) · [Build from source](#build-from-source) · [Release notes](CHANGELOG.md)

How much of your year is already behind you? **Weeks** turns your Mac desktop into a calendar you can mark by hand. Give every square a day, a week, a month or a year. Add your own photos and a line you want to see every morning.

![Life in Weeks desktop wallpaper with a teal grid, a typographic poster and a car on an ivory background](docs/life-in-weeks-wallpaper.png)

*Made in Weeks with example progress. The age is a custom caption. The app never asks for a birthday.*

**macOS 14+ · Apple silicon and Intel · English and Russian · Free and open source · Works offline**

## Design your own motivational wallpaper

If you keep putting off a project, put the next step where you’ll see it when you close a window. A photo of the place you want to visit, a 12-week grid and “Write one page before lunch” can make it easier to start. Weeks is a visual cue to help you tackle procrastination. It never interrupts you with a reminder.

The wallpaper is fully customizable. Start from a blank background, choose colors for empty and marked cells, then arrange your own photos and text around the grid. Change fonts, rotate images, layer objects and leave space for desktop icons. Recreate the collage above or keep just a tiny calendar in the corner.

## Choose what one square means

| What you want to see | How to set it up |
| --- | --- |
| A year progress wallpaper | Choose days, set 365 squares (366 in a leap year) and enter how many days have passed. |
| A 12-week project | Give each week a square and add a concrete milestone like “Send the first draft”. Mark a square at your weekly review. |
| A 30-day habit tracker | Set 30 days. Click only the days you practiced. Skip the catch-up suggestion to keep missed days visible. |
| Exam preparation | Set the number of study days until the exam. Add the date as a caption. Empty squares show how much time is left when you mark elapsed days. |
| A five-year plan | Choose 60 months. Put a photo of your goal beside the grid and update the caption each month. |
| A minimalist memento mori wallpaper | Choose years and set your own horizon. Mark completed years and leave the rest empty. |
| A Life in Months calendar | Set 960 months for an 80-year view. Drag the grid between your photos. |
| A Life in Weeks calendar | Set your own time horizon. About 4,174 squares represent 80 years. |

Each unit keeps its own goal, marks and calendar baseline. Switch from a long-term calendar to a 30-day challenge and back without losing your place. The wallpaper layout is shared across units.

## Install on macOS

1. Open **Releases** on the repository page. Download **Weeks-1.12-macOS.zip** from the release assets. The automatically generated source archive contains code only.
2. Quit any running copy with **Quit**. Unzip the download, move **Недели.app** to Applications, then open it.
3. The Mac build has a local signature and no Apple notarization. If macOS cannot verify the developer, read [Apple’s guidance](https://support.apple.com/en-us/102445). Only proceed if you trust the source. Stop if macOS reports malware or a damaged file.

You can also [build it yourself](#build-from-source). Windows 10/11 x64 is a preview in [Windows](Windows). Desktop testing is pending. This release offers the Mac download only.

## Your first wallpaper

The globe menu at the bottom of the Mac window switches between **Auto**, **English** and **Русский**. Auto uses Russian for a Russian system language and English otherwise. Your choice is saved locally. Changing language keeps your captions, progress and layout intact.

1. Choose **Days**, **Weeks**, **Months** or **Years**. Enter a goal of 1–10,000 in **Goal** and click **Update**.
2. Enter the number of completed periods in **Elapsed**, choose the date it applies to and click **Set baseline**. Ten elapsed days and seven filled squares? **Mark another 3** fills the gap in one click. You can also mark individual squares.
3. Open **Customize**. Drag the grid, a photo or a caption to move it. Drag a corner to resize it. You can also use the sliders. Use ⌘Z and ⇧⌘Z to undo and redo edits.
4. Save with **Save**, choose the primary display or all displays and click **Set wallpaper**. Once enabled, changes update the wallpaper. Closing the window keeps the app in the menu bar. Click the grid icon to reopen it.

![Mac wallpaper editor showing four corner handles and the width and height sliders](docs/editor.png)

### Does the calendar fill itself in?

Weeks suggests marks at local midnight, on Mondays, on the first of each month or on January 1. You decide when to fill them. If you mark a cell before setting a baseline, the app uses that day's marked total. The calendar stops suggesting marks once you reach the goal.

### What can the app access?

Weeks needs no account or internet connection. It opens images you pick, stores the layout locally and asks macOS to set a generated PNG as wallpaper. There are no in-app ads, analytics or update checks. It does not request Full Disk Access, Accessibility control or Screen Recording. [See the relevant source files and data locations](PRIVACY.md).

### How do I get my previous wallpaper back?

Quit Weeks with **Quit** and choose your preferred background in System Settings → Wallpaper. Quitting alone leaves the current wallpaper in place.

## Build from source

On a Mac with Xcode Command Line Tools and Python 3, run these commands from the repository root.

```sh
Tests/test.command
macOS/build.command
```

The output is `build/Weeks-macOS.zip`. The [build script](macOS/build.command) compiles both architectures locally. [Tests and packaging](docs/Testing.md) · [Example CI workflow](docs/checks.yml.example)

## License

The code is available under the [MIT License](LICENSE). The example artwork is shown for illustration. The code license does not grant rights to the third-party artwork or marks visible in the example.
