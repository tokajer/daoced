# DAoC UI Editor v1.80 – cross-platform packages

> **The editor is by Brad Townsend**, published at
> <https://www.bradtownsend.com/daoced/>. These packages merely wrap his
> original `daoced.jar` so that it starts on today's Linux and Windows without a
> preinstalled Java. All credit for the program goes to him – please get the
> original version and news directly from there.

The original app is a Java Swing application (`daoced.jar`, main class
`daoc.editor.Main`). It runs unchanged on modern Java. These packages bundle a
Java runtime, so **no Java installation is required**.

## Results

| File | Platform | Usage |
|------|----------|-------|
| `DAoCED-x86_64.AppImage` | Linux (x86_64) | make executable and double-click |
| `DAoCED-Windows-x64.zip` | Windows (x64) | unpack, double-click `DAoCED.exe` |

Both contain the **Eclipse Temurin 21 JRE** (LTS).

### Linux
```bash
chmod +x DAoCED-x86_64.AppImage
./DAoCED-x86_64.AppImage
```
On the first start, program data is copied to `~/.local/share/daoced`
(`settings.ini` and `log.txt` end up there too), because the AppImage mount is
read-only. Requires FUSE; without FUSE:
`./DAoCED-x86_64.AppImage --appimage-extract-and-run`.

Also on the first start, `AppRun` looks for the DAoC installation and writes it
as `GameDir`/`CustomDir` into `settings.ini`. Searched – in this order – are
`$DAOCED_GAME_DIR`, Wine/Proton prefixes under `~/Games/*/drive_c/…`, `~/.wine`,
`~/.local/share/wineprefixes/*`, the native folders `~/Games/DarkAgeofCamelot`
and `~/Games/*/Dark Age of Camelot`, and finally the Steam libraries from
`libraryfolders.vdf`. A folder counts as valid if it contains `ui/uimain.xml`
**and** `ui/atlantis` – exactly what the app checks in
`Settings.validateGameDir()`. Symlinks are resolved.

If nothing is found, `GameDir` stays empty and the app asks in the settings
dialog as before. The path can be given explicitly with
```bash
DAOCED_GAME_DIR="/path/to/Dark Age of Camelot" ./DAoCED-x86_64.AppImage
```
A `GameDir` that is already set is never overwritten – changes made via
"Program → Game Directory" are therefore preserved.

### Windows
Unpack the ZIP to a location **with write permissions** (Desktop/Documents,
**not** `C:\Program Files`). Then start `DAoCED.exe` (or `DAoCED.bat`). On the
first run you may have to go through SmartScreen → "More info" → "Run anyway"
(the file is unsigned). `settings.ini`/`log.txt` are written into the folder.

## Rebuilding

Both packages at once:

```bash
./build/build-all.sh
```

On the first run this downloads the tools into `packaging/downloads/`
(Temurin 21 JREs, `appimagetool`, Launch4j; ~440 MB) and puts the results into
`dist/`. Individual steps:

```bash
./build/fetch-deps.sh       # get the tools (skips what is already there)
./build/patch-jar.sh        # daoced.jar -> build/out/daoced-patched.jar
./build/build-appimage.sh   # dist/DAoCED-x86_64.AppImage
./build/build-windows.sh    # dist/DAoCED-Windows-x64.zip
```

`packaging/AppDir/` and `packaging/DAoCED-Windows/` are regenerated from scratch
every time – do not maintain anything in them by hand. The only hand-maintained
files are `packaging/AppRun`, `daoced.desktop`, `daoced.png`, `daoced.ico`,
`DAoCED.bat`, `README.txt` and `launch4j-daoced.xml.in`.

The JAR patch is reproducible: two runs produce the same checksum.

## Troubleshooting: "Background image must contain a valid file name"

Cause: the built-in default value for the background image was
`images\background.jpg` with a **Windows backslash**. On Linux, `\` is not a path
separator, so the file check failed and the settings dialog could not be closed.

Fix: in the bundled `daoced.jar` this default was changed to
`images/background.jpg` (forward slash, works on Linux **and** Windows) – a
single byte. Along with it, the orphaned JAR signature was removed
(`META-INF/SUN_MICR.RSA`) so the JVM loads the modified class. The patch comes
from `build/out/daoced-patched.jar`.

### The settings dialog on startup
The dialog appears on purpose as long as no valid **game directory** (DAoC
installation) is set. You can simply click **OK** to get into the app (it then
loads the default project `data/`). If you have DAoC installed, enter the
directory under "Program → Game Directory" – the dialog then disappears on
future starts. If the installation is found automatically on the first start
(see above), the dialog does not appear at all.

## Troubleshooting: file dialogs open empty dummy paths

Cause: earlier AppImages contained a **fabricated game directory** under
`usr/share/daoced/ui/` – a copy of `data/` plus an empty `atlantis/` folder.
`AppRun` copied it to `~/.local/share/daoced/ui` on every start. That made
`Settings.validateGameDir()` pass, the app took `~/.local/share/daoced` for the
DAoC installation, and "Load" / "Save As" opened
`~/.local/share/daoced/ui/atlantis` – an empty dummy path. The settings dialog
stayed away as a result, but the app never found the real UI files.

Fix: the dummy is removed from the payload. Instead, `AppRun` looks for the real
installation and writes it into `settings.ini` (see "Linux" above). A dummy `ui/`
already created in `~/.local/share/daoced` is deleted automatically on the next
start – but only if it really is the dummy (check: `ui/uimain.xml` identical to
the 42-byte stub `data/uimain.xml` **and** `ui/atlantis` empty).

> Note: `packaging/DAoCED-Windows/ui/` contains the same dummy. On Windows it is
> less noticeable (the folder sits next to the EXE there), but the Windows ZIP
> has not been touched here yet.

## Tested
- **Linux:** AppImage started, window opened, `~/.local/share/daoced` populated,
  `log.txt` written. First start checked with a fresh `XDG_DATA_HOME`: the game
  directory was detected, `GameDir`/`CustomDir` were set, the real `ui/custom`
  project was loaded automatically, no settings dialog.
- **Windows:** checked under Wine – the bundled JRE runs, `DAoCED.exe` starts
  `javaw.exe -jar daoced.jar`, `log.txt` is written.
