# DAoC UI Editor – Linux- und Windows-Pakete

Fertige, portable Pakete des **DAoC User Interface Editor v1.80** für Linux
(AppImage) und Windows (portables ZIP). Beide bringen eine eigene Java-Runtime
mit, eine Java-Installation ist also **nicht** nötig.

> ### Der Editor stammt nicht von mir
>
> Der DAoC UI Editor wurde von **Brad Townsend** entwickelt und wird auf
> **<https://www.bradtownsend.com/daoced/>** veröffentlicht. Dieses Repository
> enthält **keine** eigene Version des Editors – es verpackt lediglich die
> Original-`daoced.jar` so, dass sie auf heutigem Linux und Windows ohne
> vorinstalliertes Java startet. Aller Dank für das Programm gebührt ihm.
>
> Bitte lade die Originalversion und aktuelle Neuigkeiten direkt bei ihm:
> <https://www.bradtownsend.com/daoced/>

## Download

Die fertigen Pakete liegen unter
[Releases](../../releases/latest):

| Datei | Plattform | Nutzung |
|-------|-----------|---------|
| `DAoCED-x86_64.AppImage` | Linux (x86_64) | ausführbar machen, doppelklicken |
| `DAoCED-Windows-x64.zip` | Windows (x64) | entpacken, `DAoCED.exe` starten |

Details zu Erststart, Spielverzeichnis-Erkennung und Fehlerbehebung stehen in
[packaging/LIESMICH.md](packaging/LIESMICH.md) (liegt jedem Release bei).

## Was an der Original-JAR geändert wurde

Die App ist von 2011 und rein für Windows gebaut. An sieben Stellen benutzt sie
einen Backslash als Pfadtrenner. Unter Linux ist `\` kein Trenner, sondern ein
gewöhnliches Zeichen im Dateinamen – entsprechend schlagen dort Pfadprüfungen
fehl (z. B. „Hintergrundbild muss einen korrekten Dateinamen beinhalten", weil
`images\background.jpg` nicht gefunden wird).

[`build/patch-jar.sh`](build/patch-jar.sh) ersetzt genau diese **sieben Bytes**
`0x5C` (`\`) durch `0x2F` (`/`) und entfernt anschließend die verwaiste
JAR-Signatur, weil die JVM sonst die geänderten Klassen ablehnt. Forward-Slashes
funktionieren unter Windows genauso – die gepatchte JAR bleibt also auf beiden
Plattformen brauchbar. Das Skript prüft vorab die SHA-256 des Originals und
verifiziert jedes Byte vor dem Schreiben, bricht also ab, statt bei einer
anderen JAR-Version blind hineinzuschreiben.

Die Original-`daoced.jar` liegt unverändert im Repository und wird nie
überschrieben.

## Selbst bauen

Voraussetzungen: `bash`, `curl`, `zip`, `unzip`, `tar`, ein `java` im PATH
(nur für Launch4j) und ca. 1 GB Plattenplatz.

```bash
./build/build-all.sh
```

Das lädt beim ersten Mal die Werkzeuge nach `packaging/downloads/`
(Temurin-21-JREs, `appimagetool`, Launch4j; zusammen ~440 MB) und legt die
fertigen Pakete in `dist/` ab. Einzelschritte:

```bash
./build/fetch-deps.sh       # Werkzeuge holen (überspringt Vorhandenes)
./build/patch-jar.sh        # daoced.jar -> build/out/daoced-patched.jar
./build/build-appimage.sh   # dist/DAoCED-x86_64.AppImage
./build/build-windows.sh    # dist/DAoCED-Windows-x64.zip
```

`packaging/AppDir/` und `packaging/DAoCED-Windows/` werden bei jedem Lauf
komplett neu erzeugt – dort nichts von Hand pflegen.

## Release veröffentlichen

Ein Tag der Form `v*` baut beide Pakete und legt einen GitHub-Release an:

```bash
git tag v1.80.1
git push origin v1.80.1
```

Alternativ lässt sich der Workflow unter *Actions → Release → Run workflow*
auch ohne Tag starten (baut dann nur, ohne zu veröffentlichen).

## Aufbau

```
daoced.jar              Original von Brad Townsend, unverändert
data/ help/ icons/      Programmdaten aus der Originalverteilung
images/ bounds.dat
daoced.bat              Starter für ein lokal installiertes Java
build/                  Bau-Skripte
packaging/              AppRun, .desktop, Icons, Launch4j-Vorlage, LIESMICH
.github/workflows/      Release-Automatik
```

## Lizenz & Rechte

Die Bau-Skripte und Verpackungsdateien in diesem Repository stehen unter der
[MIT-Lizenz](LICENSE).

Das gilt **nicht** für den Editor selbst: `daoced.jar` sowie die Inhalte von
`data/`, `help/`, `icons/` und `images/` stammen aus der Originalverteilung von
Brad Townsend und unterliegen dessen Bedingungen – siehe
<https://www.bradtownsend.com/daoced/>. Sie werden hier unverändert
weitergegeben, damit die Pakete ohne separaten Download funktionieren. Sollte
der Autor die Weitergabe nicht wünschen, entferne ich sie auf Zuruf.

Die mitgelieferte Java-Runtime ist [Eclipse
Temurin](https://adoptium.net/) (GPLv2 mit Classpath Exception).

*Dark Age of Camelot* ist eine Marke von Electronic Arts bzw. Broadsword
Online Games. Dieses Projekt steht in keiner Verbindung zu ihnen.


## If you like my work you can

[![Buy me a coffee](https://img.buymeacoffee.com/button-api/?text=Buy%20me%20a%20coffee&emoji=☕&slug=tokajer&button_colour=1e4c7a&font_colour=ffffff&font_family=Inter&outline_colour=ffffff&coffee_colour=FFDD00)](https://www.buymeacoffee.com/tokajer)
