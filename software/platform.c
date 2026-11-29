#include "platform.h"
#include "xil_cache.h"

void init_platform(void)
{
    /* Enable L1 instruction and data caches on ARM Cortex-A9 */
    Xil_ICacheEnable();
    Xil_DCacheEnable();
}

void cleanup_platform(void)
{
    /* Flush and disable caches before exit */
    Xil_DCacheDisable();
    Xil_ICacheDisable();
}
