/*
 * CheongnyeonCore.dll — Native x86 DLL Host & SEH Crash Isolation Core
 *
 * Provides:
 *   - LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH) for subfolder DLL dependencies
 *   - SEH (__try/__except) crash isolation around every mod callback
 *   - Auto-disable of faulting mods without crashing Game.exe
 *   - CheongnyeonHostAPI (RGSSEval, thread-safe logging, patch_memory, hook_iat, find_pattern)
 *   - Single-call native dispatch for OnUpdate / OnMapLoad / OnUnload
 */
#include "cheongnyeon_mod_sdk.h"
#include <stdio.h>
#include <string.h>

#define MAX_NATIVE_MODS 128

typedef const char* (__stdcall *FnGetInfo)(void);
typedef int         (__stdcall *FnInit)(const CheongnyeonHostAPI* host);
typedef void        (__stdcall *FnVoid)(void);
typedef void        (__stdcall *FnMapLoad)(int map_id);
typedef int         (__cdecl   *FnRGSSEval)(const char* script);

typedef struct NativeModSlot {
    HMODULE     hmod;
    char        name[128];
    char        info[256];
    char        hooks_desc[160];
    FnGetInfo   fn_get_info;
    FnInit      fn_init;
    FnVoid      fn_on_load;
    FnVoid      fn_on_update;
    FnMapLoad   fn_on_map_load;
    FnVoid      fn_on_unload;
    int         faulted;
    int         update_faults;
} NativeModSlot;

static CRITICAL_SECTION   g_log_cs;
static int                g_cs_ready = 0;
static NativeModSlot      g_mods[MAX_NATIVE_MODS];
static int                g_mod_count = 0;
static CheongnyeonHostAPI g_host_api;
static FnRGSSEval         g_rgss_eval = NULL;
static char               g_last_summary[512];

static void core_write_log_line(const char* tag, WORD tag_color, WORD msg_color,
                                const char* mod_name, const char* utf8_msg) {
    SYSTEMTIME st;
    GetLocalTime(&st);

    char ts[32];
    _snprintf(ts, sizeof(ts), "[%02u:%02u:%02u.%03u] ",
              st.wHour, st.wMinute, st.wSecond, st.wMilliseconds);
    ts[sizeof(ts) - 1] = '\0';

    char tag_buf[64];
    if (mod_name && mod_name[0]) {
        _snprintf(tag_buf, sizeof(tag_buf), "[%s:%s] ", tag, mod_name);
    } else {
        _snprintf(tag_buf, sizeof(tag_buf), "[%s] ", tag);
    }
    tag_buf[sizeof(tag_buf) - 1] = '\0';

    char msg_line[1024];
    _snprintf(msg_line, sizeof(msg_line), "%s\r\n", utf8_msg ? utf8_msg : "");
    msg_line[sizeof(msg_line) - 1] = '\0';

    if (g_cs_ready) EnterCriticalSection(&g_log_cs);

    cm_console_log(ts, FOREGROUND_INTENSITY);
    cm_console_log(tag_buf, tag_color);
    cm_console_log(msg_line, msg_color);

    /* Append to log/latest.log */
    FILE* fp = fopen("log\\latest.log", "ab");
    if (fp) {
        fprintf(fp, "%s%s%s\n", ts, tag_buf, utf8_msg ? utf8_msg : "");
        fclose(fp);
    }

    if (g_cs_ready) LeaveCriticalSection(&g_log_cs);
}

/*---------------------------------------------------------------------------
 * Host API implementations
 *---------------------------------------------------------------------------*/
static HWND __stdcall host_get_game_hwnd(void) {
    return FindWindowA("RGSS Player", NULL);
}

static void __stdcall host_log_info(const char* mod_name, const char* utf8_msg) {
    core_write_log_line("DLL", FOREGROUND_RED | FOREGROUND_BLUE | FOREGROUND_INTENSITY,
                        FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_BLUE,
                        mod_name, utf8_msg);
}

static void __stdcall host_log_warn(const char* mod_name, const char* utf8_msg) {
    core_write_log_line("WARN", FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY,
                        FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_INTENSITY,
                        mod_name, utf8_msg);
}

static void __stdcall host_log_error(const char* mod_name, const char* utf8_msg) {
    core_write_log_line("ERROR", FOREGROUND_RED | FOREGROUND_INTENSITY,
                        FOREGROUND_RED | FOREGROUND_INTENSITY,
                        mod_name, utf8_msg);
}

static void* __stdcall host_get_rgss_export(const char* proc_name) {
    if (!g_host_api.hRgssDll) {
        g_host_api.hRgssDll = GetModuleHandleA("RGSS202E.dll");
    }
    if (!g_host_api.hRgssDll || !proc_name) return NULL;
    return (void*)GetProcAddress(g_host_api.hRgssDll, proc_name);
}

