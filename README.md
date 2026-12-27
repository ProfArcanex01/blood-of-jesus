# Blood of Jesus

A local menu bar monitor for Apple Silicon Macs. It shows CPU activity, memory pressure and available startup storage. When a resource crosses a threshold, the panel suggests a next step. It never closes apps or changes your files.

[![Watch the Blood of Jesus trailer — a developer coding at midnight in the rain](docs/media/trailer.png)](https://raw.githubusercontent.com/ProfArcanex01/blood-of-jesus/main/docs/media/trailer.mp4)

**[Watch the 45-second Blood of Jesus anime trailer](https://raw.githubusercontent.com/ProfArcanex01/blood-of-jesus/main/docs/media/trailer.mp4)** · 1080p MP4 with sound · Simulated readings

[Watch the 19-second Blood of Jesus demo](https://github.com/ProfArcanex01/blood-of-jesus/raw/refs/heads/main/docs/media/demo.mp4) · Silent MP4

<p align="center">
  <img src="docs/media/panel.png" width="42%" alt="Blood of Jesus showing a simulated CPU warning at 96.25% with normal memory pressure and ample storage">
  <img src="docs/media/preview.png" width="55%" alt="Blood of Jesus Settings with a simulated storage alert and a suggestion to review large files">
</p>

The screenshots and walkthrough use simulated readings. The large status beside the drop changes with the most serious condition.

## Open the app

If you cloned the source, [build it first](#build-and-test). Double-click **dist/Blood of Jesus.app** or run this from the project directory.

```sh
open "dist/Blood of Jesus.app"
```

The first launch shows the panel. Click the red drop with the white cross in the menu bar to hide or show it. Drag the title bar to move it. The pin keeps it on all desktops and the stack keeps it above ordinary windows. The last position is constrained to the visible screen when the display layout changes. Select **Hide** or close the panel to keep monitoring in the background. **Quit** stops the process and its timers.

This is an ordinary floating window, with no WidgetKit extension. The bundle is signed ad hoc for local use and has no Developer ID or notarization. The ZIP contains the same app. If Gatekeeper blocks a transferred copy, build locally from the reviewed sources. Leave system protections enabled.

## Read the panel

The headline follows the highest current severity. Each row has its own status, measurement, usage bar and suggested action. Storage shows **available** percent while the bar fills with **used** space. An empty bar with an unavailable label is missing data. CPU needs two valid counter samples after opening or waking.

| Level | Whole-machine CPU | Storage available | Memory pressure |
|---|---|---|---|
| Blessed | Under 60% | Over 20% | Normal |
| Temptation | 60% to under 80% | Over 10% through 20% | Preview only |
| Spiritual Warfare | 80% to under 90% | Over 5% through 10% | Warning |
| Deliverance Required | 90% to under 95% | Over 2% through 5% | Critical |
| Blood of Jesus! | 95% or more | 2% or less | Critical for 60 seconds |

Use the CPU or memory chevron to inspect up to five accessible processes. CPU details include numbered cores. A process using one full core reads 100%, so a multithreaded process may exceed 100%. The overall CPU value always refers to the entire machine. Process CPU needs a second observation of the same process. Processes that disappear or deny inspection may be absent. These rankings show measured activity, not proof of the cause of an incident.

Memory used is an estimate of physical RAM. The app adds anonymous, wired and physical compressor pages, subtracts purgeable pages, then multiplies by the kernel page size. This differs from Activity Monitor’s accounting. Swap change is measured since the preceding valid sample. Neither high memory use nor swap alone triggers a warning. Process memory uses physical footprint, which cannot be summed to reconstruct total RAM.

Storage uses one statfs reading of /System/Volumes/Data. Available bytes use f_bavail. Used means total capacity minus available capacity, including space occupied elsewhere in the shared APFS container. This avoids double counting volumes. Decimal GB use 1,000,000,000 bytes. Finder can include reclaimable data in available space. Use the circular arrow to refresh now.

## Configure alerts

Open **Settings → Notifications**. Notifications, speech, quiet hours and login launch start off on a fresh profile. Humor and the three resource switches start on. Enable macOS notifications to request access. If access is denied, the panel continues to show warnings. **Notification Settings** opens System Settings. Focus, banner style, permissions and notification sound settings can affect what you see and hear.

* CPU and memory normally refresh every 3 seconds. Storage refreshes every 60 seconds, on wake and on demand. A memory-pressure event also requests a fresh pressure reading.
* CPU must stay at or above a boundary for 30 seconds. Each boundary has a separate timer. Warning memory pressure must last 15 seconds. Critical pressure and low disk space qualify immediately on a valid sample. The panel can change before a notification qualifies.
* Simultaneous alerts share one notification. A higher qualifying level can break through immediately. Reminders recheck the resource and wait at least 15 minutes per resource. A notified incident recovers once after 30 seconds below 75% CPU, 30 seconds of normal pressure, or a fresh reading above 12% free space.
* **Snooze** and local-time quiet hours mute notifications and speech. The start hour is included and the end hour is excluded. A recovery during a muted period clears the incident silently. The app never plays a backlog. Speech uses the installed system synthesizer and only reads the alert text.
* **Test alert** offers six simulated messages for each resource. Choose a level to preview without changing the machine or triggering a real incident. **Send test notification** respects delivery settings. Tests carry a Test label.
* **Settings → Thresholds** accepts positive whole numbers. CPU thresholds must rise and storage thresholds must fall. When a warning changes, the previous recovery gap follows unless you enter a different recovery value. CPU recovery must be lower than its warning, storage recovery higher. Select **Apply** or **Done** before switching tabs. Applying a change restarts the sampling baselines.
* Timers are evaluated on the next fresh sample. CPU and memory intervals have a 60-second maximum, storage 3,600 seconds, reminders and snooze 1,440 minutes. Other durations can be up to 86,400 seconds. Longer sample periods can delay warnings.
* Restore defaults on Thresholds resets numeric settings. Restore defaults on Notifications also resets switches, quiet hours and snooze. Login registration and system permission are independent.
* For **Open at login**, first put the app in its permanent location, preferably Applications, quit any other copy and open that copy. macOS may request approval in System Settings → General → Login Items. Disable the option before moving or removing the app.

Use Tab and Shift-Tab to navigate controls, Space to activate a focused button and Return for Done. Enable macOS Keyboard Navigation if Tab skips buttons. The panel has shortcuts for Settings (⌘,), Hide (⌘W) and Quit (⌘Q). Status text and symbols accompany color. The bars respect Reduce Motion.

## Build and test

The packaged app needs only macOS system frameworks. Building requires Apple Silicon, macOS 15 or later, Xcode command line tools with the macOS SDK, and Anomaly’s Blood 0.0.25. Only the system listed in [QA](docs/QA.md) was tested. Blood remains pre-alpha. The project pins its compiler in package.blood.

Use the [official installation guide](https://github.com/anomalyco/blood#get-started) if Blood is missing. Inspect the official installer before running it. The initial toolchain install needs internet access. Once the compiler and SDK are installed, the app and project have no online service dependency.

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
xcrun clang --version
./scripts/qa.sh
./build.sh
open "dist/Blood of Jesus.app"
```

Quit the installed build before replacing it. To stage another copy without touching dist, use `OUTPUT_DIR=build/repro ./build.sh`. The build script compiles a Blood static library and generated C header, links a native macOS host, renders all icon sizes, signs the bundle, verifies it and creates a ZIP. Use this script for the app. Plain `blood run` expects a standalone Blood entry point.

The [architecture notes](docs/ARCHITECTURE.md) describe the native boundary and the [QA report](docs/QA.md) includes instructions for measuring overhead and repeating the checks.

## Privacy and troubleshooting

The app runs as a standard user. No account, analytics, cloud processing, network client, administrator helper or Accessibility permission is required. It reads counters, process identifiers, start times and short process names. It does not read command-line arguments or file contents. Process information is held in memory only while the details are open and never enters notifications. Preferences and panel position use the local defaults domain `local.arcane.BloodOfJesus`. macOS manages delivered notification history separately.

* If the icon is hidden by a crowded menu bar, reopen the app from Finder to show the panel.
* For a missing alert, check the resource switch, system notification permission, Focus, snooze, quiet hours and the hold period. A previous alert may still be in cooldown.
* For missing process entries, compare with Activity Monitor. Some processes are inaccessible to a standard user. Waiting for another CPU sample is normal.
* An unavailable pressure value means the system pressure query failed or returned an unknown code. Memory warnings wait for a valid pressure reading. On a future macOS or Blood release, recheck the kernel interfaces and generated ABI before upgrading.
* To remove the app, turn off Open at login, quit, then move the app to Trash. Remove the ZIP and project separately if unwanted. To erase just this app’s preferences after quitting, run `defaults delete local.arcane.BloodOfJesus`. Manage remaining notification permissions and history in macOS. The shared compiler and local skill are independent of the application bundle.

## Contribute

Found a confusing reading or a better line for a warning? [Open an issue](https://github.com/ProfArcanex01/blood-of-jesus/issues) or read the [contribution guide](CONTRIBUTING.md) to send a pull request.

## License

[MIT](LICENSE)
