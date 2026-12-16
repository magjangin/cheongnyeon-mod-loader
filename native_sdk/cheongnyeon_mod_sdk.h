#ifndef CHEONGNYEON_MOD_SDK_H
#define CHEONGNYEON_MOD_SDK_H

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Cheongnyeon ModLoader v2.0 Native x86 DLL Mod SDK
 *
 * Build as 32-bit (x86) Windows DLL and place in:
 *   <GameDir>\Mods\YourMod.dll
 *
 * All callbacks are optional (export only what you need).
 * Calling convention: __stdcall (WINAPI) with unmangled C names (.def or extern "C" / EXPORT).
 */
#define CM_API __declspec(dllexport)

/* Optional: return a UTF-8 static string describing this mod, e.g. "MyMod v1.0" */
/* CM_API const char* __stdcall Mod_GetInfo(void); */

/* Optional: called once right after LoadLibraryW succeeds */
/* CM_API void __stdcall Mod_OnLoad(void); */

/* Optional: called every frame in Scene_Base#update */
/* CM_API void __stdcall Mod_OnUpdate(void); */

/* Optional: called whenever Game_Map#setup(map_id) runs */
/* CM_API void __stdcall Mod_OnMapLoad(int map_id); */

/* Optional: called when the game exits */
/* CM_API void __stdcall Mod_OnUnload(void); */

/* Helper: write UTF-8 text directly to the ModLoader console window */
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
