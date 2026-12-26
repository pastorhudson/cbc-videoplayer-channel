"""Weekly checks for CBC Roku certification links. No dashboard credentials needed."""
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta
import json
import os
from urllib.request import Request, urlopen
from time import sleep
from xml.etree import ElementTree

FEED = "https://roku.cbcfamily.church/rokufeed"
SERVICE = "cce56ba1122f3a73011f3a66b41a03ad"
MESSAGE = "8cd8a812e36904cbc673a90e180216c5"


def read(url):
    if not url.startswith("https://"):
        raise ValueError("Expected HTTPS")
    for attempt in range(3):
        try:
            with urlopen(Request(url, headers={"User-Agent": "CBC-Roku-Monitor/1.0"}), timeout=20) as response:
                return response.read(8_000_000)
        except OSError:
            if attempt == 2:
                raise
            sleep(2 ** attempt)


def manifest(url):
    root = ElementTree.fromstring(read(url))
    if root.tag.split("}")[-1] != "MPD" or root.find(".//{*}Representation") is None:
        raise ValueError("Missing DASH representations")


def check():
    problems = []
    for kind in ("MOVIE", "EPISODE", "SERIES", "LIVEFEED"):
        key = "ROKU_" + kind + "_UNTIL"
        value = os.getenv(key)
        if not value:
            problems.append(f"Set {key} to the dashboard Valid until date (YYYY-MM-DD).")
            continue
        try:
            if date.fromisoformat(value) <= date.today() + timedelta(days=30):
                problems.append(f"Renew {kind} in Roku and update {key} (currently {value}).")
        except ValueError:
            problems.append(f"Invalid date in {key}.")
    try:
        data = json.loads(read(FEED))
        items = {m['id']: m for m in data['movies']}
        live = data['liveFeeds'][0]
    except Exception as error:
        return problems + [f"Roku feed or live entry unavailable ({type(error).__name__} {getattr(error, 'code', '')})."]
    if live.get('id') != 'cbctest3':
        problems.append("Dashboard live ID cbctest3 changed.")
    targets = {"live": live, "movie": items.get(SERVICE), "episode": items.get(MESSAGE)}
    for kind, suffix in [('movie', ''), ('episode', ' Message')]:
        item = targets[kind]
        if not item or item.get('title') != 'Christmas with God - Week 3' + suffix:
            problems.append(f"Check {kind} ID and series-christmas-with-god membership.")
    def probe(pair):
        kind, item = pair
        try:
            manifest(item['content']['videos'][0]['url'])
            print(f"PASS {kind} DASH")
        except Exception as error:
            return f"{kind} manifest missing or invalid ({type(error).__name__} {getattr(error, 'code', '')})."
    with ThreadPoolExecutor(max_workers=3) as pool:
        problems.extend(p for p in pool.map(probe, targets.items()) if p)
    return problems


if __name__ == "__main__":
    errors = check()
    for error in errors:
        print("- " + error)
    raise SystemExit(bool(errors))
