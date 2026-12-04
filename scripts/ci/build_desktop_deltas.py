"""Build direct desktop patches from published chunk indexes and the final signed ZIP."""
import argparse
import copy
import gzip
import hashlib
import json
import re
import stat
import subprocess
import tempfile
import zipfile
from pathlib import Path

MIB = 1024 * 1024
VERSION = re.compile(r"v\d+(?:\.\d+){1,3}\Z")
BASE_COUNT = 3


def chunks(stream):
    # A two-byte anchor occurs about once per 64 KiB in compressed game art.
    # Boundaries resynchronize after insertions. Bound repetitive runs and I/O.
    maximum = 256 * 1024
    buffer = b""
    while True:
        incoming = stream.read(MIB)
        buffer += incoming
        pos = 0
        while pos < len(buffer):
            limit = min(pos + maximum, len(buffer))
            if incoming and limit - pos < maximum:
                break  # Need more bytes before choosing the next boundary.
            anchor = buffer.find(b"\xa7\x3d", pos + 8192, limit)
            end = anchor + 2 if anchor >= 0 else limit
            yield buffer[pos:end]
            pos = end
        if not incoming:
            return
        buffer = buffer[pos:]


def installed_path(info, platform):
    name = info.filename
    if info.is_dir() or stat.S_ISLNK(info.external_attr >> 16):
        return ""
    if platform == "macos":
        bundle, separator, name = name.partition("/")
        if not separator or not bundle.endswith(".app") or not name.startswith("Contents/"):
            return ""
    if "\\" in name or ":" in name or any(p in ("", ".", "..") for p in name.split("/")):
        return ""
    return name


def prepare(archive, canonical, platform, tag):
    # Store entries without deflate so bytes from an installed file can be
    # copied verbatim into a ZIP. Carry over modes, links and AppleDouble data.
    index = {"version": tag, "platform": platform, "chunks": {}}
    locations = []
    with zipfile.ZipFile(archive) as source, zipfile.ZipFile(canonical, "w") as out:
        out.comment = source.comment
        for info in source.infolist():
            entry = copy.copy(info)
            entry.compress_type = zipfile.ZIP_STORED
            name = installed_path(entry, platform)
            with source.open(info) as reader, out.open(entry, "w") as writer:
                offset = 0
                for block in chunks(reader):
                    if name:
                        digest = hashlib.sha256(block).hexdigest()
                        index["chunks"].setdefault(digest, [name, offset, len(block)])
                        locations.append((out.fp.tell(), len(block), digest))
                    writer.write(block)
                    offset += len(block)
    return index, locations


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(MIB):
            digest.update(block)
    return digest.hexdigest()


def write_patch(directory, full_size, canonical, target_hash, current, locations, base):
    platform = current["platform"]
    base_tag = base["version"]
    if not VERSION.fullmatch(base_tag) or base["platform"] != platform:
        raise ValueError("Invalid base index")
    patch = directory / f"OtherGods-{platform}-from-{base_tag}.delta"
    operations = []
    target_size = canonical.stat().st_size
    with canonical.open("rb") as target, zipfile.ZipFile(patch, "w", zipfile.ZIP_DEFLATED) as out:
        def literal_until(end):
            while target.tell() < end:
                data = target.read(min(MIB, end - target.tell()))
                entry = str(len(operations))
                out.writestr(entry, data)
                operations.append([entry, len(data)])

        for start, size, digest in locations:
            match = base["chunks"].get(digest)
            if not match or size != match[2]:
                continue
            literal_until(start)
            path, offset, length = match
            last = operations[-1] if operations else []
            if len(last) == 3 and last[0] == path and last[1] + last[2] == offset:
                last[2] += length
            else:
                operations.append([path, offset, length])
            target.seek(start + size)
        literal_until(target_size)
        out.writestr("recipe.json", json.dumps(operations, separators=(",", ":")))
    if patch.stat().st_size >= full_size:
        patch.with_suffix(".delta.json").unlink(missing_ok=True)
        patch.unlink()
        return
    descriptor = {"format": 1, "base": base_tag, "target": current["version"], "platform": platform,
                  "size": patch.stat().st_size, "sha256": sha256(patch),
                  "archive_size": target_size, "archive_sha256": target_hash}
    patch.with_suffix(".delta.json").write_text(json.dumps(descriptor), encoding="utf-8")
    print(f"{patch.name}: {descriptor['size']:,} bytes vs {full_size:,} full")


def published_bases(repo, tag, asset_name, temp):
    try:
        releases = json.loads(subprocess.check_output(
            ["gh", "api", f"repos/{repo}/releases?per_page=30"]))
    except subprocess.CalledProcessError:
        print("::warning::Could not list previous releases. Publishing the full ZIP and current index.")
        return
    version_key = lambda version: tuple(map(int, version[1:].split(".")))
    eligible = [r for r in releases if not r["draft"] and not r["prerelease"]
                and VERSION.fullmatch(r["tag_name"]) and version_key(r["tag_name"]) < version_key(tag)
                and any(a["name"] == asset_name for a in r["assets"])]
    for release in sorted(eligible, key=lambda r: version_key(r["tag_name"]), reverse=True)[:BASE_COUNT]:
        base_tag = release["tag_name"]
        path = temp / asset_name
        try:
            subprocess.run(["gh", "release", "download", base_tag, "--repo", repo,
                            "--pattern", asset_name, "--dir", str(temp), "--clobber"], check=True)
            with gzip.open(path, "rt", encoding="utf-8") as file:
                base = json.load(file)
            if base["version"] != base_tag:
                raise ValueError("Index version differs from release tag")
        except (subprocess.CalledProcessError, OSError, EOFError, KeyError, ValueError) as error:
            print(f"::warning::Skipping unavailable base index {base_tag}: {error}")
            continue
        yield base


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("platform", choices=["windows", "macos"])
    parser.add_argument("tag")
    parser.add_argument("repo")
    args = parser.parse_args()
    if not VERSION.fullmatch(args.tag):
        parser.error("Expected a numeric release tag")
    directory = args.archive.parent
    index_name = f"OtherGods-{args.platform}-index-v1.json.gz"
    with tempfile.TemporaryDirectory() as work:
        temp = Path(work)
        canonical = temp / "target.zip"
        current, locations = prepare(args.archive, canonical, args.platform, args.tag)
        with gzip.open(directory / index_name, "wt", encoding="utf-8") as file:
            json.dump(current, file, separators=(",", ":"))
        target_hash = sha256(canonical)
        for base in published_bases(args.repo, args.tag, index_name, temp):
            write_patch(directory, args.archive.stat().st_size, canonical, target_hash,
                        current, locations, base)


if __name__ == "__main__":
    main()
