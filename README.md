# wndspy

Window Spy is a Win32-based utility that gives you a simple way to retrieve window-related information.  If you have used Microsoft's Spy++, there will be no difficulty for you to use Window Spy.

## Build

Visual Studio 2022 (Build Tools is enough). See [MIGRATION.md](MIGRATION.md) for the VC6 -> v143 migration notes.

```bat
build.bat Release Win32          :: build only
build.bat Release Win32 sign     :: build + code sign the DLL and the EXE
```

Output:
- `bin\Release\Win32\WndSpy.exe`
- `Source\WndSpyLib\Release\WndSpy.dll` (embedded into the exe as RCDATA)

## Code signing / Smart App Control

Windows 11 Smart App Control blocks unsigned binaries, including the hook DLL that
`WndSpy.exe` extracts and loads at runtime. Distribution builds must be signed, and the
DLL must be signed **before** it is embedded into the exe.

See [DISTRIBUTION.md](DISTRIBUTION.md) for the whole picture: which certificate routes
actually work, why no compiler setting can bypass Smart App Control, and the enforced
sign order.
