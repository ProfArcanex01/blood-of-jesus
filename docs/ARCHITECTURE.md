# How the monitor works

Blood 0.0.25 is the application core. The macOS host uses the generated static-library ABI. There are no downloaded UI dependencies. The installed Blood UI guide describes standard app windows and a scene API. The app needs an [NSStatusItem](https://developer.apple.com/documentation/appkit/nsstatusitem), an accessory application, a floating NSPanel and native controls with accessibility support. The host uses a single AppKit event loop for these features. There is no web UI or WidgetKit extension.

## Blood sources

| Source | Responsibility |
|---|---|
| main.blood | Counter rollover, per-core percentages, weighted whole-system percentage, labels and bounded byte exports |
| policy.blood | Time and threshold defaults, validation, automatic margins, sample deadlines, RAM and disk calculations, process percentages, display levels, incident transitions, delivery and speech eligibility |
| messages.blood | Local humor pairs, factual advice, rotation by resource and level, and synthetic examples |
| presentation.blood | Numerical formatting, missing data, RAM, swap deltas and storage facts |
| main_tests.blood and policy_tests.blood | Deterministic tests with injected counters, clock and delivery inputs |

The UI calls the exported functions on the main queue. Every C array passed to a Blood slice includes its length. The generated header is rebuilt with the library. Output buffers are zero-initialized, bounded and larger than the longest local string. No pointer survives a call. Blood's native ABI reports a trap through blood_last_trap_code. Failed CPU, disk and alert evaluations are treated as unavailable. scripts/abi.c checks the exported library separately.

## Native boundary

* **native/App.m** owns the AppKit lifecycle, status item, window placement and visibility, one-shot timers, workspace sleep and display events, pressure-event source, notification transport and AVSpeechSynthesizer. A single timer targets the earlier of the two Blood deadlines. The clock uses uptime milliseconds. Wake clears consecutive readings, re-reads the data volume and restarts CPU warm-up. Closing the panel releases the process snapshot and skips subsequent panel rendering. Quit invalidates the timer, cancels the dispatch source and stops speech.
* **native/Sensors.h** obtains Mach processor and VM data, sysctl pressure and swap, NSProcessInfo capacity and data-volume statfs counters. VM arrays and Mach host rights are released after sampling. Pressure notifications cause a re-read of kern.memorystatus_vm_pressure_level. A coalesced dispatch bitmask is never interpreted as a severity. That sysctl is platform-dependent. An unknown or missing value displays Unavailable.
* The same adapter queries libproc only for an expanded, visible row. It enumerates PIDs, reads resource usage, matches PID and start time, and keeps one prior CPU snapshot. Mach absolute ticks are used for both the process CPU numerator and the elapsed denominator. It displays at most five ranks and discards inaccessible entries. It does not examine arguments or files. The PID buffer is capped at 1 MiB. The per-core buffer supports 256 cores. The fixed-size detail panel is arranged for this 16-core Mac and may clip additional lines on larger machines.
* **native/Views.h** provides AppKit controls and usage bars. The native panel uses dynamic label colors, icons and words. Meter width transitions are suppressed for Reduce Motion.
* **native/Settings.h** maps native controls to UserDefaults and the Blood configuration. The host requests [notification permission](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications) when the owner enables alerts, opens system notification settings, and delegates optional login registration to [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice). The host defers notification delivery, presentation and speech availability to macOS. The deep link and login approval behavior can change with OS releases.
* **native/Drop.h** draws the vector status symbol. **native/icon.m** renders the same symbol for the iconset at build time. Info.plist makes the bundle a menu bar agent.
* **scripts/measure.m** is a standalone QA observer. It is excluded from the app and samples only the specified process. It checks the owner PID and dimensions of on-screen windows. No screenshots, window titles or process names are saved.

## State and units

Resources are indexed CPU, memory and disk. The native layer allocates three seven-word state arrays. Only the Blood policy advances incident timers and determines which alert qualifies. The host substitutes Warming up when no previous CPU tick exists. Missing input clears continuous-duration timers but preserves the last notified incident. Resetting a baseline never sends recovery.

| Array | Positions | Meaning |
|---|---|---|
| State | 0–3 | Start of warning, critical or severe holds and recovery. Memory uses the first two slots for warning and sustained critical. |
| State | 4–6 | Last notified level, last notification uptime and current display level |
| Rules | 0–6 | CPU thresholds in ascending order, recovery boundary, hold and recovery seconds |
| Rules | 7–9 | Memory warning, severe and recovery seconds |
| Rules | 10–14 | Storage thresholds in descending order and recovery boundary |
| Rules | 15–18 | CPU and memory period, storage period, reminder minutes and snooze minutes |

Percentage calculations use hundredths of a percent. CPU floors to the nearest hundredth and storage rounds upward so boundaries are inclusive on the intended side. The value 10001 is invalid. Pressure codes 1, 2 and 4 mean normal, warning and critical. RAM and swap measurements are in bytes. The native clock begins above zero because zero marks an inactive timer.

Alert selectors use the current reading on each call. No background queue of deferred incidents exists. The policy counts an eligible submission as notified. A subsequent OS delivery failure or Focus suppression can still prevent presentation. Incidents and rotation counters are kept in memory and restart on launch. A restart can therefore alert again about a continuing condition. Preferences alone persist. Tests have separate rotation counters and never call the incident transition function.
