/* SPDX-License-Identifier: MIT
 * Optional RSX Direct startup contract; call before loading Vulkan. */
#ifndef CAR_RSX_DIRECT_H
#define CAR_RSX_DIRECT_H
#include <stdlib.h>
struct car_rsx_config {
    unsigned feature_mask;
    int thermal_hot;
    const char *cache_dir;
};
static inline int car_rsx_configure(const struct car_rsx_config *c)
{
    static const char *const names[] = {
        "CAR_FRAMEGUARD", "CAR_CACHEFUSION", "CAR_TILESENSE",
        "CAR_STATEZERO", "CAR_MEMORYFLOW", "CAR_SHADERDNA", "CAR_THERMALBALANCE"
    };
    if (!c || (c->feature_mask & ~127u) ||
        (c->cache_dir && c->cache_dir[0] != '/')) return -1;
    for (unsigned i=0; i<sizeof(names)/sizeof(names[0]); ++i)
        if (setenv(names[i], (c->feature_mask & (1u<<i)) ? "1" : "0", 1)) return -1;
    if (setenv("CAR_THERMAL_HOT", c->thermal_hot ? "1" : "0", 1)) return -1;
    if (c->cache_dir && setenv("MESA_SHADER_CACHE_DIR", c->cache_dir, 1)) return -1;
    return 0;
}
#endif
