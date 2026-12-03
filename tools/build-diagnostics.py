"""Build the optional EdgeTX launch check as its own SD card ZIP."""

import argparse
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from build import ROOT, bundle, zip_files


ENTRY = "entry.diagnostic"
MODULES = (
    "config",
    "engine.native_text",
    "engine.portrait_pixels",
    "engine.preview_art",
    ENTRY,
    "gameplay.arcade_signals",
    "platform.edgetx",
    "platform.edgetx_models",
    "platform.edgetx_switches",
)
TOOL = "SCRIPTS/TOOLS/GTD Launch Check.lua"
LICENSE = "SCRIPTS/GTD/DIAGNOSTICS-LICENSE.txt"
ARCHIVE = "Grand-Theft-Drone-EdgeTX-Diagnostics.zip"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ROOT / ".build/diagnostics",
                        help="folder for the optional ZIP")
    destination = parser.parse_args().output_dir.resolve()
    compiler = ROOT / ".build" / "edgetx-lua-5.3.6" / "luac.exe"
    if not compiler.is_file():
        parser.error("Run tools/build.ps1 -EdgeTXOnly to prepare the Lua compiler for EdgeTX.")
    destination.mkdir(parents=True, exist_ok=True)
    modules = {
        name: (ROOT / "src" / (name.replace(".", "/") + ".lua")).read_text(encoding="utf-8")
        for name in MODULES
    }
    with TemporaryDirectory(prefix=".gtd-diagnostics-", dir=destination) as directory:
        scratch = Path(directory)
        tool = scratch / TOOL
        bundle(modules, ENTRY, tool, tool_name="GTD Launch Check")
        bytecode = tool.with_suffix(".luac")
        subprocess.run([str(compiler), "-s", "-o", str(bytecode), str(tool)], check=True)
        archive = scratch / ARCHIVE
        zip_files(archive, {TOOL: tool, bytecode.relative_to(scratch).as_posix(): bytecode,
                            LICENSE: ROOT / "LICENSE"}, radio=True)
        archive.replace(destination / ARCHIVE)
    print(f"Built {destination / ARCHIVE}")


if __name__ == "__main__":
    main()
