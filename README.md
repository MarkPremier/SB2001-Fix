# Superbike 2001 Fix for Windows 10 / 11

Gets **Superbike World Championship 2001** (EA Sports / Milestone, 2000) running properly on modern Windows PCs.
It fixes crashes, freezes and broken graphics, makes the bike shadows sharper, and cuts down shadow and bike pop-in.

## Screenshots

![Main menu running full screen on Windows 11](screenshots/main-menu.jpg)

| Bike shadows before the fix (128×128 buffer) | After (512×512 test build; the release uses 1024×1024) |
|---|---|
| ![Jagged, blocky bike shadow before the fix](screenshots/shadows-before.webp) | ![Smooth bike shadow after the fix](screenshots/shadows-after.webp) |

## Install (drag and drop)

1. Download `SB2001-Fix-v1.1.zip` from [Releases](../../releases) and extract it anywhere.
2. **Close the game**, then **drag your Superbike 2001 game folder onto `Install-Fix.bat`**.
   You can also drop `SBK2001.exe` itself on it, or copy the fix folder into the game folder and double-click `Install-Fix.bat`.
3. Start the game with `SBK2001.exe`.

The installer needs internet access once, to download dgVoodoo2 from its official GitHub release, and checks the file's checksum.
If you're offline, put [`dgVoodoo2_87_6.zip`](https://github.com/dege-diosg/dgVoodoo2/releases/tag/2.87.6) next to `Install-Fix.bat` first.

If the game is installed under `Program Files`, Windows asks for administrator rights.
You can run the installer as often as you like; it skips anything that is already fixed.

**Uninstall:** drag the game folder onto `Uninstall-Fix.bat`. Every changed file is restored from `_win11fix_backup` in the game folder.

## What it fixes

| Problem | Cause | Fix |
|---|---|---|
| Crash on start (dgVoodoo 2.87.2 and older) | Old dgVoodoo builds crash on recent Windows 11 builds | Installs dgVoodoo2 **2.87.6** (`DDraw.dll`, `D3DImm.dll`) |
| "Bad Image ... data.mix 0xc000012f" | The Miles sound library (`Mss32.dll`) loads every `*.mix` file as an audio plugin, including the game's data files | `Mss32.dll`: plugin search pattern `*.mix` changed to `*.nox` |
| Random crash while loading | `Mixer.dll` reads uninitialised heap memory, which Windows 9x happened to zero | `Mixer.dll`: large heap blocks are allocated zeroed (`HEAP_ZERO_MEMORY`) |
| Freeze after the intro movies, or when switching windows | The movie wait loop never pumps window messages, so it deadlocks with DXGI; losing focus pauses the game forever | `SBK2001.exe`: wait loop pumps messages; focus loss no longer pauses or minimises the game |
| Stuck on the loading screen | Miles' Aureal A3D plugins hang if any old `a3dapi.dll` is on the system | `Miles\Mssa3d.m3d`, `Mssa3d2.m3d` moved to the backup folder |
| Jagged, blocky, flickering bike shadows | The engine draws shadows into a 256 px buffer; that fails under modern drivers, and it falls back to **128×128** | `Shiba.dll`: fallback shadow buffer raised to **1024×1024** |
| Shadows popping in a short way ahead | Full shadows are only drawn for bikes closer than 400 units; further away they become a plain blob | `Ichima.dll`: full-shadow distance raised to **1600** |
| Bikes popping to a simpler model close to the camera | The detail table `details.swi` in `Gfx\Bikes\moto.mix` switches bikes to simpler models only a short way from the camera | Every bike detail distance in that table multiplied by **4**, inside your own `moto.mix` |
| Frame-rate dips | dgVoodoo write-protects video memory to catch writes made without locking, which costs time on every surface lock | `dgVoodoo.conf`: `FastVideoMemoryAccess = true` |
| Grainy / dithered image, low quality | 16-bit rendering | `dgVoodoo.conf`: 32-bit rendering, no dithering, 16x anisotropic filtering, 8x MSAA |
| Display mode switching problems | Exclusive full-screen mode | `dgVoodoo.conf`: borderless full screen at desktop resolution, 4:3 image with black bars |

It also clears read-only flags left on files copied from the CD, and removes the Windows *Fault Tolerant Heap* shim if Windows added it to `SBK2001.exe` after earlier crashes.

## Requirements

- Windows 10 or 11, with a DirectX 11 graphics card.
- An installed copy of the game. **No game files are included in this repository.**
  The fix patches your own files and checks each one before changing it; any file it doesn't recognise is left alone.
- **A copy of the game whose `SBK2001.exe` has no SafeDisc copy protection** (274,477 bytes, SHA-256 `f43a2e48ea758437de0d25ac6c8fb505cf22f9fbfc51a0072dd3fed3bb124171`).
  The `SBK2001.exe` installed from the original CD (344,863 bytes) uses SafeDisc. Windows 10 and 11 block its driver, so that version won't start, and this fix can't change that.
  With any other `SBK2001.exe`, the installer warns you and skips only the freeze fix; everything else still applies.

## Changing settings

Edit `dgVoodoo.conf` in the game folder, or use `dgVoodooCpl.exe` from the dgVoodoo2 zip:

- **Windowed mode:** set `FullScreenMode = false`.
- **Stretch to fill a widescreen monitor:** set `ScalingMode = stretched`. The picture will look distorted.
- **Lower-end graphics card:** set `Antialiasing = 4x` or `off`, and `Filtering = appdriven`.
- **Broken menus or HUD:** set `FastVideoMemoryAccess = false`.

## Patch details

All offsets are file offsets.

| File | Offset | Original | Patched |
|---|---|---|---|
| `SBK2001.exe` | `0xDA01` | `0F 85 99 02 00 00` | `E9 9A 02 00 00 90` |
| `SBK2001.exe` | `0x18797` | 56-byte movie wait loop | loop calling `PeekMessageA` before `Sleep(10)` |
| `Mss32.dll` | `0x3E0A6` | `6D 69` ("mi") | `6E 6F` ("no") |
| `Mixer.dll` | `0x3C31` | `00` | `08` |
| `Shiba.dll` | `0xBB6C` | `80 00` (128) | `00 04` (1024) |
| `Ichima.dll` | `0x1B5F8` | `43` (400.0f) | `44` (1600.0f) |
| `Gfx\Bikes\moto.mix` | `details.swi` entry | `afBikeSw` distances | each distance ×4; entry rewritten as stored data at the end of the archive, table of contents updated |

The exact bytes and SHA-256 checksums are in [`fix/install.ps1`](fix/install.ps1).

## Credits

- [dgVoodoo2](https://github.com/dege-diosg/dgVoodoo2) by Dege. Downloaded at install time and not redistributed here.
- Superbike World Championship 2001 © 2000 Electronic Arts / Milestone. This project is not affiliated with them.

The scripts and documentation in this repository are released under the MIT License (see `LICENSE`).
