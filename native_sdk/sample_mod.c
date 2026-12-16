#include "cheongnyeon_mod_sdk.h"
#include <stdio.h>

static const CheongnyeonHostAPI* g_host = NULL;
static int g_frame_count = 0;

CM_API const char* __stdcall Mod_GetInfo(void) {
    return "SampleNativeMod v2.0.0 (HostAPI + SEH)";
}

CM_API int __stdcall Mod_Init(const CheongnyeonHostAPI* host) {
    g_host = host;
    if (g_host && g_host->abi_version == CM_HOST_ABI_VERSION) {
        char buf[256];
        _snprintf(buf, sizeof(buf),
            "HostAPI v%u connected! PID=%lu, RGSS202E=0x%p",
            g_host->abi_version,
            (unsigned long)GetCurrentProcessId(),
            (void*)g_host->hRgssDll);
        buf[sizeof(buf) - 1] = '\0';
        g_host->log_info("SampleNativeMod", buf);
    }
    return 1; /* return 0 to cancel loading */
}

CM_API void __stdcall Mod_OnLoad(void) {
    if (g_host) {
        g_host->log_info("SampleNativeMod", "Mod_OnLoad() ready (SEH-protected)");
    }
}

CM_API void __stdcall Mod_OnMapLoad(int map_id) {
    if (g_host) {
        char buf[128];
        _snprintf(buf, sizeof(buf), "Map changed -> Map%03d", map_id);
        buf[sizeof(buf) - 1] = '\0';
        g_host->log_info("SampleNativeMod", buf);
    }
}

CM_API void __stdcall Mod_OnUpdate(void) {
    g_frame_count++;
}

CM_API void __stdcall Mod_OnUnload(void) {
    if (g_host) {
        char buf[128];
        _snprintf(buf, sizeof(buf), "Unloading (total frames: %d)", g_frame_count);
        buf[sizeof(buf) - 1] = '\0';
        g_host->log_info("SampleNativeMod", buf);
    }
}

BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    (void)lpvReserved;
    if (fdwReason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(hinstDLL);
    }
    return TRUE;
}
