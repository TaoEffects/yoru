#!/usr/bin/env python3
"""Reject macOS bundles whose video engine needs IINA or another external install."""
import argparse
import posixpath
from pathlib import Path
import re
import subprocess
import sys


class BundleError(RuntimeError):
    pass


def command(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT)


def dependencies(output):
    return [line.strip().split(" (compatibility version", 1)[0]
            for line in output.splitlines() if " (compatibility version" in line]


def rpaths(output):
    return re.findall(r"cmd LC_RPATH\s+cmdsize \d+\s+path (.*?) \(offset \d+\)", output)


def system_path(path):
    return posixpath.normpath(path).startswith(("/System/Library/", "/usr/lib/"))


def expand(path, image, executable):
    return Path(path.replace("@loader_path", str(image.parent))
                .replace("@executable_path", str(executable.parent)))


def check_bundle(app):
    app = Path(app).resolve()
    executable = app / "Contents/MacOS/Yoru"
    frameworks = app / "Contents/Frameworks"
    engine = frameworks / "libmpv.2.dylib"
    if not executable.is_file() or not engine.is_file():
        raise BundleError("Missing Yoru executable or bundled Contents/Frameworks/libmpv.2.dylib")

    def local(path):
        resolved = path.resolve()
        if not resolved.is_relative_to(app) or not resolved.is_file():
            raise BundleError(f"Missing or external bundled dependency: {path}")
        return resolved

    images = {local(executable), local(engine)}
    images.update(local(p) for p in frameworks.rglob("*.dylib"))
    for image in images:
        architectures = set(command("lipo", "-archs", str(image)).split())
        if not {"arm64", "x86_64"}.issubset(architectures):
            raise BundleError(f"Both Intel and Apple Silicon are required: {image.name}")

    for arch in ("arm64", "x86_64"):
        inherited = rpaths(command("otool", "-arch", arch, "-l", str(executable)))
        for image in sorted(images):
            paths = rpaths(command("otool", "-arch", arch, "-l", str(image)))
            search = []
            for owner, values in ((image, paths), (executable, inherited)):
                for value in values:
                    if system_path(value):
                        search.append(Path(value))
                        continue
                    expanded = expand(value, owner, executable).resolve()
                    if not expanded.is_relative_to(app):
                        raise BundleError(f"External LC_RPATH in {image.name}: {value}")
                    search.append(expanded)
            for dependency in dependencies(command("otool", "-arch", arch, "-L", str(image))):
                if system_path(dependency):
                    continue
                if dependency.startswith("@rpath/"):
                    relative = dependency[len("@rpath/"):]
                    candidates = [p / relative for p in search]
                    candidates = [p for p in candidates if p.is_file() and p.resolve().is_relative_to(app)]
                    if not candidates:
                        raise BundleError(f"Unresolved dependency in {image.name} ({arch}): {dependency}")
                    resolved = local(candidates[0])
                elif dependency.startswith(("@loader_path/", "@executable_path/")):
                    resolved = local(expand(dependency, image, executable))
                else:
                    raise BundleError(f"External dependency in {image.name}: {dependency}")
                if resolved not in images:
                    raise BundleError(f"Unchecked dependency outside embedded dylibs: {resolved}")
    return len(images)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    args = parser.parse_args()
    try:
        count = check_bundle(args.app)
    except (BundleError, OSError, subprocess.CalledProcessError) as error:
        print(f"Bundle verification failed: {error}", file=sys.stderr)
        sys.exit(1)
    print(f"Standalone bundle verified: {count} Mach-O images, Intel + Apple Silicon; no IINA dependency.")
