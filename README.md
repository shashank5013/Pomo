# Pomo

Pomo is a small Pomodoro timer for the Mac menu bar. Start a focus session, take a break when it ends, and use the **Parking lot** to jot down thoughts while the timer keeps running. Pomo saves your tasks, settings, and focus history on your Mac.

## Install on your Mac

You’ll need an **Apple silicon Mac (M1 or later) running macOS Sonoma 14 or later**. The installer includes the app and needs no developer tools.

1. Download [Pomo 1.3.0 for Apple silicon](https://github.com/shashank5013/Pomo/releases/download/v1.3.0/Pomo-1.3.0-AppleSilicon.dmg) and double-click the downloaded disk image.
2. In the window that opens, drag **Pomo.app** onto the **Applications** shortcut.

   <img src="docs/screenshots/install.png" width="500" alt="Installation diagram showing the Pomo app icon being dragged to the Applications folder">

3. Open **Finder → Applications → Pomo**, then eject the Pomo disk image. Click the colored circle or leaf in the Mac menu bar whenever you want to see the timer.

The download is locally signed. If macOS asks for approval on first launch, review [Apple’s instructions for opening a downloaded app](https://support.apple.com/en-us/102445). You can also build the app from source below.

## Run your first session

| 1. Set your focus time | 2. Start and check in | 3. Take a break |
| --- | --- | --- |
| <img src="docs/screenshots/Focus.png" width="220" alt="Focus panel with the duration controls and Start focus button"> | <img src="docs/screenshots/Running.png" width="220" alt="Running focus timer with remaining time and pause controls"> | <img src="docs/screenshots/Break.png" width="220" alt="Mint-colored panel showing the break countdown"> |
| Choose your focus and break durations, then click **Start focus**. | The panel hides and the countdown moves to the menu bar. Click it to reopen the panel. | The panel returns when time is up. Click **Start break** when you’re ready. |

**Pause** holds the countdown. **Stop** saves the elapsed focus time. **⌘ Return** starts, pauses, or resumes the timer while the panel is open. To quit, right-click the menu bar icon and choose **Quit Pomo**.

### Capture a thought

Click **Parking lot**, type a task, and press **Return**. Click its title to edit notes, or check it off to mark it done. Click **Back to timer** to return to your session.

<img src="docs/screenshots/ParkingLot.png" width="300" alt="Parking lot with a text field for new tasks and a checklist beneath it">

## Build and run from source

Use an Apple silicon Mac with the Xcode Command Line Tools and a Swift 6 compiler. If you need the tools, run `xcode-select --install` and finish the installer first. For this private repository, sign in to GitHub with an account that has access before cloning.

```sh
git clone https://github.com/shashank5013/Pomo.git
cd Pomo
bash build.sh
open build/Pomo.app
```

The build compiles the Swift sources, runs the timer and task checks, renders preview images, runs the native window smoke test, and signs the app locally. Run it in a signed-in macOS desktop session so the window test can run.

| Command | Result |
| --- | --- |
| `bash verify.sh` | Runs the tests with coverage and writes the report to `build/Coverage/Report.txt`. |
| `bash package-dmg.sh` | After a build, creates and verifies the disk image and writes its SHA-256 checksum beside it. |
