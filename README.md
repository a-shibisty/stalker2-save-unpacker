# stalker2-tools

A small unpacker for **S.T.A.L.K.E.R. 2: Heart of Chornobyl** save files (`.sav`).

The game stores its saves compressed with Oodle (Kraken). This tool removes that
compression and writes the raw contents to `.bin` files, so they can be examined in a
hex editor or by other tools. It does not parse the unpacked data and it cannot pack
a save back.

## Files

| File | What it is |
|---|---|
| `stalker2-unpack.bat` | Does everything: downloads the decoder, builds the tool on first run, unpacks the saves. |
| `s2unpack.cpp` | The unpacker itself: one `.sav` in, one `.bin` out. |
| `ooz-build\` | Created on first run: the downloaded ooz sources and the built `s2unpack.exe`. |

## How it works

Layout of a `.sav` file, as seen in the saves this was written against:

```
u32 unpacked size | Oodle Kraken stream | 4 trailing bytes
```

The meaning of the 4 trailing bytes is not known (probably a checksum). The tool prints
them and does not verify them.

`s2unpack` reads the unpacked size, decompresses the stream and writes exactly that
many bytes. Decompression is done by `Kraken_Decompress` from the open-source
[ooz](https://github.com/powzix/ooz) decoder, so the proprietary Oodle DLL is not
needed. The decoder wants the input to end exactly where the stream ends, so the tool
tries first without the 4 trailing bytes and then with them.

Only the decoder half of ooz's `kraken.cpp` is compiled: the batch file cuts the file at
the line `// The decompressor will write outside of the target buffer.`, because the
command-line half does not build with current compilers.

## Requirements

- Windows 10 or later (the batch file uses the built-in `curl`, `tar` and PowerShell).
- A C++ compiler, either of:
  - Visual Studio or Build Tools with "Desktop development with C++" (found through `vswhere`);
  - `g++` (MinGW) in `PATH`.
- Internet access on the first run, to download ooz from GitHub.
- Write access to this folder, because `ooz-build\` is created next to the batch file.
  Under `Program Files` that usually means running the batch file as administrator
  once, or moving the folder somewhere writable.

## Usage

Double-click `stalker2-unpack.bat`, or run it from a command prompt:

```bat
rem AnalyticsData, CampaignsSave and the 5 newest saves
stalker2-unpack.bat

rem the same, but every save from the Data folder
stalker2-unpack.bat all
```

Saves are read from

```
%LOCALAPPDATA%\Stalker2\Saved\STEAM\SaveGames
```

and the result goes to

```
%USERPROFILE%\Downloads\saves\stalker2-unpacked
```

| Output | Source |
|---|---|
| `AnalyticsData.bin` | `SaveGames\AnalyticsData.sav` |
| `CampaignsSave.bin` | `SaveGames\CampaignsSave.sav` |
| `<name>.bin` | `SaveGames\Data\<name>.sav`, newest first |
| `saves-list.txt` | `dir` listing of `Data\*.sav` sorted by date, to match save file names with in-game slots |

The output folder opens in Explorer when the batch file finishes. The original saves
are only read, never changed.

### Unpacking a single file

After the first run the built tool can be used directly:

```bat
ooz-build\s2unpack.exe <in.sav> <out.bin>
```

Example:

```bat
ooz-build\s2unpack.exe "%LOCALAPPDATA%\Stalker2\Saved\STEAM\SaveGames\CampaignsSave.sav" CampaignsSave.bin
```

It prints one line per file:

```
<in.sav>: file <N> bytes, unpacked size <U>, result <R>, last 4 bytes <XXXXXXXX>
```

`result` equals `unpacked size` when decompression succeeded.

| Exit code | Meaning |
|---|---|
| 0 | Unpacked. |
| 1 | Wrong arguments, or the file cannot be opened, read (shorter than 12 bytes) or written. |
| 2 | The unpacked size in the header is 0 or larger than 1 GiB: not a save in this layout. |
| 3 | Decompression failed. |

### Building by hand

From the ooz source folder, after creating `kraken_dec.cpp` as described above:

```bat
rem MSVC (x64 developer prompt)
cl /nologo /O2 /EHsc /w s2unpack.cpp kraken_dec.cpp bitknit.cpp lzna.cpp /Fe:s2unpack.exe

rem g++
g++ -O2 -fpermissive -w -msse4.1 -o s2unpack.exe s2unpack.cpp kraken_dec.cpp bitknit.cpp lzna.cpp
```

## Troubleshooting

| Message | What to do |
|---|---|
| `Saves not found` | The game has no Steam saves at the path above (other store, or no saves yet). Change `SAVES` at the top of the batch file. |
| `s2unpack.cpp must be next to this .bat` | Keep both files in the same folder. |
| `No C++ compiler found` | Install Build Tools with the C++ workload, or put `g++` in `PATH`. |
| `Build failed` | Usually no write access to this folder, or ooz changed upstream and the cut line is gone. Delete `ooz-build\` and run again. |
| `decompression failed` | The file is not in the layout above (for example, a save from a newer game version). |

To rebuild from scratch, delete the `ooz-build` folder.
