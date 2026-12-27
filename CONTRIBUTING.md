# Contributing to Blood of Jesus

Bug reports, reproducible measurements, accessibility improvements and new message pairs are welcome. Start with a small change that you can test. For a larger feature, open an issue first to discuss the behavior and privacy implications.

## Get started

Fork the repository and clone your fork. Install the pinned Blood toolchain and Apple command line tools as described in the [README](README.md#build-and-test). Run the checks from the repository root.

```sh
git switch -c improve-panel
./scripts/qa.sh
./build.sh
open "dist/Blood of Jesus.app"
```

The shortest loop for changing a rule is `blood test`. Use `./scripts/qa.sh` before opening a pull request. The app build needs an Apple Silicon Mac. If you can only test part of a change, tell reviewers what you ran and what remains.

## Where changes belong

* Put monitoring rules, calculations, timing and incident state in Blood. Use simulated readings and explicit timestamps in tests. Cover values just below, at and above a threshold.
* Keep platform calls and AppKit controls in native. Document changes to the C boundary in [the architecture notes](docs/ARCHITECTURE.md). Do not edit the generated header.
* For a new line in messages.blood, write a pair of short, warm alternatives. Keep the action useful with humor turned off. Avoid blaming a process or implying a repair.
* For interface changes, check both appearances, text contrast, keyboard focus, VoiceOver labels and Reduce Motion. Try the panel collapsed, expanded and hidden.
* Preserve offline operation. Never add account requirements, telemetry, file inspection or automatic cleanup. Keep process names out of alerts, speech, logs and persisted state.

## Submit a change

Use a descriptive title and explain how to reproduce the original problem. Include the test commands you ran, the compiler version and any behavior changes. For performance work, summarize measurements using the [QA procedure](docs/QA.md). Avoid posting raw process lists, personal file paths or unredacted screenshots. Never stress a real machine to test an alarm.

Keep generated builds, developer credentials and machine-specific traces out of Git. Submit a pull request against main.
