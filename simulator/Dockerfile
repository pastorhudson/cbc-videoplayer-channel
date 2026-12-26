FROM python:3.12-slim-bookworm AS package
WORKDIR /src
COPY manifest ./
COPY components/ components/
COPY source/ source/
COPY images/ images/
COPY scripts/package_roku.py scripts/
RUN python3 scripts/package_roku.py && cp dist/CBCFamily-Roku-preview.zip /channel.zip

FROM node:24-bookworm-slim AS smoke
RUN apt-get update && apt-get install -y --no-install-recommends python3 iproute2 ca-certificates fonts-dejavu-core && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY simulator/package*.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY simulator/smoke.py ./
COPY --from=package /channel.zip ./
USER node
CMD ["python3", "smoke.py", "/app/channel.zip"]

FROM debian:bookworm-slim AS desktop
ARG BRS_VERSION=2.7.0
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl xvfb x11vnc x11-utils openbox xdotool novnc websockify \
      dbus-x11 fonts-dejavu-core fonts-liberation libasound2 libgbm1 libnss3 libgtk-3-0 libnotify4 libxss1 libxtst6 \
    && curl -fsSL --retry 3 -o /tmp/brs.deb "https://github.com/lvcabral/brs-desktop/releases/download/v${BRS_VERSION}/brs-desktop-${BRS_VERSION}-linux-amd64.deb" \
    && apt-get install -y --no-install-recommends /tmp/brs.deb \
    && executable="$(find /opt -type f -executable -size +50M ! -name '*.so*' ! -name '*.asar' | head -1)" \
    && test -x "$executable" && ln -s "$executable" /usr/local/bin/roku-sim \
    && rm -rf /var/lib/apt/lists/* /tmp/brs.deb \
    && useradd -m -u 1000 roku && install -d -o roku -g roku /home/roku/.config
COPY --from=package /channel.zip /app/channel.zip
COPY simulator/desktop.sh /app/desktop.sh
ENV DISPLAY=:99 HOME=/home/roku
USER roku
EXPOSE 6080
CMD ["dbus-run-session", "--", "bash", "/app/desktop.sh"]