static int __stdcall host_eval_ruby(const char* utf8_code) {
    if (!utf8_code) return -1;
    if (!g_rgss_eval) {
        g_rgss_eval = (FnRGSSEval)host_get_rgss_export("RGSSEval");
    }
    if (!g_rgss_eval) return -2;
    __try {
        return g_rgss_eval(utf8_code);
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        char buf[128];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX inside RGSSEval", (unsigned long)GetExceptionCode());
        host_log_error("Core", buf);
        return -3;
    }
}

static int __stdcall host_patch_memory(void* addr, const void* data, size_t size) {
    if (!addr || !data || size == 0) return 0;
    DWORD old_prot = 0;
    if (!VirtualProtect(addr, size, PAGE_EXECUTE_READWRITE, &old_prot)) {
        return 0;
    }
    __try {
        memcpy(addr, data, size);
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        VirtualProtect(addr, size, old_prot, &old_prot);
        return 0;
    }
    FlushInstructionCache(GetCurrentProcess(), addr, size);
    VirtualProtect(addr, size, old_prot, &old_prot);
    return 1;
}

static int __stdcall host_hook_iat(HMODULE target_mod, const char* import_dll,
                                   const char* func_name, void* detour_fn, void** orig_out) {
    if (!import_dll || !func_name || !detour_fn) return 0;
    if (!target_mod) target_mod = GetModuleHandleA(NULL);
    if (!target_mod) return 0;

    BYTE* base = (BYTE*)target_mod;
    IMAGE_DOS_HEADER* dos = (IMAGE_DOS_HEADER*)base;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) return 0;
    IMAGE_NT_HEADERS* nt = (IMAGE_NT_HEADERS*)(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE) return 0;

    IMAGE_DATA_DIRECTORY imp_dir = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (imp_dir.VirtualAddress == 0 || imp_dir.Size == 0) return 0;

    IMAGE_IMPORT_DESCRIPTOR* desc = (IMAGE_IMPORT_DESCRIPTOR*)(base + imp_dir.VirtualAddress);
    for (; desc->Name != 0; desc++) {
        const char* cur_dll = (const char*)(base + desc->Name);
        if (_stricmp(cur_dll, import_dll) != 0) continue;

        IMAGE_THUNK_DATA* orig_thunk = (IMAGE_THUNK_DATA*)(base + (desc->OriginalFirstThunk ? desc->OriginalFirstThunk : desc->FirstThunk));
        IMAGE_THUNK_DATA* iat_thunk  = (IMAGE_THUNK_DATA*)(base + desc->FirstThunk);

        for (; orig_thunk->u1.AddressOfData != 0; orig_thunk++, iat_thunk++) {
            if (IMAGE_SNAP_BY_ORDINAL(orig_thunk->u1.Ordinal)) continue;
            IMAGE_IMPORT_BY_NAME* imp_name = (IMAGE_IMPORT_BY_NAME*)(base + orig_thunk->u1.AddressOfData);
            if (strcmp((const char*)imp_name->Name, func_name) == 0) {
                if (orig_out) {
                    *orig_out = (void*)(ULONG_PTR)iat_thunk->u1.Function;
                }
                ULONG_PTR new_ptr = (ULONG_PTR)detour_fn;
                return host_patch_memory(&iat_thunk->u1.Function, &new_ptr, sizeof(new_ptr));
            }
        }
    }
    return 0;
}

static void* __stdcall host_find_pattern(HMODULE target_mod, const unsigned char* pattern,
                                         const char* mask) {
    if (!pattern || !mask) return NULL;
    size_t pat_len = strlen(mask);
    if (pat_len == 0) return NULL;
    if (!target_mod) target_mod = GetModuleHandleA(NULL);
    if (!target_mod) return NULL;

    BYTE* base = (BYTE*)target_mod;
    IMAGE_DOS_HEADER* dos = (IMAGE_DOS_HEADER*)base;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) return NULL;
    IMAGE_NT_HEADERS* nt = (IMAGE_NT_HEADERS*)(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE) return NULL;

    size_t img_size = nt->OptionalHeader.SizeOfImage;
    if (img_size < pat_len) return NULL;

    __try {
        for (size_t i = 0; i <= img_size - pat_len; i++) {
            size_t j = 0;
            for (; j < pat_len; j++) {
                if (mask[j] != '?' && base[i + j] != pattern[j]) break;
            }
            if (j == pat_len) return (void*)(base + i);
        }
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return NULL;
    }
    return NULL;
}

