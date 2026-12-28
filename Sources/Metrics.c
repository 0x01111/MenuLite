#include "Metrics.h"
#include <mach/mach.h>
#include <sys/sysctl.h>
#include <net/if.h>
#include <net/if_types.h>
#include <net/route.h>
#include <stdlib.h>

Metrics readMetrics(void) {
    Metrics m = {0};
    mach_port_t host = mach_host_self();
    host_cpu_load_info_data_t c;
    mach_msg_type_number_t n = HOST_CPU_LOAD_INFO_COUNT;
    if (host_statistics(host, HOST_CPU_LOAD_INFO, (host_info_t)&c, &n) == KERN_SUCCESS) {
        m.cpuOK = 1;
        m.user = c.cpu_ticks[CPU_STATE_USER];
        m.system = c.cpu_ticks[CPU_STATE_SYSTEM];
        m.nice = c.cpu_ticks[CPU_STATE_NICE];
        m.idle = c.cpu_ticks[CPU_STATE_IDLE];
    }
    vm_statistics64_data_t v;
    n = HOST_VM_INFO64_COUNT;
    size_t size = sizeof(m.total);
    if (host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&v, &n) == KERN_SUCCESS &&
        sysctlbyname("hw.memsize", &m.total, &size, NULL, 0) == 0) {
        m.vmOK = 1;
        m.active = (uint64_t)v.active_count * vm_page_size;
        m.wired = (uint64_t)v.wire_count * vm_page_size;
        m.compressed = (uint64_t)v.compressor_page_count * vm_page_size;
    }
    struct xsw_usage swap;
    size = sizeof(swap);
    if (sysctlbyname("vm.swapusage", &swap, &size, NULL, 0) == 0 && size == sizeof(swap)) {
        m.swapOK = 1;
        m.swapUsed = swap.xsu_used;
        m.swapTotal = swap.xsu_total;
    }
    mach_port_deallocate(mach_task_self(), host);
    return m;
}

// Use 64-bit counters and count en interfaces only to avoid adding VPN tunnels twice.
int readLinks(void *context, LinkCallback emit) {
    int mib[] = {CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0};
    size_t length = 0;
    if (sysctl(mib, 6, NULL, &length, NULL, 0) != 0) return 0;
    char *data = malloc(length);
    if (!data) return 0;
    if (sysctl(mib, 6, data, &length, NULL, 0) != 0) { free(data); return 0; }
    for (size_t i = 0; i + sizeof(struct if_msghdr) <= length;) {
        struct if_msghdr2 *msg = (struct if_msghdr2 *)(data+i);
        size_t len = msg->ifm_msglen;
        if (!len || len > length-i) break;
        if (len >= sizeof(*msg) && msg->ifm_type == RTM_IFINFO2 && (msg->ifm_flags & IFF_UP)) {
            char name[IFNAMSIZ];
            if (if_indextoname(msg->ifm_index, name) && name[0]=='e' && name[1]=='n')
                emit(context, msg->ifm_index, msg->ifm_data.ifi_ibytes, msg->ifm_data.ifi_obytes);
        }
        i += len;
    }
    free(data);
    return 1;
}

#include <IOKit/IOCFPlugIn.h>
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>

static DriveHealth queryController(io_service_t service) {
    DriveHealth result = {0};
    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    if (IOCreatePlugInInterfaceForService(service, kIONVMeSMARTUserClientTypeID,
        kIOCFPlugInInterfaceID, &plugin, &score) != KERN_SUCCESS || !plugin) return result;
    IONVMeSMARTInterface **smart = NULL;
    HRESULT status = (*plugin)->QueryInterface(plugin,
        CFUUIDGetUUIDBytes(kIONVMeSMARTInterfaceID), (LPVOID *)&smart);
    if (status == S_OK && smart) {
        NVMeSMARTData page = {0};
        if ((*smart)->SMARTReadData(smart, &page) == kIOReturnSuccess) {
            result.available = 1;
            result.warning = page.CRITICAL_WARNING;
            result.used = page.PERCENTAGE_USED;
            result.units = OSSwapLittleToHostInt64(page.DATA_UNITS_WRITTEN[0]);
        }
        (*smart)->Release(smart);
    }
    IODestroyPlugInInterface(plugin);
    return result;
}

DriveHealth readHealth(void) {
    DriveHealth result = {0};
    io_iterator_t iterator = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IONVMeBlockStorageDevice"),
                                     &iterator) != KERN_SUCCESS) return result;
    io_service_t service;
    while ((service = IOIteratorNext(iterator))) {
        CFTypeRef location = IORegistryEntrySearchCFProperty(service,kIOServicePlane,
            CFSTR("Physical Interconnect Location"), NULL,kIORegistryIterateRecursively|kIORegistryIterateParents);
        if (location && CFEqual(location, CFSTR("Internal"))) result = queryController(service);
        if (location) CFRelease(location);
        IOObjectRelease(service);
        if (result.available) break;
    }
    IOObjectRelease(iterator);
    return result;
}

// Count only established TCP descriptors. Do not retain endpoints or packet contents.
int establishedTCP(int pid) {
    int size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, NULL, 0);
    if (size <= 0 || size > 16*1024*1024) return -1;
    size += 32 * sizeof(struct proc_fdinfo);
    struct proc_fdinfo *list = malloc(size);
    if (!list) return -1;
    int bytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, list, size);
    int count = 0;
    for (int i=0; i < bytes/(int)sizeof(*list); i++) {
        if (list[i].proc_fdtype != PROX_FDTYPE_SOCKET) continue;
        struct socket_fdinfo fd;
        if (proc_pidfdinfo(pid,list[i].proc_fd,PROC_PIDFDSOCKETINFO,&fd,sizeof(fd)) == sizeof(fd) &&
            fd.psi.soi_kind == SOCKINFO_TCP &&
            fd.psi.soi_proto.pri_tcp.tcpsi_state == TSI_S_ESTABLISHED) count++;
    }
    free(list);
    return bytes > 0 ? count : -1;
}
