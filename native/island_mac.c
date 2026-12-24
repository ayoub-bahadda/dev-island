// Machine counters for Dev Island: CPU ticks and memory in use. Every function fills a caller-owned u64 buffer and returns how many values it
// wrote, or -1 when the kernel call fails.
#include <mach/mach.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/sysctl.h>

// out[0..4] = user, system, idle, nice ticks since boot.
int32_t island_cpu_ticks(uint64_t *out, size_t n) {
    if (!out || n < 4) return -1;
    host_cpu_load_info_data_t info;
    mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&info, &count) != KERN_SUCCESS) return -1;
    out[0] = info.cpu_ticks[CPU_STATE_USER];
    out[1] = info.cpu_ticks[CPU_STATE_SYSTEM];
    out[2] = info.cpu_ticks[CPU_STATE_IDLE];
    out[3] = info.cpu_ticks[CPU_STATE_NICE];
    return 4;
}

// out[0] = physical bytes, out[1] = bytes in use the way Activity Monitor counts it
// (app memory + wired + compressed).
int32_t island_mem(uint64_t *out, size_t n) {
    if (!out || n < 2) return -1;
    uint64_t total = 0;
    size_t len = sizeof(total);
    if (sysctlbyname("hw.memsize", &total, &len, NULL, 0) != 0) return -1;
    vm_statistics64_data_t vm;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count) != KERN_SUCCESS) return -1;
    vm_size_t page = 0;
    if (host_page_size(mach_host_self(), &page) != KERN_SUCCESS) return -1;
    uint64_t app = vm.internal_page_count > vm.purgeable_count ? vm.internal_page_count - vm.purgeable_count : 0;
    out[0] = total;
    out[1] = (app + vm.wire_count + vm.compressor_page_count) * (uint64_t)page;
    return 2;
}
