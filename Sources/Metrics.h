#include <stdint.h>
typedef struct {
    uint64_t active, wired, compressed, total, swapUsed, swapTotal;
    uint32_t user, system, idle, nice;
    int cpuOK, vmOK, swapOK;
} Metrics;
Metrics readMetrics(void);
typedef void (*LinkCallback)(void *, unsigned int, uint64_t, uint64_t);
int readLinks(void *, LinkCallback);
#include <libproc.h>
typedef struct {
    int available, warning, used;
    uint64_t units;
} DriveHealth;
DriveHealth readHealth(void);
int establishedTCP(int pid);
