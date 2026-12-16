#include "cheongnyeon_mod_sdk.h"
#include <stdio.h>

static int g_frame_count = 0;

CM_API const char* __stdcall Mod_GetInfo(void) {
    return "SampleNativeMod v1.0.0 (Native x86 DLL)";
}

CM_API void __stdcall Mod_OnLoad(void) {
    char buf[256];
    _snprintf(buf, sizeof(buf),
        "           [SampleNativeMod.dll] Native x86 DLL attached! (PID=%lu)\r\n",
        (unsigned long)GetCurrentProcessId());
    buf[sizeof(buf) - 1] = '\0';
    cm_console_log(buf, FOREGROUND_GREEN | FOREGROUND_BLUE | FOREGROUND_INTENSITY);
}

CM_API void __stdcall Mod_OnMapLoad(int map_id) {
    char buf[160];
    _snprintf(buf, sizeof(buf),
        "           [SampleNativeMod.dll] Map changed -> Map%03d\r\n",
        map_id);
    buf[sizeof(buf) - 1] = '\0';
    cm_console_log(buf, FOREGROUND_GREEN | FOREGROUND_INTENSITY);
}

CM_API void __stdcall Mod_OnUpdate(void) {
    g_frame_count++;
}

CM_API void __stdcall Mod_OnUnload(void) {
    char buf[160];
    _snprintf(buf, sizeof(buf),
        "           [SampleNativeMod.dll] Unloading (total frames: %d)\r\n",
        g_frame_count);
    buf[sizeof(buf) - 1] = '\0';
    cm_console_log(buf, FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY);
}

BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    (void)hinstDLL;
    (void)lpvReserved;
    if (fdwReason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(hinstDLL);
    }
    return TRUE;
}
