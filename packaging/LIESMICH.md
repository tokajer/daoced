# DAoC UI Editor v1.80 – plattformübergreifende Pakete

> **Der Editor stammt von Brad Townsend**, veröffentlicht unter
> <https://www.bradtownsend.com/daoced/>. Diese Pakete verpacken lediglich
> seine Original-`daoced.jar` so, dass sie auf heutigem Linux und Windows ohne
> vorinstalliertes Java startet. Aller Dank für das Programm gebührt ihm –
> Originalversion und Neuigkeiten bitte direkt dort holen.

Die Original-App ist eine Java-Swing-Anwendung (`daoced.jar`, Hauptklasse
`daoc.editor.Main`). Sie läuft auf modernem Java unverändert. Diese Pakete
bündeln eine Java-Runtime mit, sodass **keine Java-Installation nötig** ist.

## Ergebnisse

| Datei | Plattform | Nutzung |
|-------|-----------|---------|
| `DAoCED-x86_64.AppImage` | Linux (x86_64) | Ausführbar machen und doppelklicken |
| `DAoCED-Windows-x64.zip` | Windows (x64) | Entpacken, `DAoCED.exe` doppelklicken |

Beide enthalten die **Eclipse Temurin 21 JRE** (LTS).

### Linux
```bash
chmod +x DAoCED-x86_64.AppImage
./DAoCED-x86_64.AppImage
```
Beim ersten Start werden Programmdaten nach `~/.local/share/daoced` kopiert
(dort landen auch `settings.ini` und `log.txt`), weil der AppImage-Mount
schreibgeschützt ist. Braucht FUSE; ohne FUSE:
`./DAoCED-x86_64.AppImage --appimage-extract-and-run`.

Ebenfalls beim ersten Start sucht `AppRun` die DAoC-Installation und trägt sie
als `GameDir`/`CustomDir` in die `settings.ini` ein. Durchsucht werden – in
dieser Reihenfolge – `$DAOCED_GAME_DIR`, Wine-/Proton-Prefixe unter
`~/Games/*/drive_c/…`, `~/.wine`, `~/.local/share/wineprefixes/*`, die nativen
Ordner `~/Games/DarkAgeofCamelot` bzw. `~/Games/*/Dark Age of Camelot` und
zuletzt die Steam-Bibliotheken aus `libraryfolders.vdf`. Als gültig zählt ein
Ordner, der `ui/uimain.xml` **und** `ui/atlantis` enthält – genau das prüft die
App in `Settings.validateGameDir()`. Symlinks werden aufgelöst.

Wird nichts gefunden, bleibt `GameDir` leer und die App fragt wie gehabt im
Einstellungs-Dialog nach. Vorgeben lässt sich der Pfad mit
```bash
DAOCED_GAME_DIR="/pfad/zu/Dark Age of Camelot" ./DAoCED-x86_64.AppImage
```
Ein einmal gesetztes `GameDir` wird nie wieder überschrieben – Änderungen über
„Programm → Spielverzeichnis" bleiben also erhalten.

### Windows
ZIP an einen Ort **mit Schreibrechten** entpacken (Desktop/Dokumente, **nicht**
`C:\Programme`). Dann `DAoCED.exe` (oder `DAoCED.bat`) starten. Beim ersten Mal
ggf. SmartScreen → „Weitere Informationen" → „Trotzdem ausführen" (unsigniert).
`settings.ini`/`log.txt` werden im Ordner abgelegt.

## Neu bauen

Beide Pakete auf einmal:

```bash
./build/build-all.sh
```

Das lädt beim ersten Mal die Werkzeuge nach `packaging/downloads/`
(Temurin-21-JREs, `appimagetool`, Launch4j; ~440 MB) und legt die Ergebnisse in
`dist/` ab. Einzelschritte:

```bash
./build/fetch-deps.sh       # Werkzeuge holen (überspringt Vorhandenes)
./build/patch-jar.sh        # daoced.jar -> build/out/daoced-patched.jar
./build/build-appimage.sh   # dist/DAoCED-x86_64.AppImage
./build/build-windows.sh    # dist/DAoCED-Windows-x64.zip
```

