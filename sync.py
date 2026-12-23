"""Mirror release tags only. Never execute code from a release in this job."""
import hashlib
from pathlib import Path
import re
import subprocess
import sys


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def version_key(version):
    match = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)(?:-(preview|dev)\.(\d+))?", version)
    major, minor, patch, channel, number = match.groups()
    return int(major), int(minor), int(patch), not channel, int(number or 0)


def publish(source, dev):
    formula = "sketos-dev" if dev else "sketos"
    prefix = formula + "-v"
    pattern = r"\d+\.\d+\.\d+" + (r"-dev\.\d+" if dev else r"(?:-preview\.\d+)?")
    def versions(args):
        return [tag[len(prefix):] for tag in git(*args, "tag", "-l", prefix + "*").splitlines()
                if re.fullmatch(pattern, tag[len(prefix):])]
    remote = ["--git-dir", source]
    releases = versions(remote)
    if not releases:
        return
    version = max(releases, key=version_key)
    if any(version_key(v) >= version_key(version) for v in versions([])):
        return
    tag = prefix + version
    sha = git(*remote, "rev-parse", "refs/tags/" + tag + "^{commit}")
    archive = Path("Sources") / f"{formula}-{version}.tar.gz"
    with archive.open("xb") as output:
        subprocess.run(["git", *remote, "archive", "--format=tar.gz", "--prefix=sketos/", sha,
                        "LICENSE", "Cargo.toml", "Cargo.lock", "src", "web", "packaging/homebrew",
                        "packaging/macos/main.swift", "packaging/macos/Info.plist",
                        "packaging/macos/icon.swift"], stdout=output, check=True)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    build = git(*remote, "show", "-s", "--format=%ct", sha)
    text = Path("formula.template").read_text()
    for key, value in dict(CLASS="SketosDev" if dev else "Sketos", NAME=formula, VERSION=version,
                           SHA256=digest, COMMIT=sha, BUILD=build).items():
        text = text.replace("@"+key+"@", value)
    path = Path("Formula") / (formula + ".rb")
    path.write_text(text)
    subprocess.run(["ruby", "-c", str(path)], check=True)
    git("add", str(path), str(archive))
    git("commit", "-m", "Publish " + tag)
    git("tag", tag)


if __name__ == "__main__":
    for dev in [False, True]:
        publish(sys.argv[1], dev)