static void init_host_api(void) {
    memset(&g_host_api, 0, sizeof(g_host_api));
    g_host_api.abi_version     = CM_HOST_ABI_VERSION;
    g_host_api.struct_size     = sizeof(CheongnyeonHostAPI);
    g_host_api.hGameExe        = GetModuleHandleA(NULL);
    g_host_api.hRgssDll        = GetModuleHandleA("RGSS202E.dll");
    g_host_api.get_game_hwnd   = host_get_game_hwnd;
    g_host_api.log_info        = host_log_info;
    g_host_api.log_warn        = host_log_warn;
    g_host_api.log_error       = host_log_error;
    g_host_api.eval_ruby       = host_eval_ruby;
    g_host_api.get_rgss_export = host_get_rgss_export;
    g_host_api.patch_memory    = host_patch_memory;
    g_host_api.hook_iat        = host_hook_iat;
    g_host_api.find_pattern    = host_find_pattern;
}

/*---------------------------------------------------------------------------
 * SEH-protected callback wrappers
 *---------------------------------------------------------------------------*/
static int call_get_info_seh(NativeModSlot* slot) {
    if (!slot->fn_get_info) return 0;
    __try {
        const char* s = slot->fn_get_info();
        if (s && s[0]) {
            _snprintf(slot->info, sizeof(slot->info), "%s", s);
            slot->info[sizeof(slot->info) - 1] = '\0';
            return 1;
        }
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        char buf[160];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX in Mod_GetInfo()", (unsigned long)GetExceptionCode());
        host_log_error(slot->name, buf);
    }
    return 0;
}

static int call_init_seh(NativeModSlot* slot) {
    if (!slot->fn_init) return 1;
    __try {
        int ok = slot->fn_init(&g_host_api);
        if (ok == 0) {
            host_log_warn(slot->name, "Mod_Init() returned 0 -> mod disabled");
            slot->faulted = 1;
            return 0;
        }
        return 1;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        char buf[160];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX in Mod_Init() -> mod auto-disabled!", (unsigned long)GetExceptionCode());
        host_log_error(slot->name, buf);
        slot->faulted = 1;
        return 0;
    }
}

static int call_onload_seh(NativeModSlot* slot) {
    if (!slot->fn_on_load || slot->faulted) return 1;
    __try {
        slot->fn_on_load();
        return 1;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        char buf[160];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX in Mod_OnLoad() -> mod auto-disabled!", (unsigned long)GetExceptionCode());
        host_log_error(slot->name, buf);
        slot->faulted = 1;
        return 0;
    }
}

static void call_onupdate_seh(NativeModSlot* slot) {
    if (!slot->fn_on_update || slot->faulted) return;
    __try {
        slot->fn_on_update();
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        slot->update_faults++;
        char buf[192];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX in Mod_OnUpdate() -> mod auto-disabled to prevent crash!",
                  (unsigned long)GetExceptionCode());
        host_log_error(slot->name, buf);
        slot->faulted = 1;
    }
}

static void call_onmapload_seh(NativeModSlot* slot, int map_id) {
    if (!slot->fn_on_map_load || slot->faulted) return;
    __try {
        slot->fn_on_map_load(map_id);
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        char buf[192];
        _snprintf(buf, sizeof(buf), "SEH 0x%08lX in Mod_OnMapLoad(%d) -> mod auto-disabled!",
                  (unsigned long)GetExceptionCode(), map_id);
        host_log_error(slot->name, buf);
        slot->faulted = 1;
    }
}

static void call_onunload_seh(NativeModSlot* slot) {
    if (!slot->fn_on_unload) return;
    __try {
        slot->fn_on_unload();
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        /* ignore unload crash */
    }
}

static void append_hook_name(char* dst, size_t dst_sz, const char* name) {
    if (dst[0] != '\0') {
        strncat(dst, ", ", dst_sz - strlen(dst) - 1);
    }
    strncat(dst, name, dst_sz - strlen(dst) - 1);
}

/*---------------------------------------------------------------------------
 * Exported Core API (called by ModLoader Ruby)
 *---------------------------------------------------------------------------*/
CM_API int __stdcall Core_Init(void) {
    if (!g_cs_ready) {
        InitializeCriticalSection(&g_log_cs);
        g_cs_ready = 1;
    }
    init_host_api();
    return CM_HOST_ABI_VERSION;
}

