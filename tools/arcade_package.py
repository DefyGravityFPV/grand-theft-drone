"""Stage cabinet exports produced by the standalone game projects."""

import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import wave
from zipfile import ZipFile


GAME_IDS = ("ultra-dot", "flappy-drone", "bad-reflex")
MEDIA_NAME = re.compile(r"[a-z0-9_-]{1,48}\.(bmp|wav)")
BACKDROP_BAND = re.compile(r"backdrop-([a-z0-9-]+)_([0-9]{3})\.bmp")
BAD_REFLEX_ENDINGS = ("cabinet-last-fuse", "cabinet-standalone")
BAD_REFLEX_LATER_MEDIA = re.compile(
    r"encore-.*|chapter-menu\.bmp|backdrop-(?:encore-.*|(?:finish-bell|finish-dawn|signal-hall|undertone-lock)_[0-9]{3}\.bmp)"
)
BAD_REFLEX_CHECKPOINT_VERSION = re.compile(rb"(?m)^Source version: ([0-9]+)\.[0-9]+\.[0-9]+\r?$")
ARCADE_ART = Path(__file__).resolve().parents[1] / "assets/arcade"
STAGED_BACKDROP = re.compile(r"arcade_bad-reflex_[0-9a-f]{16}_backdrop-[a-z0-9-]+((?:_sd)?_[0-9]{3})?\.bmp")
STAGED_COMPACT_HEADER = re.compile(r"arcade_bad-reflex_[0-9a-f]{16}_header-[a-z0-9-]+_sd\.bmp")
STAGED_PLAYFIELD = re.compile(r"arcade_flappy-drone_[0-9a-f]{16}_playfield(_sd)?\.bmp")
STAGED_MODULE = re.compile(r"(?:ultra-dot|flappy-drone|bad-reflex)-[0-9a-f]{16}(?:\.luac?|-LICENSE\.txt)"
                           r"|bad-reflex-[0-9a-f]{16}-encore\.luac?")
BACKDROP_WIDTH, BACKDROP_HEIGHT = 480, 320
BAND_STEP, BAND_OVERLAP = 16, 2
FLAPPY_PLAYFIELD = "playfield.bmp"
FLAPPY_WIDTH, FLAPPY_HEIGHT = 480, 232
FLAPPY_NATIVE_SCALE = 4


def bitmap_size(data, file, max_pixels=12000):
    if len(data) < 54 or data[:2] != b"BM":
        raise ValueError(f"Expected a BMP header in {file}")
    width, height, planes, bits, compression = struct.unpack_from("<iiHHI", data, 18)
    offset = struct.unpack_from("<I", data, 10)[0]
    stride = (width*3+3) & ~3
    if (width <= 0 or height <= 0 or width*height > max_pixels or planes != 1 or bits != 24
            or compression != 0 or offset < 54 or offset+stride*height > len(data)):
        raise ValueError(f"Expected an uncompressed 24-bit BMP with at most {max_pixels:,} pixels in {file}")
    return width, height


def check_sound(data, file):
    try:
        with wave.open(io.BytesIO(data)) as cue:
            if cue.getnchannels() != 1 or cue.getsampwidth() not in (1, 2) or cue.getframerate() <= 0:
                raise ValueError(f"Expected a mono 8-bit or 16-bit PCM WAV in {file}")
            if len(cue.readframes(cue.getnframes())) != cue.getnframes()*cue.getsampwidth():
                raise ValueError(f"Truncated WAV samples in {file}")
            return cue.getnframes() / cue.getframerate()
    except (wave.Error, EOFError) as error:
        raise ValueError(f"Invalid WAV in {file}") from error


def rgb_bitmap(width, height, pixels):
    # Pixels include four-byte row alignment where required.
    return (struct.pack("<2sIHHI", b"BM", 54 + len(pixels), 0, 0, 54)
            + struct.pack("<IiiHHIIiiII", 40, width, height, 1, 24, 0, len(pixels), 0, 0, 0, 0)
            + pixels)


