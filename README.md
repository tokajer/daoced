# DAoC UI Editor – Linux and Windows packages

Ready-made, portable packages of the **DAoC User Interface Editor v1.80** for
Linux (AppImage) and Windows (portable ZIP). Both bundle their own Java runtime,
so a Java installation is **not** required.

> ### The editor is not mine
>
> The DAoC UI Editor was written by **Brad Townsend** and is published at
> **<https://www.bradtownsend.com/daoced/>**. This repository contains **no**
> version of the editor of its own – it packages the original `daoced.jar` with
> a few fixes (see below) so that it runs on today's Linux and Windows without a
> preinstalled Java. All credit for the program goes to him.
>
> Please get the original version and current news directly from him:
> <https://www.bradtownsend.com/daoced/>

## Download

The finished packages live under
[Releases](../../releases/latest):

| File | Platform | Usage |
|------|----------|-------|
| `DAoCED-x86_64.AppImage` | Linux (x86_64) | make executable, double-click |
| `DAoCED-Windows-x64.zip` | Windows (x64) | unpack, start `DAoCED.exe` |

Details on the first start, game directory detection and troubleshooting are in
[packaging/README.md](packaging/README.md) (shipped with every release).

## What was changed in the original JAR

The app is from 2011 and was built purely for Windows. In seven places it uses a
backslash as the path separator. On Linux, `\` is not a separator but an ordinary
character in a file name – so path checks fail there (e.g. "Background image must
contain a valid file name", because `images\background.jpg` is not found).

In addition, the editor only accepts TGA images that end with the
`TRUEVISION-XFILE.` footer. That footer is optional, so valid files without it
were rejected with "Invalid file format".

Saving is changed as well. The original writes every file from scratch, even
without any change, and thereby loses indentation, blank lines, element order,
some comments and every element it does not know. The patched version

- does not touch files without changes,
- carries only the changed values, controls and templates over into the existing
  text and leaves everything else byte for byte as it was,
- writes in the encoding the file declares (the original garbled umlauts),
- keeps a `.bak` copy if a file was changed outside the editor in the meantime.

The code for that is in [`patch/src/`](patch/src/). `IncludeNode.java` in there is
based on the decompiled original class and therefore remains subject to Brad
Townsend's terms.

[`build/patch-jar.sh`](build/patch-jar.sh) compiles these classes, replaces exactly those **seven bytes**
`0x5C` (`\`) with `0x2F` (`/`), changes **one more byte** in the TGA reader so that
the footer is no longer required (`ifne` → `ifge`), and afterwards removes the orphaned JAR signature,
because otherwise the JVM rejects the modified classes. Forward slashes work just
as well on Windows – the patched JAR therefore stays usable on both platforms.
The script checks the SHA-256 of the original beforehand and verifies every byte
before writing, so it aborts instead of blindly patching a different JAR version.

The original `daoced.jar` stays unchanged in the repository and is never
overwritten.

## Building it yourself

Requirements: `bash`, `curl`, `zip`, `unzip`, `tar`, a `java` on the PATH
(only for Launch4j) and about 1 GB of disk space.

```bash
./build/build-all.sh
```

On the first run this downloads the tools into `packaging/downloads/`
(Temurin 21 JREs, `appimagetool`, Launch4j; ~440 MB in total) and puts the
finished packages into `dist/`. Individual steps:

```bash
./build/fetch-deps.sh       # get the tools (skips what is already there)
./build/patch-jar.sh        # daoced.jar -> build/out/daoced-patched.jar
./build/build-appimage.sh   # dist/DAoCED-x86_64.AppImage
./build/build-windows.sh    # dist/DAoCED-Windows-x64.zip
```

`packaging/AppDir/` and `packaging/DAoCED-Windows/` are regenerated from scratch
on every run – do not maintain anything in them by hand.

## Publishing a release

A tag of the form `v*` builds both packages and creates a GitHub release:

```bash
git tag v1.80.1
git push origin v1.80.1
```

Alternatively the workflow can be started without a tag under
*Actions → Release → Run workflow* (it then only builds, without publishing).

## Layout

```
daoced.jar              original by Brad Townsend, unchanged
data/ help/ icons/      program data from the original distribution
images/ bounds.dat
daoced.bat              launcher for a locally installed Java
build/                  build scripts
packaging/              AppRun, .desktop, icons, Launch4j template, README
.github/workflows/      release automation
```

## License & rights

The build scripts and packaging files in this repository are under the
[MIT license](LICENSE).

That does **not** apply to the editor itself: `daoced.jar` as well as the
contents of `data/`, `help/`, `icons/` and `images/` come from Brad Townsend's
original distribution and are subject to his terms – see
<https://www.bradtownsend.com/daoced/>. They are passed on here unchanged so the
packages work without a separate download. Should the author not want them
redistributed, I will remove them on request.

The bundled Java runtime is [Eclipse Temurin](https://adoptium.net/)
(GPLv2 with Classpath Exception).

*Dark Age of Camelot* is a trademark of Electronic Arts / Broadsword Online
Games. This project is not affiliated with them.

## If you like my work you can

[![Buy me a coffee](https://img.buymeacoffee.com/button-api/?text=Buy%20me%20a%20coffee&emoji=☕&slug=tokajer&button_colour=1e4c7a&font_colour=ffffff&font_family=Inter&outline_colour=ffffff&coffee_colour=FFDD00)](https://www.buymeacoffee.com/tokajer)