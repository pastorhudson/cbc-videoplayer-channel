# CBC Roku Channel

Watch Calvary Baptist Church’s live stream, archived worship services, messages, and specials on Roku.

## Download and test

Download the **CBCFamily-Roku-…zip** asset from [Releases](https://github.com/pastorhudson/cbc-videoplayer-channel/releases) or get a preview build from [GitHub Actions](https://github.com/pastorhudson/cbc-videoplayer-channel/actions/workflows/roku-release.yml). Upload the ZIP directly to a Roku in developer mode.

## Build locally

Run `python3 scripts/package_roku.py` from the repository root. The sideload package is written to `dist/CBCFamily-Roku-preview.zip`.

See [Packaging and releases](RELEASING.md) for version tags and release automation.

## Run without a Roku

Start Docker Desktop and run these commands from the repository root:

```sh
docker compose up --build -d roku
docker compose ps
```

[Open the simulator](http://localhost:6080/vnc.html?autoconnect=1&resize=scale). Click inside the screen to give it keyboard focus. Use the arrow keys and Enter to browse. The built-in package opens in Full HD. Double-click to leave fullscreen and use File → Open App Package to select a ZIP under `/packages` (the local `dist/` directory).

The container runs BRS Desktop for Linux AMD64 under Xvfb and streams its display through noVNC. Docker Desktop on Apple Silicon uses x86 emulation. Startup can be slower on an M-series Mac. If port 6080 is busy, set `ROKU_PORT=6081` in a local .env file and adjust the URL. Use `docker compose logs -f roku` to diagnose startup problems.

- After changing the channel, run the build/start command again.
- To boot a specific ZIP, put it in dist and run `CHANNEL_ZIP=/packages/example.zip docker compose up -d roku`.
- Stop with `docker compose down`. The settings volume survives until you use `docker compose down -v`.
- The desktop is unauthenticated and bound to loopback. For a remote Docker host use an SSH tunnel such as `ssh -L 6080:127.0.0.1:6080 user@host`. Keep it off public networks. Electron's internal sandbox is off inside the unprivileged container. Load only trusted packages.
- noVNC carries video of the desktop and keyboard input, without audio. Verify DASH playback, audio, focus and remote behavior on physical Roku hardware.

## Automated checks

```sh
docker compose run --rm --build smoke
```

The packaging workflow runs the same test before uploading a build. It launches the exact ZIP up to MainScene initialization, then exercises the catalog using a temporary copy with a local fixture and assertions. The test checks featured, message and service rows, offline placeholder exclusion and selection. It does not require a successful production feed response or change the distributed ZIP. A separate workflow checks container startup on simulator changes.

For Node 24 and Python 3 on Linux or macOS without Docker:

```sh
python3 scripts/package_roku.py
npm ci --prefix simulator --ignore-scripts --no-audit --no-fund
python3 simulator/smoke.py dist/CBCFamily-Roku-preview.zip
```