def backdrop_pixels(name, bands):
    if set(bands) != set(range(0, BACKDROP_HEIGHT, BAND_STEP)):
        raise ValueError(f"Missing Bad Reflex backdrop bands for {name}")
    stride = BACKDROP_WIDTH * 3
    overlap = BAND_OVERLAP * stride
    rows, previous_overlap = [], b""
    for top, data in sorted(bands.items()):
        file_size, offset, header_size = struct.unpack_from("<I4xII", data, 2)
        pixels = data[offset:]
        # Positive-height BMPs are bottom-up, so the overlap precedes the unique rows.
        shared = overlap if top + BAND_STEP < BACKDROP_HEIGHT else 0
        if (file_size != len(data) or header_size < 40 or offset < 14 + header_size
                or len(pixels) != BAND_STEP * stride + shared
                or previous_overlap and not pixels.endswith(previous_overlap)):
            raise ValueError(f"Invalid Bad Reflex backdrop pixels for {name} at row {top}")
        previous_overlap = pixels[:shared]
        rows.append(pixels[shared:])
    return b"".join(reversed(rows))


def compact_backdrop_bands(pixels):
    width, height = BACKDROP_WIDTH // 2, BACKDROP_HEIGHT // 2
    source_stride = BACKDROP_WIDTH * 3
    stride = width * 3
    compact = bytearray()
    for first_row in range(0, len(pixels), 2 * source_stride):
        second_row = first_row + source_stride
        # Average each 2 × 2 block. This preserves thin highlights and avoids aliasing.
        for column in range(0, source_stride, 6):
            for channel in range(3):
                a, b = first_row + column + channel, second_row + column + channel
                compact.append((pixels[a] + pixels[a+3] + pixels[b] + pixels[b+3] + 2) // 4)
    for top in range(0, height, BAND_STEP):
        rows = min(BAND_STEP + BAND_OVERLAP, height - top)
        start = (height - top - rows) * stride
        yield top, rgb_bitmap(width, rows, bytes(compact[start:start + rows * stride]))


def lua_chunk(file):
    source = file.read_text(encoding="utf-8-sig").encode("utf-8")
    if not source.strip() or len(source) > 96*1024:
        raise ValueError(f"Invalid Lua source size in {file}")
    # Bind an explicit environment inside each chunk on both Lua hosts.
    return b"local _ENV = ...\n" + source


def flappy_playfield_chunk(source):
    # Flappy Drone v1.0.0 ships the art in its standalone package. Its cabinet
    # adapter needs the same display callback that the standalone tool supplies.
    if b"\n        paintPlayfield =" in source:
        return source
    anchor = b"    local render = scene.new({\n"
    if source.count(anchor) != 1:
        raise ValueError("Flappy Drone cabinet adapter needs a playfield display callback.")
    callback = (b"        paintPlayfield = host.bitmap and function()\n"
                b"            return host.bitmap(\"playfield\", 0, 48)\n"
                b"        end,\n")
    return source.replace(anchor, anchor + callback, 1)


def reflex_story_clock_chunk(source):
    # Older cabinet exports count story time with the fight's fixed-step clock.
    # Offer a separate clock for a host that paints the backdrop over many callbacks.
    if b"host.storyElapsed" in source:
        return source, True
    step = b"function story.step(scene,now)\nlocal elapsed=now - scene.started"
    call = b"local done,changed=story.step(scene,now)"
    if source.count(step) != 1 or source.count(call) != 1:
        return source, False
    source = source.replace(step, b"function story.step(scene,now,t)\n"
                            b"if t then scene.started=now-t end\nlocal elapsed=now - scene.started")
    source = source.replace(call, b"local done,changed=story.step(scene,now,"
                            b"host.storyElapsed and host.storyElapsed(scene.hold))")
    return source, True


def flappy_native_playfield(data):
    scale = FLAPPY_NATIVE_SCALE
    offset, = struct.unpack_from("<I", data, 10)
    stride = FLAPPY_WIDTH * 3
    width, height = FLAPPY_WIDTH // scale, FLAPPY_HEIGHT // scale
    pixels = bytearray()
    area = scale * scale
    for row in range(height):
        first = offset + row * scale * stride
        for column in range(width):
            start = first + column * scale * 3
            for channel in range(3):
                total = sum(data[start + y * stride + x * 3 + channel]
                            for y in range(scale) for x in range(scale))
                pixels.append((total + area // 2) // area)
    return rgb_bitmap(width, height, bytes(pixels)), [width, height, scale * 100]


def reflex_compact_header(data, size):
    width, height = size
    columns, rows = (width + 1) // 2, (height + 1) // 2
    offset, = struct.unpack_from("<I", data, 10)
    stride = (width * 3 + 3) & ~3
    padding = bytes((-columns * 3) % 4)
    pixels = bytearray()
    for row in range(0, height, 2):
        first = offset + row * stride
        second = offset + min(row + 1, height - 1) * stride
        for column in range(0, width, 2):
            left, right = column * 3, min(column + 1, width - 1) * 3
            for channel in range(3):
                total = (data[first + left + channel] + data[first + right + channel]
                         + data[second + left + channel] + data[second + right + channel])
                pixels.append((total + 2) // 4)
        pixels.extend(padding)
    return rgb_bitmap(columns, rows, bytes(pixels)), [columns, rows, 200]


def reflex_ending_media(art_root):
    for name in BAD_REFLEX_ENDINGS:
        if not (art_root / f"{name}.png").is_file():
            raise ValueError(f"Missing Bad Reflex ending artwork {art_root / (name + '.png')}")
    with tempfile.TemporaryDirectory(prefix="gtd-reflex-ending-") as folder:
        scratch = Path(folder)
        subprocess.run([
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File",
            str(Path(__file__).with_name("native-scene-art.ps1")), "-Source", str(art_root),
            "-Destination", str(scratch),
        ], check=True, stdout=subprocess.DEVNULL)
        return {f"backdrop-{key}_{top:03d}.bmp": (scratch / f"{key}_band_{top}.bmp").read_bytes()
                for key in BAD_REFLEX_ENDINGS for top in range(0, BACKDROP_HEIGHT, BAND_STEP)}


def read(root, art_root=ARCADE_ART):
    registry, files = {}, {}
    for game in GAME_IDS:
        path = root / game
        if not path.is_dir():
            continue
        source = lua_chunk(path / "arcade.lua")
        license_text = (path / "LICENSE.txt").read_bytes()
        if not license_text.strip():
            raise ValueError(f"Empty redistribution notice in {path}")
        reflex, flappy = game == "bad-reflex", game == "flappy-drone"
        checkpoint_version = None
        timed_story, sound_seconds = False, {}
        if reflex:
            checkpoint_version = BAD_REFLEX_CHECKPOINT_VERSION.search(license_text)
            license_text = re.sub(rb"(?m)^Encore segment SHA-256: [0-9a-f]{64}\r?\n", b"", license_text)
            source, timed_story = reflex_story_clock_chunk(source)
        elif (path / "segments").exists():
            raise ValueError(f"Unexpected arcade segments in {path / 'segments'}")
        digest = hashlib.sha256()
        media = {}
        for file in sorted((path / "media").glob("*")):
            if not file.is_file() or not MEDIA_NAME.fullmatch(file.name):
                raise ValueError(f"Unexpected arcade media filename {file}")
            if reflex and BAD_REFLEX_LATER_MEDIA.fullmatch(file.name):
                continue
            if file.stat().st_size > 384*1024:
                raise ValueError(f"Arcade media exceeds 384 KiB in {file}")
            data = file.read_bytes()
            if file.suffix == ".bmp":
                if flappy and file.name == FLAPPY_PLAYFIELD:
                    size = bitmap_size(data, file, FLAPPY_WIDTH * FLAPPY_HEIGHT)
                    if size != (FLAPPY_WIDTH, FLAPPY_HEIGHT):
                        raise ValueError(f"Expected the 480 × 232 Flappy Drone playfield in {file}")
                    source = flappy_playfield_chunk(source)
                else:
                    size = bitmap_size(data, file)
            else:
                seconds = check_sound(data, file)
                if timed_story:
                    sound_seconds[file.stem] = seconds
                size = None
            media[file.name] = (data, size)
        if reflex:
            for name, data in reflex_ending_media(art_root / game).items():
                media[name] = (data, bitmap_size(data, name))
        for name, data in [("arcade.lua", source), ("LICENSE.txt", license_text),
                           *((name, item[0]) for name, item in sorted(media.items()))]:
            digest.update(name.encode("ascii") + b"\0" + hashlib.sha256(data).digest())
        revision = digest.hexdigest()[:16]
        entry = f"arcade/{game}-{revision}.lua"
        files[entry] = source
        files[f"arcade/{game}-{revision}-LICENSE.txt"] = license_text
        bitmaps, native_bitmaps, compact_bitmaps, sounds, backdrops = {}, {}, {}, {}, {}
        for filename, (data, size) in media.items():
            key, suffix = filename.rsplit(".", 1)
            band = BACKDROP_BAND.fullmatch(filename) if reflex else None
            if band:
                label, top = band[1], int(band[2])
                height = min(BAND_STEP + BAND_OVERLAP, BACKDROP_HEIGHT - top)
                if height <= 0 or top % BAND_STEP or size != (BACKDROP_WIDTH, height):
                    raise ValueError(f"Invalid Bad Reflex backdrop band {filename}")
                backdrops.setdefault(label, {})[top] = data
                name = f"arcade_{game}_{revision}_{key}"
            elif size:
                name = f"arcade_{game}_{revision}_{key}"
                bitmaps[key] = [name, *size]
                if flappy and filename == FLAPPY_PLAYFIELD:
                    compact, dimensions = flappy_native_playfield(data)
                    native_name = name + "_sd"
                    files[f"{native_name}.bmp"] = compact
                    native_bitmaps[key] = [native_name, *dimensions]
                elif reflex and key.startswith("header-"):
                    compact, dimensions = reflex_compact_header(data, size)
                    native_name = name + "_sd"
                    files[f"{native_name}.bmp"] = compact
                    compact_bitmaps[key] = [native_name, *dimensions]
            else:
                # EdgeTX truncates Lua audio paths at the firmware buffer limit.
                # The full /SCRIPTS/GTD/ path is 41 bytes with this name.
                name = f"arc_sfx_{hashlib.sha256(data).hexdigest()[:16]}"
                sounds[key] = name
            if files.setdefault(f"{name}.{suffix}", data) != data:
                raise ValueError(f"Arcade media name collision for {filename} in {path}")
        registry[game] = {"file": entry, "size": len(source), "bitmaps": bitmaps, "sounds": sounds}
        if native_bitmaps:
            registry[game]["nativeBitmaps"] = native_bitmaps
        if compact_bitmaps:
            registry[game]["compactBitmaps"] = compact_bitmaps
        if timed_story:
            registry[game]["soundSeconds"] = sound_seconds
        if checkpoint_version and int(checkpoint_version[1]) >= 3:
            registry[game]["reflexCheckpoint"] = True
        if backdrops:
            pictures = {}
            for label, bands in backdrops.items():
                name = f"arcade_{game}_{revision}_backdrop-{label}"
                pixels = backdrop_pixels(label, bands)
                files[f"{name}.bmp"] = rgb_bitmap(BACKDROP_WIDTH, BACKDROP_HEIGHT, pixels)
                for top, compact in compact_backdrop_bands(pixels):
                    files[f"{name}_sd_{top:03d}.bmp"] = compact
                pictures[label] = name
            registry[game]["backdrops"] = pictures
    return registry, files


def git_command(git, directory, *args, env=None):
    command = [git, "--no-replace-objects", "-C", str(directory), *args]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace",
                            env={**os.environ, "GIT_TERMINAL_PROMPT": "0", **(env or {})})
    if result.returncode:
        detail = result.stderr.strip() or f"exit code {result.returncode}"
        raise ValueError(f"Git {args[0]} failed in {directory}: {detail}")
    return result.stdout.strip()


def fetch_source(git, checkout, pin):
    ref = f"refs/tags/{pin['tag']}"
    url = f"https://github.com/{pin['repository']}.git"
    git_command(git, checkout, "fetch", "--no-tags", "--depth=1", url, f"+{ref}:{ref}")
    commit = git_command(git, checkout, "rev-parse", "--verify", f"{ref}^{{commit}}")
    tree = git_command(git, checkout, "rev-parse", "--verify", f"{commit}^{{tree}}")
    if tree != pin["tree"]:
        raise ValueError(f"Arcade source tree mismatch for {pin['repository']} at {pin['tag']}. "
                         f"Expected {pin['tree']}, got {tree}.")
    git_command(git, checkout, "update-ref", "--no-deref", "HEAD", commit)
    return commit


def source_commit(git, cache, game, pin, offline):
    checkout = cache / game
    if not checkout.exists():
        if offline:
            raise ValueError(f"Missing pinned arcade source at {checkout}. Cache {pin['repository']} at "
                             f"{pin['tag']} or rerun without -SkipDownload.")
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=f".{game}-", dir=cache) as pending:
            staging = Path(pending)
            git_command(git, staging, "init", "--bare", "--template=", "--object-format=sha1", "source")
            fetch_source(git, staging / "source", pin)
            try:
                (staging / "source").rename(checkout)
            except OSError:
                # A concurrent build already installed a cache. Verify its HEAD below.
                if not checkout.is_dir():
                    raise

    bare = git_command(git, checkout, "rev-parse", "--is-bare-repository") == "true"
    root_flag = "--absolute-git-dir" if bare else "--show-toplevel"
    root = git_command(git, checkout, "rev-parse", root_flag)
    if Path(root).resolve() != checkout.resolve():
        raise ValueError(f"Expected a Git repository at {checkout}.")
    commit = git_command(git, checkout, "rev-parse", "--verify", "HEAD^{commit}")
    tree = git_command(git, checkout, "rev-parse", "--verify", f"{commit}^{{tree}}")
    if tree != pin["tree"]:
        if offline or not bare:
            recovery = f"Put {pin['repository']} at {pin['tag']} in that cache"
            if offline and bare:
                recovery += " or rerun without -SkipDownload"
            raise ValueError(f"Arcade source tree mismatch at {checkout}. Expected {pin['tree']}, got {tree}. "
                             f"{recovery}.")
        commit = fetch_source(git, checkout, pin)
    return checkout, commit


def export_source(git, pwsh, checkout, commit, scratch, game):
    archive_path = scratch / f"{game}-source.zip"
    archive_repo = scratch / f"{game}-archive.git"
    work = scratch / f"{game}-source"
    objects = git_command(git, checkout, "rev-parse", "--path-format=absolute", "--git-path", "objects")
    # Read the cache's objects through an empty repo so cache attributes cannot alter the archive.
    git_command(git, scratch, "init", "--bare", "--template=", "--object-format=sha1", archive_repo.name)
    git_command(git, archive_repo, "-c", f"core.attributesFile={os.devnull}", "archive", "--format=zip",
                f"--output={archive_path}", commit, "--", ".", ":(top,exclude,icase)dist", ":(top,exclude,icase).build",
                env={"GIT_OBJECT_DIRECTORY": objects, "GIT_ATTR_NOSYSTEM": "1"})
    with ZipFile(archive_path) as archive:
        archive.extractall(work)
    script = work / "tools/export-arcade.ps1"
    if not script.is_file():
        raise ValueError(f"The pinned {game} source needs tools/export-arcade.ps1.")
    result = subprocess.run([pwsh, "-NoLogo", "-NoProfile", "-NonInteractive", "-File", str(script)], cwd=work)
    if result.returncode:
        raise ValueError(f"The {game} cabinet exporter exited with code {result.returncode}.")
    output = work / "dist/arcade-cabinet" / game
    if not output.is_dir():
        raise ValueError(f"The {game} exporter did not create dist/arcade-cabinet/{game}.")
    shutil.copytree(output, scratch / game)
    if game == "flappy-drone":
        playfield = scratch / game / "media" / FLAPPY_PLAYFIELD
        if not playfield.exists():
            source = work / "sd/SCRIPTS/FlappyDrone" / FLAPPY_PLAYFIELD
            shutil.copyfile(source, playfield)


def read_releases(manifest, cache, offline=False):
    pins = json.loads(manifest.read_text(encoding="utf-8"))
    if not isinstance(pins, dict) or set(pins) != set(GAME_IDS):
        raise ValueError("The arcade release manifest must pin every shipped cabinet")
    for game, pin in pins.items():
        if not isinstance(pin, dict) or any(not isinstance(pin.get(field), str)
                                            for field in ("repository", "tag", "tree")) or not (
            re.fullmatch(r"[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+", pin["repository"])
            and re.fullmatch(r"[a-zA-Z0-9_.-]+", pin["tag"])
            and re.fullmatch(r"[0-9a-f]{40}", pin["tree"])
        ):
            raise ValueError(f"Invalid source pin for {game}; expected repository, tag and Git tree.")
    git = shutil.which("git")
    pwsh = shutil.which("pwsh")
    if not git or not pwsh:
        raise ValueError("The pinned arcade source build requires Git and PowerShell 7 (pwsh) on PATH.")
    cache = cache.resolve()
    scratch_parent = Path(tempfile.gettempdir()).resolve()
    if os.name == "nt" and cache.parent.is_dir() and len(str(cache.parent)) < len(str(scratch_parent)):
        # Cabinet artwork exporters can use the Windows GDI+ filename API, which
        # has a shorter path limit than the build's other file operations.
        scratch_parent = cache.parent
    with tempfile.TemporaryDirectory(prefix="gtd-ac-", dir=scratch_parent) as folder:
        scratch = Path(folder)
        for game in GAME_IDS:
            checkout, commit = source_commit(git, cache, game, pins[game], offline)
            export_source(git, pwsh, checkout, commit, scratch, game)
        return read(scratch)


def stage(files, root, module_dir, media_dir, *, desktop=False):
    staged = {}
    directory = module_dir / "arcade"
    if directory.is_dir() and root.resolve() in directory.resolve().parents:
        for path in directory.iterdir():
            source = path.with_suffix(".lua") if path.suffix == ".luac" else path
            if path.is_file() and STAGED_MODULE.fullmatch(path.name) and f"arcade/{source.name}" not in files:
                path.unlink()
    for name, data in files.items():
        if desktop and STAGED_COMPACT_HEADER.fullmatch(name):
            continue
        backdrop = STAGED_BACKDROP.fullmatch(name)
        if backdrop and (backdrop[1] is None) != desktop:
            continue
        playfield = STAGED_PLAYFIELD.fullmatch(name)
        if playfield and (playfield[1] is None) != desktop:
            continue
        path = (module_dir if name.startswith("arcade/") else media_dir) / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        staged[path.relative_to(root).as_posix()] = path
    return staged
