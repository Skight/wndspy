#if _MSC_VER >= 1000
#pragma once
#endif
#ifndef HS_HEADER_WNDSPYDLL_TYPE_H
#define HS_HEADER_WNDSPYDLL_TYPE_H

#include <Windows.h>

//////////////////////////////////////////////////////////////////////////

#ifdef UNICODE
#define SPYDLL_LARGE_STR_LEN	260
#define SPYDLL_CMDLINE_STR_LEN	256

#else
#define SPYDLL_LARGE_STR_LEN	324
#define SPYDLL_CMDLINE_STR_LEN	320

#endif //UNICODE

#if defined(UNICODE)
#define SPYDLL_SMALL_STR_LEN	64
#else
#define SPYDLL_SMALL_STR_LEN	128
#endif

#define WS_LIB_DATA_DLLNAME

typedef struct tag_SpyAppData {

#ifndef WS_LIB_DATA_DLLNAME
	HINSTANCE g_hInstWndSpyDll;
#endif //!WS_LIB_DATA_DLLNAME

	HWND	hwndspyMsg;
	short	siWinVer;

#ifdef WS_LIB_DATA_DLLNAME
	TCHAR	szDllName[MAX_PATH];
#endif //WS_LIB_DATA_DLLNAME

}SPYAPPDATA;



//////////////////////////////////////////////////////////////////////////

// 原实现用 DLL 文件字节数判断"同目录下的 WndSpy.dll 是否与当前 exe 匹配"。
// 该值来自 VC6 时代特定构建产物，一旦用现代工具链重新编译，DLL 体积必然变化，
// 硬编码常量会永久失配，导致每次启动都重复释放 DLL。
// 因此改为由构建系统注入的期望大小；未注入时取 0，表示跳过校验。
#ifndef CHECK_WNDSPY_DLL_SIZE
#define CHECK_WNDSPY_DLL_SIZE	0
#endif

// 0 表示"不校验大小"，直接加载同目录 DLL。
#define WS_DLL_SIZE_CHECK_DISABLED	0

//////////////////////////////////////////////////////////////////////////

#endif //HS_HEADER_WNDSPYDLL_TYPE_H