`packaging/AppDir/` und `packaging/DAoCED-Windows/` werden dabei jedes Mal
komplett neu erzeugt – dort nichts von Hand pflegen. Handgepflegt sind nur
`packaging/AppRun`, `daoced.desktop`, `daoced.png`, `daoced.ico`, `DAoCED.bat`,
`LIESMICH.txt` und `launch4j-daoced.xml.in`.

Der JAR-Patch ist reproduzierbar: zwei Läufe ergeben dieselbe Prüfsumme.

## Fehlerbehebung: „Hintergrundbild muss einen korrekten Dateinamen beinhalten"

Ursache: Der eingebaute Standardwert für das Hintergrundbild war
`images\background.jpg` mit **Windows-Backslash**. Unter Linux ist `\` kein
Pfadtrenner, deshalb schlug die Datei-Prüfung fehl und der Einstellungs-Dialog
ließ sich nicht schließen.

Behebung: In der mitgelieferten `daoced.jar` wurde dieser Standardwert auf
`images/background.jpg` (Forward-Slash, funktioniert unter Linux **und** Windows)
geändert (1 Byte). Dabei wurde die verwaiste JAR-Signatur entfernt
(`META-INF/SUN_MICR.RSA`), damit die JVM die geänderte Klasse lädt. Quelle des
Patches: `packaging/daoced-patched.jar`.

### Der Einstellungs-Dialog beim Start
Der Dialog erscheint absichtlich, solange kein gültiges **Spielverzeichnis**
(DAoC-Installation) gesetzt ist. Du kannst einfach auf **OK** klicken, um
in die App zu gelangen (sie lädt dann das Standardprojekt `data/`). Wenn du DAoC
installiert hast, trage das Verzeichnis unter „Programm → Spielverzeichnis" ein –
dann verschwindet der Dialog bei künftigen Starts. Wird die Installation beim
ersten Start automatisch gefunden (siehe oben), erscheint der Dialog gar nicht.

## Fehlerbehebung: Datei-Dialoge öffnen leere Dummy-Pfade

Ursache: Frühere AppImages enthielten unter `usr/share/daoced/ui/` ein
**erfundenes Spielverzeichnis** – eine Kopie von `data/` plus einem leeren
`atlantis/`-Ordner. `AppRun` kopierte es bei jedem Start nach
`~/.local/share/daoced/ui`. Damit bestand `Settings.validateGameDir()`, die App
hielt `~/.local/share/daoced` für die DAoC-Installation, und „Laden" /
„Speichern unter" öffneten `~/.local/share/daoced/ui/atlantis` – einen leeren
Attrappen-Pfad. Der Einstellungs-Dialog blieb dadurch zwar aus, dafür fand die
App nie die echten UI-Dateien.

Behebung: Die Attrappe ist aus dem Payload entfernt. Stattdessen sucht `AppRun`
die echte Installation und trägt sie in die `settings.ini` ein (siehe
„Linux" oben). Ein bereits angelegtes Attrappen-`ui/` in
`~/.local/share/daoced` wird beim nächsten Start automatisch gelöscht – aber
nur, wenn es wirklich die Attrappe ist (Prüfung: `ui/uimain.xml` identisch mit
dem 42-Byte-Stub `data/uimain.xml` **und** `ui/atlantis` leer).

> Hinweis: `packaging/DAoCED-Windows/ui/` enthält dieselbe Attrappe. Unter
> Windows fällt das weniger auf (dort liegt der Ordner neben der EXE), das
> Windows-ZIP ist hier aber noch nicht angefasst worden.

## Getestet
- **Linux:** AppImage gestartet, Fenster geöffnet, `~/.local/share/daoced`
  befüllt, `log.txt` geschrieben. Erststart mit frischem `XDG_DATA_HOME`
  geprüft: Spielverzeichnis wurde erkannt, `GameDir`/`CustomDir` gesetzt, das
  echte `ui/custom`-Projekt automatisch geladen, kein Einstellungs-Dialog.
- **Windows:** Unter Wine geprüft – gebündelte JRE läuft, `DAoCED.exe` startet
  `javaw.exe -jar daoced.jar`, `log.txt` wird geschrieben.
