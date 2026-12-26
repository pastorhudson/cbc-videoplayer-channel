"""Run the release ZIP, then exercise its SceneGraph UI with an offline feed."""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
CLI = HERE / "node_modules/.bin/brs-cli"


def run(package, marker):
    with tempfile.TemporaryFile() as log:
        proc = subprocess.Popen([CLI, package], stdout=log, stderr=subprocess.STDOUT,
                                start_new_session=True)
        try:
            deadline = time.monotonic() + 30
            while time.monotonic() < deadline:
                time.sleep(0.25)
                output = os.pread(log.fileno(), 131072, 0).decode(errors="replace")
                if proc.poll() is not None or "CBC_SMOKE_FAIL" in output:
                    break
                if marker in output:
                    print("PASS:", marker, flush=True)
                    return
            print(output[-6000:], file=sys.stderr)
            raise SystemExit("Simulator did not reach " + marker)
        finally:
            if proc.poll() is None:
                os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()


def video(title):
    return dict(title=title, id=title, thumbnail="pkg:/images/cbc-mark.png",
                releaseDate="2026-12-20T10:00:00-05:00",
                content=dict(duration=4259, videos=[dict(url="https://example.invalid/video.mpd")]))


def fixture(original, target):
    feed = dict(liveFeeds=[video("Live Stream")],
                movies=[video("Sunday"), video("Sunday Message"), video("Live Stream Offline")])
    with ZipFile(original) as source, ZipFile(target, "w") as dest:
        for name in source.namelist():
            data = source.read(name)
            if name == "source/main.brs":
                before, sep, _ = data.decode().partition("' Create URL transfer object")
                if not sep:
                    raise SystemExit("Update smoke fixture injection point")
                data = (before + 'screen.show()\nscene.feed = ' + json.dumps(feed) +
                        '\nwhile true\nmsg = wait(1000, m.port)\nend while\nend sub\n').encode()
            elif name == "components/MainScene.brs":
                checks = """
    if m.videoList.content.getChildCount() <> 3 or m.rows[0].count() <> 3
        print "CBC_SMOKE_FAIL shelves"
        return
    end if
    updateInfoPanel([1, 0])
    if m.title.text <> "Sunday Message" or selectedVideo([2, 0]).title <> "Sunday"
        print "CBC_SMOKE_FAIL selection"
        return
    end if
    print "CBC_SMOKE_OK"
"""
                data = data.replace(b'm.top.signalBeacon("AppLaunchComplete")', checks.encode(), 1)
            dest.writestr(name, data)


if __name__ == "__main__":
    package = Path(sys.argv[1]).resolve()
    run(package, "MainScene - init()")
    with tempfile.TemporaryDirectory() as tmp:
        offline = Path(tmp) / "fixture.zip"
        fixture(package, offline)
        run(offline, "CBC_SMOKE_OK")
