// External observation only. No app instrumentation, Apple Events or GUI scripting.
// Track the single process by PID + start, verify full-size window presence,
// and use a monotonic uptime clock that stops during sleep.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <mach/mach_time.h>
#import <libproc.h>
#import <unistd.h>
static int visible(pid_t pid) {
    NSArray *windows =
        CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
    int panels = 0;
    for (NSDictionary *w in windows)
        if ([w[(id)kCGWindowOwnerPID] intValue] == pid) {
            NSDictionary *r = w[(id)kCGWindowBounds];
            if ([r[@"Width"] intValue] > 300 && [r[@"Height"] intValue] > 300)
                panels += [r[@"Width"] intValue] == 440 && [r[@"Height"] intValue] < 650 ? 1 : 2;
        }
    return panels;
}
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 3)
            return 1;
        pid_t pid = atoi(argv[1]);
        int expected = atoi(argv[2]);
        mach_timebase_info_data_t scale;
        mach_timebase_info(&scale);
        struct rusage_info_v6 base = {0}, r = {0};
        uint64_t start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        puts("epoch_s,elapsed_s,visible,cpu_s,footprint_bytes,resident_bytes,energy_nj,idle_wakeups");
        for (int i = 0; i <= 60; i++)
            @autoreleasepool {
                uint64_t target = start + 10000000000ULL * i;
                for (;;) {
                    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
                    if (now >= target)
                        break;
                    usleep((useconds_t)MIN((target - now) / 1000 + 1, 999999));
                }
                if (proc_pid_rusage(pid, RUSAGE_INFO_V6, (rusage_info_t *)&r)) {
                    perror("proc_pid_rusage");
                    return 2;
                }
                if (!i)
                    base = r;
                if (base.ri_proc_start_abstime != r.ri_proc_start_abstime)
                    return 3;
                double elapsed = (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - start) / 1e9;
                double cpu = (r.ri_user_time + r.ri_system_time - base.ri_user_time - base.ri_system_time) *
                             ((double)scale.numer / scale.denom) / 1e9;
                int shown = visible(pid);
                printf("%.3f,%.6f,%d,%.8f,%llu,%llu,%llu,%llu\n", NSDate.date.timeIntervalSince1970, elapsed,
                       shown, cpu, r.ri_phys_footprint, r.ri_resident_size,
                       r.ri_energy_nj - base.ri_energy_nj, r.ri_pkg_idle_wkups - base.ri_pkg_idle_wkups);
                fflush(stdout);
                if (shown != expected) {
                    fprintf(stderr, "Panel visibility changed\n");
                    return 4;
                }
            }
    }
}