CM_API int __stdcall Core_LoadModW(const wchar_t* full_path_w, const char* rel_name_utf8) {
    if (!full_path_w || !rel_name_utf8) return -1;
    if (g_mod_count >= MAX_NATIVE_MODS) return -2;

    /* Prevent duplicate load */
    HMODULE existing = GetModuleHandleW(full_path_w);
    if (existing != NULL) {
        for (int i = 0; i < g_mod_count; i++) {
            if (g_mods[i].hmod == existing) return i;
        }
    }

    HMODULE hmod = LoadLibraryExW(full_path_w, NULL, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (!hmod) {
        hmod = LoadLibraryW(full_path_w);
    }
    if (!hmod) {
        return -(int)GetLastError() - 1000;
    }

    NativeModSlot* slot = &g_mods[g_mod_count];
    memset(slot, 0, sizeof(*slot));
    slot->hmod = hmod;
    _snprintf(slot->name, sizeof(slot->name), "%s", rel_name_utf8);
    slot->name[sizeof(slot->name) - 1] = '\0';

    slot->fn_get_info = (FnGetInfo)GetProcAddress(hmod, "Mod_GetInfo");

    slot->fn_init = (FnInit)GetProcAddress(hmod, "Mod_Init");
    if (slot->fn_init) append_hook_name(slot->hooks_desc, sizeof(slot->hooks_desc), "Mod_Init");

    slot->fn_on_load = (FnVoid)GetProcAddress(hmod, "Mod_OnLoad");
    if (!slot->fn_on_load) slot->fn_on_load = (FnVoid)GetProcAddress(hmod, "OnModLoad");
    if (!slot->fn_on_load) slot->fn_on_load = (FnVoid)GetProcAddress(hmod, "Initialize");
    if (slot->fn_on_load) append_hook_name(slot->hooks_desc, sizeof(slot->hooks_desc), "OnLoad");

    slot->fn_on_update = (FnVoid)GetProcAddress(hmod, "Mod_OnUpdate");
    if (!slot->fn_on_update) slot->fn_on_update = (FnVoid)GetProcAddress(hmod, "OnUpdate");
    if (slot->fn_on_update) append_hook_name(slot->hooks_desc, sizeof(slot->hooks_desc), "OnUpdate");

    slot->fn_on_map_load = (FnMapLoad)GetProcAddress(hmod, "Mod_OnMapLoad");
    if (!slot->fn_on_map_load) slot->fn_on_map_load = (FnMapLoad)GetProcAddress(hmod, "OnMapLoad");
    if (slot->fn_on_map_load) append_hook_name(slot->hooks_desc, sizeof(slot->hooks_desc), "OnMapLoad");

    slot->fn_on_unload = (FnVoid)GetProcAddress(hmod, "Mod_OnUnload");
    if (!slot->fn_on_unload) slot->fn_on_unload = (FnVoid)GetProcAddress(hmod, "OnModUnload");
    if (slot->fn_on_unload) append_hook_name(slot->hooks_desc, sizeof(slot->hooks_desc), "OnUnload");

    if (slot->hooks_desc[0] == '\0') {
        _snprintf(slot->hooks_desc, sizeof(slot->hooks_desc), "DllMain only");
    }

    call_get_info_seh(slot);
    if (call_init_seh(slot)) {
        call_onload_seh(slot);
    }

    int idx = g_mod_count++;
    if (slot->info[0]) {
        _snprintf(g_last_summary, sizeof(g_last_summary), "%s -> %s (%s)%s",
                  slot->name, slot->info, slot->hooks_desc,
                  slot->faulted ? " [FAULTED/DISABLED]" : "");
    } else {
        _snprintf(g_last_summary, sizeof(g_last_summary), "%s (%s)%s",
                  slot->name, slot->hooks_desc,
                  slot->faulted ? " [FAULTED/DISABLED]" : "");
    }
    g_last_summary[sizeof(g_last_summary) - 1] = '\0';
    return idx;
}

CM_API const char* __stdcall Core_GetLastSummary(void) {
    return g_last_summary;
}

CM_API int __stdcall Core_GetLoadedCount(void) {
    return g_mod_count;
}

CM_API void __stdcall Core_DispatchUpdate(void) {
    for (int i = 0; i < g_mod_count; i++) {
        if (!g_mods[i].faulted && g_mods[i].fn_on_update) {
            call_onupdate_seh(&g_mods[i]);
        }
    }
}

CM_API void __stdcall Core_DispatchMapLoad(int map_id) {
    for (int i = 0; i < g_mod_count; i++) {
        if (!g_mods[i].faulted && g_mods[i].fn_on_map_load) {
            call_onmapload_seh(&g_mods[i], map_id);
        }
    }
}

CM_API void __stdcall Core_DispatchUnload(void) {
    for (int i = g_mod_count - 1; i >= 0; i--) {
        call_onunload_seh(&g_mods[i]);
    }
}

BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    (void)lpvReserved;
    if (fdwReason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(hinstDLL);
    }
    return TRUE;
}
