#!/usr/bin/env python3
"""Create or check a drag-and-drop DMG without modifying the signed app."""

import argparse
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
NAME = "OpenAirDisplay"
APP = NAME + ".app"
GUIDE = "How to Open (Security Guide).txt"
INSTRUCTIONS = ROOT / "Documentation" / "TRY_ON_ANOTHER_MAC.md"
PLIST = Path("Contents/Info.plist")
EXECUTABLE = Path("Contents/MacOS") / NAME
FILES = {
    PLIST,
    EXECUTABLE,
    Path("Contents/Resources/Display.icns"),
    Path("Contents/Resources/ThirdPartyNotices.txt"),
    Path("Contents/_CodeSignature/CodeResources"),
}


def require(condition, reason):
    if not condition:
        raise SystemExit(reason)


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE).stdout


def check_app(app):
    require(app.is_dir() and not app.is_symlink(), "Expected a regular application bundle.")
    paths = list(app.rglob("*"))
    require(not any(p.is_symlink() for p in paths), "Unexpected symlink in the app.")
    files = {p.relative_to(app) for p in paths if p.is_file()}
    require(files == FILES, "Unexpected bundle contents. Review the packaging file list.")
    info = (app / PLIST).read_bytes()
    require(info == (ROOT / "Host/Info.plist").read_bytes(), "Source and app versions differ.")
    meta = plistlib.loads(info)
    require(meta["CFBundleIdentifier"] == "local.openairdisplay.mac", "Unexpected app identity.")
    require(run("lipo", "-archs", app / EXECUTABLE).strip() == b"arm64", "Expected Apple silicon.")
    require(os.access(app / EXECUTABLE, os.X_OK), "App executable is not runnable.")
    run("codesign", "--verify", "--strict", app)
    result = {}
    for path in files:
        data = (app / path).read_bytes()
        require(b"/Users/" not in data and b"/private/var/folders/" not in data,
                "A local build path was found in the app.")
        result[path] = hashlib.sha256(data).digest()
    return result


def stage(source, folder):
    dest = folder / APP
    # Copy the reviewed regular files only, without Finder tags or host metadata.
    for path in FILES:
        (dest / path).parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(source / path, dest / path)
        (dest / path).chmod(0o755 if path == EXECUTABLE else 0o644)
    (folder / "Applications").symlink_to("/Applications")
    shutil.copyfile(INSTRUCTIONS, folder / GUIDE)


def verify(image, mount, expected):
    run("hdiutil", "verify", image)
    details = plistlib.loads(run("hdiutil", "imageinfo", "-plist", image))
    require(details["Format"] == "UDZO", "Expected a compressed read-only disk image.")
    run("hdiutil", "attach", "-readonly", "-nobrowse", "-noautoopen",
        "-mountpoint", mount, image)
    try:
        visible = {x.name for x in mount.iterdir() if not x.name.startswith(".")}
        require(visible == {APP, "Applications", GUIDE}, "Unexpected installer layout.")
        link = mount / "Applications"
        require(link.is_symlink() and os.readlink(link) == "/Applications" and link.is_dir(),
                "Broken Applications drop target.")
        guide = mount / GUIDE
        require(not guide.is_symlink() and guide.read_bytes() == INSTRUCTIONS.read_bytes(),
                "Installation guide differs from source.")
        require(check_app(mount / APP) == expected, "Mounted app differs from the source bundle.")
    finally:
        run("hdiutil", "detach", mount)
    print("Verified mounted app, signature, guide and Applications shortcut. Image detached.")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--app", type=Path, default=ROOT / ".build" / APP,
                     help="Signed source bundle (default: .build/OpenAirDisplay.app)")
    cli.add_argument("--image", type=Path, default=ROOT / "Releases" / (NAME + ".dmg"))
    cli.add_argument("--verify", action="store_true", help="Check an existing DMG only")
    args = cli.parse_args()
    source, image = args.app.absolute(), args.image.absolute()
    expected = check_app(source)
    require(image.suffix == ".dmg" and not image.is_symlink(), "Expected a .dmg file.")
    require(source not in image.parents, "The output must be outside the app.")
    if args.verify:
        require(image.is_file(), "No existing image to check.")
    else:
        require(not image.exists(), "Image exists. Use --verify or a different --image path.")
        image.parent.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix=".dmg-", dir=image.parent))
    mount = work / "mount"
    try:
        if args.verify:
            verify(image, mount, expected)
        else:
            candidate = work / (NAME + ".dmg")
            stage(source, work / "payload")
            run("hdiutil", "create", "-volname", NAME, "-fs", "HFS+", "-nospotlight",
                "-srcfolder", work / "payload", "-format", "UDZO",
                "-imagekey", "zlib-level=9", candidate)
            verify(candidate, mount, expected)
            # Same volume. Publish locally only after all checks, without overwriting.
            os.link(candidate, image)
    finally:
        if not os.path.ismount(mount):
            shutil.rmtree(work)
        else:
            print("A mounted image remains. Eject it before removing the temporary directory.")
    print(hashlib.sha256(image.read_bytes()).hexdigest(), image.name)


if __name__ == "__main__":
    main()
