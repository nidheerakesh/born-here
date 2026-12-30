"""Gets Godot and its two browser templates. The template archive is over a gigabyte, so only
the files that are needed are read out of it. Usage: fetch_godot.py 4.8-stable"""
import io
import os
import pathlib
import sys
import urllib.request
import zipfile

VERSION = sys.argv[1]
FROM = f"https://github.com/godotengine/godot/releases/download/{VERSION}/Godot_v{VERSION}_"


class Remote(io.RawIOBase):
    """A file on a web server, read in pieces."""

    def __init__(self, url):
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as r:
            self.url, self.size, self.at = r.url, int(r.headers["Content-Length"]), 0

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.at

    def seek(self, by, whence=0):
        self.at = by + (0, self.at, self.size)[whence]
        return self.at

    def readinto(self, into):
        n = min(len(into), self.size - self.at)
        if n <= 0:
            return 0
        ask = urllib.request.Request(self.url, headers={"Range": f"bytes={self.at}-{self.at + n - 1}"})
        with urllib.request.urlopen(ask) as r:
            data = r.read()
        into[: len(data)] = data
        self.at += len(data)
        return len(data)


def archive(name):
    return zipfile.ZipFile(io.BufferedReader(Remote(FROM + name), 4 << 20))


with archive("linux.x86_64.zip") as z:
    binary = pathlib.Path("/usr/local/bin/godot")
    binary.write_bytes(z.read(z.namelist()[0]))
    os.chmod(binary, 0o755)
to = pathlib.Path.home() / ".local/share/godot/export_templates" / VERSION.replace("-", ".")
to.mkdir(parents=True, exist_ok=True)
with archive("export_templates.tpz") as z:
    for name in ("version.txt", "web_nothreads_debug.zip", "web_nothreads_release.zip"):
        (to / name).write_bytes(z.read("templates/" + name))
