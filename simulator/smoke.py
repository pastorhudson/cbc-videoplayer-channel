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
                movies=[video("Sunday"), video("Sunday Message"), video("Live Stream Offline"),
                        video("Christmas with God - Week 10"),
                        video("Christmas with God - Week 2"),
                        video("Christmas with God - Week 2 - Message"),
                        dict(video("Another title"), series="Hope", week=1)])
    with ZipFile(original) as source, ZipFile(target, "w") as dest:
        for name in source.namelist():
            data = source.read(name)
            if name == "source/main.brs":
                before, sep, remainder = data.decode().partition("' Create URL transfer object")
                if not sep:
                    raise SystemExit("Update smoke fixture injection point")
                data = (before + 'scene.launchArgs = {mediaType: "movie", contentId: "Sunday"}\nscreen.show()\nscene.feed = ' + json.dumps(feed) +
                        '\nwhile true\nmsg = wait(1000, m.port)\nend while\nend sub\n' + remainder.partition("\nend sub")[2]).encode()
            elif name in ("components/CBCVideo.xml", "components/CBCRowList.xml"):
                data = data.replace(b'</interface>', b'<function name="onKeyEvent"/></interface>')
            elif name == "components/MainScene.brs":
                checks = """
    if m.videoList.content.getChildCount() <> 4 or m.rows[0].count() <> 3
        print "CBC_SMOKE_FAIL shelves"
        return
    end if
    updateInfoPanel([1, 0])
    if m.title.text <> "Sunday Message" or selectedVideo([2, 0]).title <> "Sunday"
        print "CBC_SMOKE_FAIL selection"
        return
    end if
    if m.rows[3].count() <> 2 or m.rows[3][1].badge <> "1 week"
        print "CBC_SMOKE_FAIL series metadata"
        return
    end if
    originalList = m.videoList
    originalContent = originalList.content
    activateCard([3, 0])
    if originalList.visible or not originalList.content.isSameNode(originalContent) or not m.videoList.visible
        print "CBC_SMOKE_FAIL preserved list"
        return
    end if
    if m.rows.count() <> 2 or m.videoList.content.getChild(0).title <> "Week 2"
        print "CBC_SMOKE_FAIL week order"
        return
    end if
    if m.rows[0].count() <> 2 or not isMessage(selectedVideo([0, 0])) or isMessage(selectedVideo([0, 1]))
        print "CBC_SMOKE_FAIL pairing"
        return
    end if
    if m.rows[1].count() <> 1 or not m.videoList.handleBack or m.top.backExitsScene
        print "CBC_SMOKE_FAIL series navigation"
        return
    end if
    activateCard([0, 0])
    if not m.videoPlayer.visible or not m.videoPlayer.handleBack
        print "CBC_SMOKE_FAIL player navigation"
        return
    end if
    m.videoPlayer.callFunc("onKeyEvent", "back", true)
    if m.videoPlayer.visible or m.collection = invalid or m.top.backExitsScene
        print "CBC_SMOKE_FAIL player to series"
        return
    end if
    m.videoList.callFunc("onKeyEvent", "back", true)
    if m.collection <> invalid or m.videoList.handleBack or not m.top.backExitsScene
        print "CBC_SMOKE_FAIL return"
        return
    end if
    if not originalList.visible or not originalList.isSameNode(m.videoList) or m.seriesList.visible
        print "CBC_SMOKE_FAIL list reuse"
        return
    end if
    if m.title.text <> "Christmas with God" or m.rows.count() <> 4
        print "CBC_SMOKE_FAIL restore"
        return
    end if
    m.top.lowMemory = true
    updateInfoPanel([1, 0])
    if m.thumbnailPoster.uri <> ""
        print "CBC_SMOKE_FAIL memory pressure"
        return
    end if
    m.top.lowMemory = false
    refreshPreview()
    if m.thumbnailPoster.uri <> "pkg:/images/cbc-mark.png"
        print "CBC_SMOKE_FAIL preview recovery"
        return
    end if
    if resolveLink("livefeed", "Live Stream").video.title <> "Live Stream" or resolveLink("movie", "Sunday").video.title <> "Sunday"
        print "CBC_SMOKE_FAIL direct links"
        return
    end if
    if resolveLink("series", "series-christmas-with-god").video.title <> "Christmas with God - Week 10"
        print "CBC_SMOKE_FAIL latest week"
        return
    end if
    if resolveLink("episode", "Christmas with God - Week 2").video.title <> "Christmas with God - Week 2"
        print "CBC_SMOKE_FAIL episode"
        return
    end if
    if resolveLink("movie", "Live Stream") <> invalid or resolveLink("movie", "expired") <> invalid or resolveLink("unknown", "Sunday") <> invalid
        print "CBC_SMOKE_FAIL invalid link"
        return
    end if
    if resolveLink("movie", "latest-message").video.id <> "Sunday Message" or resolveLink("movie", "latest-service").video.id <> "Sunday"
        print "CBC_SMOKE_FAIL archive aliases"
        return
    end if
    if resolveLink("livefeed", "cbc-live").video.id <> "Live Stream" or resolveLink("series", "current-series").video.id <> "Christmas with God - Week 10"
        print "CBC_SMOKE_FAIL live or series alias"
        return
    end if
    if m.testPlayed <> "Sunday"
        print "CBC_SMOKE_FAIL cold launch"
        return
    end if
    m.top.inputData = {mediaType: "livefeed", contentID: "Live Stream"}
    if m.testPlayed <> "Live Stream"
        print "CBC_SMOKE_FAIL warm launch"
        return
    end if
    activateCard([3, 0])
    processDeepLink({mediaType: "movie", contentId: "expired"})
    if m.collection <> invalid
        print "CBC_SMOKE_FAIL home fallback"
        return
    end if
    activateCard([2, 0])
    m.videoPlayer.callFunc("onKeyEvent", "back", true)
    if m.videoPlayer.visible or not m.top.backExitsScene or onKeyEvent("back", true)
        print "CBC_SMOKE_FAIL player to home"
        return
    end if
    print "CBC_SMOKE_OK"
"""
                data = data.replace(b'm.videoPlayer.control = "play"', b"' offline fixture")
                # Capture playback requests without accessing the network.
                data = data.replace(b'playContentDirectly(target.video)', b'm.testPlayed = target.video.title', 1)
                marker = b'print "Feed is invalid in onFeedChanged"'
                data = data.replace(b'    else\n        ' + marker, checks.encode() + b'    else\n        ' + marker, 1)
            dest.writestr(name, data)


if __name__ == "__main__":
    package = Path(sys.argv[1]).resolve()
    run(package, "MainScene - init()")
    with tempfile.TemporaryDirectory() as tmp:
        offline = Path(tmp) / "fixture.zip"
        fixture(package, offline)
        run(offline, "CBC_SMOKE_OK")
