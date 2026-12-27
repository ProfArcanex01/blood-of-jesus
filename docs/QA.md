# Checking a build

Run these commands on Apple Silicon with the pinned Blood toolchain.

```sh
./scripts/qa.sh
./build.sh
./scripts/qa.sh
open "dist/Blood of Jesus.app"
```

The first run exercises the core independently of the application. After packaging, the same script also verifies the bundle signature, architecture and icon. The suite runs the Blood tests in release mode and under AddressSanitizer, then checks the generated C ABI. The preview check exercises all three resources across five levels and recovery without changing the active incident.

## Verify live readings

1. Confirm CPU warms up, then compare whole-machine busy with 100 minus Idle in Activity Monitor. Record the timestamps and use several intervals because the refresh windows may differ.
2. Compare pressure and swap with the Memory tab. The panel estimates used RAM from anonymous, wired, compressor and purgeable pages. Its estimate may differ from Activity Monitor.
3. Refresh storage and compare with the container total and free space from `diskutil info /System/Volumes/Data`. Do not add multiple APFS volume capacities.
4. Open each detail list, then close it. Check that a process using multiple cores can exceed 100% and that names stay out of alerts.
5. Test notification previews, quiet hours, denial and recovery without using real resource exhaustion. Close the panel and reopen from the status item. Check Quit actually stops the process.
6. Check display changes, sleep and wake on a machine where interruption is acceptable. Do not change someone else’s notification or login settings.

## Measure idle overhead

Run one copy from dist. Close Settings and collapse the detail lists. Use one command at a time with the panel in the indicated state. Each run takes ten awake minutes. The script rejects a change of window state or process identity. Choose a new output path when repeating a run.

```sh
./scripts/measure.sh visible build/visible.csv
# Select Hide and leave the app running.
./scripts/measure.sh hidden build/hidden.csv
```

The observer samples proc_pid_rusage version 6 every ten seconds. It checks window dimensions without saving window titles or screenshots. CPU percent is relative to one logical core. Physical footprint is charged memory. Resident memory can include shared pages. Attributed energy is calculated from the process energy counter. It is distinct from battery drain, whole-machine power and Activity Monitor’s Energy Impact score.

Report aggregate results and note any unusual background activity, open detail views or notifications. Compare first and last minute means before diagnosing growth. Keep raw timestamped recordings local.
