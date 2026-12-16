#ifndef CHEONGNYEON_MOD_SDK_H
#define CHEONGNYEON_MOD_SDK_H

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Cheongnyeon ModLoader v2.1 Native x86 DLL Mod SDK
 *
 * Build as 32-bit (x86) Windows DLL and place in:
 *   <GameDir>\Mods\YourMod.dll   or   <GameDir>\Mods\YourMod\YourMod.dll
 *
 * All callbacks are optional (export only what you need via .def or extern "C").
 * All callbacks are executed inside SEH (__try/__except) crash isolation:
 * if a mod throws an unhandled native exception (e.g. 0xC0000005), the loader
 * logs the exception code and auto-disables that mod without crashing the game.
 */
#define CM_API __declspec(dllexport)
#define CM_HOST_ABI_VERSION 1

typedef struct CheongnyeonHostAPI {
    unsigned int abi_version;   /* CM_HOST_ABI_VERSION (1) */
    unsigned int struct_size;   /* sizeof(CheongnyeonHostAPI) */

    HMODULE hGameExe;           /* GetModuleHandleA(NULL) */
    HMODULE hRgssDll;           /* GetModuleHandleA("RGSS202E.dll") */

    /* Returns current RGSS Player HWND (resolved lazily if needed) */
    HWND (__stdcall *get_game_hwnd)(void);

    /* Thread-safe logging to both Console (colored) and log/latest.log */
    void (__stdcall *log_info)(const char* mod_name, const char* utf8_msg);
    void (__stdcall *log_warn)(const char* mod_name, const char* utf8_msg);
    void (__stdcall *log_error)(const char* mod_name, const char* utf8_msg);

    /* Evaluate Ruby code inside RGSS2 via RGSSEval (call on main/game thread!) */
    int (__stdcall *eval_ruby)(const char* utf8_code);

    /* Lookup any exported symbol in RGSS202E.dll */
    void* (__stdcall *get_rgss_export)(const char* proc_name);

    /* Safe memory patch with VirtualProtect + FlushInstructionCache (returns 1 on success) */
    int (__stdcall *patch_memory)(void* addr, const void* data, size_t size);

    /* Safe IAT hook on target module (NULL = Game.exe). Writes original fn ptr to *orig_out. */
    int (__stdcall *hook_iat)(HMODULE target_mod, const char* import_dll,
                              const char* func_name, void* detour_fn, void** orig_out);

    /* AoB pattern scanner in module's .text / image. mask uses 'x' (match) and '?' (wildcard). */
    void* (__stdcall *find_pattern)(HMODULE target_mod, const unsigned char* pattern,
                                    const char* mask);
} CheongnyeonHostAPI;

/*
 * Optional exported callbacks (calling convention: __stdcall, unmangled C names):
 *   CM_API const char* __stdcall Mod_GetInfo(void);
 *   CM_API int         __stdcall Mod_Init(const CheongnyeonHostAPI* host); // return 0 to abort load
 *   CM_API void        __stdcall Mod_OnLoad(void);
 *   CM_API void        __stdcall Mod_OnUpdate(void);
 *   CM_API void        __stdcall Mod_OnMapLoad(int map_id);
 *   CM_API void        __stdcall Mod_OnUnload(void);
 */

/* Legacy/standalone console helper (works even without Mod_Init) */
static __inline void cm_console_log(const char* utf8_text, WORD color_attr) {
    HANDLE hOut = GetStdHandle(STD_OUTPUT_HANDLE);
    if (hOut == NULL || hOut == INVALID_HANDLE_VALUE) return;

    CONSOLE_SCREEN_BUFFER_INFO csbi;
    WORD old_attr = FOREGROUND_RED | FOREGROUND_GREEN | FOREGROUND_BLUE;
    if (GetConsoleScreenBufferInfo(hOut, &csbi)) {
        old_attr = csbi.wAttributes;
    }

    int wlen = MultiByteToWideChar(CP_UTF8, 0, utf8_text, -1, NULL, 0);
    if (wlen <= 1) return;

    wchar_t stack_buf[512];
    wchar_t* wbuf = stack_buf;
    if (wlen > 512) {
        wbuf = (wchar_t*)HeapAlloc(GetProcessHeap(), 0, (SIZE_T)wlen * sizeof(wchar_t));
        if (!wbuf) return;
    }

    MultiByteToWideChar(CP_UTF8, 0, utf8_text, -1, wbuf, wlen);
    SetConsoleTextAttribute(hOut, color_attr);
    DWORD written = 0;
    WriteConsoleW(hOut, wbuf, (DWORD)(wlen - 1), &written, NULL);
    SetConsoleTextAttribute(hOut, old_attr);

    if (wbuf != stack_buf) {
        HeapFree(GetProcessHeap(), 0, wbuf);
    }
}

#ifdef __cplusplus
}
#endif

#endif /* CHEONGNYEON_MOD_SDK_H */
