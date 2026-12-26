"""Package the BrightScript channel without a repository wrapper directory."""
import re
import sys
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]


def build(tag=""):
    manifest = (ROOT / "manifest").read_text(encoding="utf-8")
    if tag:
        if not re.fullmatch(r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", tag):
            raise SystemExit("Use a version such as v1.0.3")
        for field, value in zip(("major", "minor", "build"), tag[1:].split(".")):
            manifest, count = re.subn(
                rf"(?m)^{field}_version=.*$", f"{field}_version={value}", manifest
            )
            if count != 1:
                raise SystemExit(f"Expected one {field}_version in manifest")
    manifest = manifest.replace("bs_const=DEBUG=true", "bs_const=DEBUG=false")
    files = {}
    for folder in ("source", "components", "images", "fonts", "locale", "sounds"):
        for path in sorted((ROOT / folder).rglob("*")):
            relative = path.relative_to(ROOT)
            if any(part.startswith(".") for part in relative.parts):
                continue
            if path.is_symlink():
                raise SystemExit(f"Unexpected symlink: {relative}")
            if path.is_file() and path.suffix.lower() in {
                ".brs", ".xml", ".png", ".jpg", ".jpeg", ".webp", ".ttf", ".otf", ".ts", ".wav"
            }:
                files[relative.as_posix()] = path

    for required in ("source/main.brs", "components/MainScene.xml", "components/MainScene.brs"):
        if required not in files:
            raise SystemExit(f"Missing {required}")
    refs = re.findall(r"pkg:/([^\s]+)", manifest)
    for name, path in files.items():
        if name.endswith(".xml"):
            for node in ElementTree.parse(path).iter():
                refs.extend(v[5:] for v in node.attrib.values() if v.startswith("pkg:/"))
    for ref in refs:
        if ref not in files:
            raise SystemExit(f"Missing package resource: {ref}")

    output = ROOT / "dist" / f"CBCFamily-Roku-{tag or 'preview'}.zip"
    output.parent.mkdir(exist_ok=True)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        archive.writestr("manifest", manifest)
        for name, path in files.items():
            archive.write(path, name)
    with ZipFile(output) as archive:
        if archive.testzip() or archive.read("manifest") != manifest.encode():
            raise SystemExit("ZIP validation failed")
    return output.name


if __name__ == "__main__":
    print(build(sys.argv[1] if len(sys.argv) > 1 else ""))
