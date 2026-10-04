#!/usr/bin/env python3
"""Offer a PNG on the Wayland clipboard as image/png AND a file URI.

wl-copy can only advertise one MIME type. Electron apps (Obsidian, Discord,
Slack) on ozone/wayland often ignore an image/png-only offer, so Ctrl+V does
nothing. Pasting into a GTK/Qt document and copying again works because those
apps re-offer text/uri-list (a file) plus PNG.

This helper uses GTK4 so both types are advertised. text/plain is intentionally
omitted — Electron would paste the path as text instead of attaching the image.

A Gtk.Window is created so GTK has a display connection, but it is never
presented (no mapped surface, no focus steal).
"""
from __future__ import annotations

import os
import select
import signal
import subprocess
import sys
import time
from pathlib import Path

APP_ID = "dev.hyprgruv.clipboard-image"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))
PID_FILE = RUNTIME / "hyprgruv-clipboard-image.pid"
CLIP_FILE = RUNTIME / "hyprgruv-clipboard.png"


def kill_previous() -> None:
    try:
        old = int(PID_FILE.read_text().strip())
    except (FileNotFoundError, ValueError):
        return
    if old <= 0 or old == os.getpid():
        return
    try:
        os.kill(old, signal.SIGTERM)
    except ProcessLookupError:
        pass
    else:
        for _ in range(20):
            try:
                os.kill(old, 0)
            except ProcessLookupError:
                break
            time.sleep(0.025)
    try:
        PID_FILE.unlink()
    except FileNotFoundError:
        pass


def fallback_wlcopy(path: Path) -> None:
    with path.open("rb") as fh:
        subprocess.Popen(["wl-copy", "--type", "image/png"], stdin=fh)


def run_gtk(path: Path, ready_w: int | None) -> None:
    import gi

    gi.require_version("Gtk", "4.0")
    from gi.repository import Gdk, Gio, GLib, Gtk

    png = path.read_bytes()
    uri = path.resolve().as_uri() + "\r\n"
    gnome = f"copy\n{path.resolve().as_uri()}\n"

    def signal_ready() -> None:
        if ready_w is None:
            return
        try:
            os.write(ready_w, b"1")
            os.close(ready_w)
        except OSError:
            pass

    def on_activate(app: Gtk.Application) -> None:
        win = Gtk.Window(application=app)
        win.set_decorated(False)
        win.set_default_size(1, 1)
        display = Gdk.Display.get_default()
        if display is None:
            signal_ready()
            app.quit()
            return
        clipboard = display.get_clipboard()
        clipboard.set_content(
            Gdk.ContentProvider.new_union(
                [
                    Gdk.ContentProvider.new_for_bytes("image/png", GLib.Bytes.new(png)),
                    Gdk.ContentProvider.new_for_bytes(
                        "text/uri-list", GLib.Bytes.new(uri.encode())
                    ),
                    Gdk.ContentProvider.new_for_bytes(
                        "x-special/gnome-copied-files", GLib.Bytes.new(gnome.encode())
                    ),
                ]
            )
        )
        signal_ready()

        def still_ours() -> bool:
            if not clipboard.is_local():
                app.quit()
                return False
            return True

        GLib.timeout_add(400, still_ours)

    app = Gtk.Application(
        application_id=APP_ID,
        flags=Gio.ApplicationFlags.NON_UNIQUE,
    )
    app.connect("activate", on_activate)

    def handle_term(_signum, _frame) -> None:
        app.quit()

    signal.signal(signal.SIGTERM, handle_term)
    signal.signal(signal.SIGINT, handle_term)
    app.run(None)


def daemonize_and_wait(ready_timeout_s: float = 5.0) -> int | None:
    """Return ready_w in the daemon; None in the original process after wait.

    Original process blocks until the daemon has set the clipboard (or timeout),
    then exits. Daemon continues in this interpreter.
    """
    ready_r, ready_w = os.pipe()
    first = os.fork()
    if first > 0:
        os.close(ready_w)
        # Reap the intermediate child, then wait for GTK to own the clipboard.
        os.waitpid(first, 0)
        readable, _, _ = select.select([ready_r], [], [], ready_timeout_s)
        if readable:
            os.read(ready_r, 1)
        os.close(ready_r)
        os._exit(0)

    os.close(ready_r)
    os.setsid()
    if os.fork() > 0:
        os._exit(0)

    os.chdir("/")
    devnull = os.open("/dev/null", os.O_RDWR)
    os.dup2(devnull, 0)
    os.dup2(devnull, 1)
    os.dup2(devnull, 2)
    if devnull > 2:
        os.close(devnull)
    return ready_w


def main(argv: list[str]) -> int:
    foreground = False
    args: list[str] = []
    for a in argv[1:]:
        if a in ("-f", "--foreground"):
            foreground = True
        else:
            args.append(a)
    if len(args) != 1:
        print("Usage: clipboard-image.py [--foreground] <image.png>", file=sys.stderr)
        return 2

    src = Path(args[0]).expanduser()
    if not src.is_file():
        print(f"clipboard-image: not a file: {src}", file=sys.stderr)
        return 1

    kill_previous()

    if src.resolve() != CLIP_FILE.resolve():
        CLIP_FILE.write_bytes(src.read_bytes())
        path = CLIP_FILE
    else:
        path = src.resolve()

    if not path.read_bytes():
        print("clipboard-image: empty image", file=sys.stderr)
        return 1

    ready_w: int | None = None
    if not foreground:
        ready_w = daemonize_and_wait()

    PID_FILE.write_text(str(os.getpid()) + "\n")
    try:
        run_gtk(path, ready_w)
    except Exception:
        fallback_wlcopy(path)
        if ready_w is not None:
            try:
                os.write(ready_w, b"1")
                os.close(ready_w)
            except OSError:
                pass
    finally:
        try:
            if PID_FILE.read_text().strip() == str(os.getpid()):
                PID_FILE.unlink()
        except (FileNotFoundError, ValueError, OSError):
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
