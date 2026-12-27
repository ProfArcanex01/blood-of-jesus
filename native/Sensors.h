// macOS adapters only. Blood consumes raw counters, pressure codes and byte totals.
typedef struct {
    uint32_t old[1024];
    unsigned count;
    U cores[256], total, used, swap, previousSwap, freeBytes, capacity;
    U value[3];
    BOOL warming, hasSwap, hadSwap, hasRAM;
} Snapshot;

static void readCPU(Snapshot *s) {
    natural_t count = 0;
    processor_info_array_t p = NULL;
    mach_msg_type_number_t n = 0;
    s->value[0] = 10001;
    s->warming = NO;
    mach_port_t host = mach_host_self();
    kern_return_t ok = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &p, &n);
    mach_port_deallocate(mach_task_self(), host);
    if (ok != KERN_SUCCESS) {
        s->count = 0;
        return;
    }
    if (count > 0 && count <= 256 && n == count * CPU_STATE_MAX) {
        s->warming = count != s->count;
        if (!s->warming) {
            s->value[0] = boj_cpu((const uint32_t *)p, n, s->old, n, s->cores, count);
            if (blood_last_trap_code())
                s->value[0] = 10001;
        }
        memcpy(s->old, p, n * sizeof(*p));
        s->count = count;
    } else
        s->count = 0;
    vm_deallocate(mach_task_self(), (vm_address_t)p, n * sizeof(*p));
}
static void readMemory(Snapshot *s) {
    int pressure = 0;
    s->value[1] = kernel("kern.memorystatus_vm_pressure_level", &pressure, sizeof pressure) ? pressure : 0;
    vm_statistics64_data_t vm = {0};
    mach_msg_type_number_t n = HOST_VM_INFO64_COUNT;
    mach_port_t host = mach_host_self();
    BOOL success = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&vm, &n) == KERN_SUCCESS;
    mach_port_deallocate(mach_task_self(), host);
    s->total = NSProcessInfo.processInfo.physicalMemory;
    s->used = boj_used(s->total, vm_kernel_page_size, vm.internal_page_count, vm.wire_count,
                       vm.compressor_page_count, vm.purgeable_count);
    s->hasRAM = success && s->used != UINT64_MAX && s->total && !blood_last_trap_code();
    struct xsw_usage swap = {0};
    s->previousSwap = s->swap;
    s->hadSwap = s->hasSwap;
    s->hasSwap = kernel("vm.swapusage", &swap, sizeof swap);
    s->swap = swap.xsu_used;
}
static void readDisk(Snapshot *s) {
    struct statfs fs = {0};
    s->value[2] = 10001;
    if (statfs("/System/Volumes/Data", &fs))
        return;
    s->capacity = fs.f_blocks * fs.f_bsize;
    s->freeBytes = fs.f_bavail * fs.f_bsize;
    s->value[2] = boj_space(s->capacity, s->freeBytes);
    if (blood_last_trap_code())
        s->value[2] = 10001;
}

// No argv, file paths or command lines. Match PID and process start before
// attributing CPU deltas. Only retain a single interval of counters.
@interface Leaders : NSObject
@property NSDictionary *previous;
@property U stamp;
@end
@implementation Leaders
- (NSString *)list:(int)kind {
    U t = mach_absolute_time();
    int bytes = proc_listpids(PROC_ALL_PIDS, 0, NULL, 0);
    if (bytes <= 0)
        return @"Process readings unavailable.";
    int size = MIN(bytes + 4096, 1024 * 1024);
    NSMutableData *data = [NSMutableData dataWithLength:size];
    pid_t *pids = data.mutableBytes;
    int total = proc_listpids(PROC_ALL_PIDS, 0, pids, size);
    NSMutableDictionary *next = [NSMutableDictionary dictionary];
    NSMutableArray *top = [NSMutableArray array];
    for (int i = 0; i < total / (int)sizeof(pid_t); i++) {
        pid_t pid = pids[i];
        if (pid <= 0)
            continue;
        struct rusage_info_v4 info = {0};
        if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&info))
            continue;
        U value = info.ri_phys_footprint;
        if (!kind) {
            NSString *key = F(@"%d-%llu", pid, info.ri_proc_start_abstime);
            U cpu = info.ri_user_time + info.ri_system_time;
            next[key] = @(cpu);
            NSNumber *old = _previous[key];
            if (!old || cpu < old.unsignedLongLongValue)
                continue;
            // Both intervals use Mach absolute ticks. Their conversion factors cancel.
            value = boj_load(cpu - old.unsignedLongLongValue, t - _stamp);
            if (value == UINT64_MAX)
                continue;
        }
        if (top.count == 5 && [top.lastObject[0] unsignedLongLongValue] >= value)
            continue;
        char name[256] = {0};
        if (proc_name(pid, name, sizeof name) <= 0)
            continue;
        NSString *title = [NSString stringWithUTF8String:name];
        if (!title.length)
            continue;
        if (title.length > 31)
            title = [title
                substringWithRange:[title rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 30)]];
        [top addObject:@[ @(value), title ]];
        [top sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
            return [b[0] compare:a[0]];
        }];
        if (top.count > 5)
            [top removeLastObject];
    }
    _previous = next;
    _stamp = t;
    NSMutableArray *rows = [NSMutableArray array];
    for (NSArray *r in top)
        [rows addObject:F(@"%@   %.1f %@", r[1], [r[0] doubleValue] / (kind ? 1048576. : 10.),
                          kind ? @"MiB" : @"%")];
    return rows.count ? [rows componentsJoinedByString:@"\n"]
                      : (kind ? @"No accessible processes." : @"Waiting for matching CPU samples…");
}
@end
