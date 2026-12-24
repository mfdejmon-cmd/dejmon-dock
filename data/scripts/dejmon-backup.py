#!/usr/bin/env python3

import os
import stat
import time
import sys
import zipfile
import subprocess
import tempfile
from pathlib import Path
from datetime import datetime

CONFIG = Path(os.environ.get(
    "XDG_CONFIG_HOME", str(Path.home() / ".config")
))
DCONF = "/net/launchpad/plank/"

def backup(destination):
    destination = Path(destination).expanduser()

    settings = subprocess.check_output(
        ["dconf", "dump", DCONF]
    )

    fd, temporary = tempfile.mkstemp(
        prefix=".dejmon-backup-",
        dir=destination.parent
    )
    os.close(fd)

    try:
        with zipfile.ZipFile(
            temporary, "w", zipfile.ZIP_DEFLATED
        ) as archive:
            archive.writestr("settings.dconf", settings)
            archive.writestr(
                "format.txt", "Dejmon Dock Backup 1\n"
            )

            for name in ("plank", "dejmon-dock"):
                root = CONFIG / name
                if not root.is_dir():
                    continue

                for directory, folders, files in os.walk(root):
                    folders[:] = [
                        f for f in folders
                        if not (Path(directory) / f).is_symlink()
                    ]


                    archive.writestr(
                        "config/" + str(Path(directory).relative_to(CONFIG)) + "/",
                        ""
                    )

                    for filename in files:
                        path = Path(directory) / filename
                        if path.is_file() and not path.is_symlink():
                            archive.write(
                                path,
                                "config/" + str(path.relative_to(CONFIG))
                            )

        with zipfile.ZipFile(temporary) as archive:
            if archive.testzip() is not None:
                raise RuntimeError("Poškozený archiv")

        os.replace(temporary, destination)
        print("Záloha vytvořena:", destination)

    finally:
        Path(temporary).unlink(missing_ok=True)


def validate(source, staging):
    with zipfile.ZipFile(source) as archive:
        entries = archive.infolist()

        if len(entries) > 20000:
            raise ValueError("Příliš mnoho položek")

        if sum(e.file_size for e in entries) > 268435456:
            raise ValueError("Archiv je příliš velký")

        names = set()

        for entry in entries:
            name = entry.filename
            parts = name.rstrip("/").split("/")

            if (
                name.startswith("/")
                or any(p in ("", ".", "..") for p in parts)
                or "\\" in name
                or name in names
                or stat.S_ISLNK(entry.external_attr >> 16)
            ):
                raise ValueError("Nepovolená položka: " + name)

            names.add(name)

            if name in ("settings.dconf", "format.txt"):
                continue

            if (
                len(parts) < 2
                or parts[0] != "config"
                or parts[1] not in ("plank", "dejmon-dock")
            ):
                raise ValueError("Neznámá položka: " + name)

        if archive.read("format.txt") != b"Dejmon Dock Backup 1\n":
            raise ValueError("Nepodporovaný formát zálohy")

        if archive.testzip() is not None:
            raise ValueError("Poškozený archiv")

        archive.read("settings.dconf")
        archive.extractall(staging)


def restore(source):
    CONFIG.mkdir(parents=True, exist_ok=True)

    safety_dir = CONFIG / "dejmon-dock-backups"
    safety_dir.mkdir(mode=0o700, exist_ok=True)

    safety = safety_dir / (
        "Pred-obnovou-" +
        datetime.now().strftime("%Y%m%d-%H%M%S-%f") +
        ".zip"
    )

    with tempfile.TemporaryDirectory(
        prefix=".dejmon-restore-", dir=CONFIG
    ) as temporary:
        root = Path(temporary)
        staging = root / "new"
        previous = root / "previous"
        staging.mkdir()
        previous.mkdir()

        validate(source, staging)
        backup(safety)

        old_settings = subprocess.check_output(
            ["dconf", "dump", DCONF]
        )

        moved = []
        installed = []

        try:
            for name in ("plank", "dejmon-dock"):
                current = CONFIG / name
                incoming = staging / "config" / name

                if current.exists() or current.is_symlink():
                    current.rename(previous / name)
                    moved.append(name)

                if incoming.exists():
                    incoming.rename(current)
                    installed.append(name)

            subprocess.run(
                ["dconf", "reset", "-f", DCONF],
                check=True
            )
            subprocess.run(
                ["dconf", "load", DCONF],
                input=(staging / "settings.dconf").read_bytes(),
                check=True
            )

        except Exception:
            for name in installed:
                (CONFIG / name).rename(staging / ("failed-" + name))

            for name in moved:
                (previous / name).rename(CONFIG / name)

            subprocess.run(
                ["dconf", "reset", "-f", DCONF],
                check=True
            )
            subprocess.run(
                ["dconf", "load", DCONF],
                input=old_settings,
                check=True
            )
            raise

    print("Obnova dokončena.")
    print("Bezpečnostní záloha:", safety)


if __name__ == "__main__":
    try:

        if len(sys.argv) == 5 and sys.argv[1] == "restart":
            parent = int(sys.argv[2])
            executable = sys.argv[3]
            source = sys.argv[4]

            for attempt in range(300):
                if not Path(f"/proc/{parent}").exists():
                    break
                time.sleep(0.1)
            else:
                raise RuntimeError("Dock se nepodařilo ukončit")

            try:
                if source == "--reset-defaults":
                    with tempfile.TemporaryDirectory() as temporary:
                        empty = Path(temporary) / "defaults.zip"
                        with zipfile.ZipFile(empty, "w") as archive:
                            archive.writestr(
                                "format.txt", "Dejmon Dock Backup 1\n"
                            )
                            archive.writestr("settings.dconf", "")
                        restore(empty)
                elif source:
                    restore(source)
            except Exception as error:
                subprocess.Popen([
                    "zenity", "--error",
                    "--text=Obnova selhala: " + str(error)
                ])
            finally:
                subprocess.Popen(
                    [executable], start_new_session=True
                )

            sys.exit(0)

        if len(sys.argv) != 3:
            raise ValueError("Chybné parametry")

        action, filename = sys.argv[1:3]

        if action == "backup":
            backup(filename)

        elif action == "validate":
            with tempfile.TemporaryDirectory() as temporary:
                validate(filename, Path(temporary))
            print("Záloha je platná.")

        elif action == "restore":
            restore(filename)

        else:
            raise ValueError("Neznámá operace")

    except Exception as error:
        print("Chyba:", error, file=sys.stderr)
        sys.exit(1)
