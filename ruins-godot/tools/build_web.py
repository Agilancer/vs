"""Exports the demo for browsers (Godot's Web template, no threads, so a plain static host such as GitHub Pages can
serve it). Works on a copy of the project (<project>-web next to it) whose pictures are imported as WebP instead of GPU
formats, which keeps the download small; the project itself keeps its desktop-quality imports.

    py -3.12 tools/build_web.py <output folder>

The output folder gets index.html, index.js, index.wasm, index.pck and the icons.
"""
import os
import re
import shutil
import subprocess
import sys

GODOT = r"C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
SRC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = SRC + "-web"
IMAGES = (".jpg", ".jpeg", ".png", ".webp")
SKIP_DIRS = {".godot", ".git", "web", "art"}

PRESET = """[preset.0]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="assets/data/*.json, assets/heroes/bodies.json"
exclude_filter="tools/*"
export_path=""
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
html/export_icon=true
html/custom_html_shell=""
html/head_include="<style>body{background:#0b0907}</style>"
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
"""


def sync() -> None:
    for root, dirs, files in os.walk(SRC):
        rel = os.path.relpath(root, SRC)
        dirs[:] = [d for d in dirs if not (rel == "." and d in SKIP_DIRS)]
        out = os.path.join(BUILD, rel)
        os.makedirs(out, exist_ok=True)
        for f in files:
            a = os.path.join(root, f)
            b = os.path.join(out, f)
            if f.endswith(".import") and f[:-7].lower().endswith(IMAGES) and rel.replace("\\", "/").startswith("assets/"):
                text = open(a, encoding="utf-8").read()
                text = lighten(text, rel, f)
                if not os.path.exists(b) or open(b, encoding="utf-8").read() != text:
                    open(b, "w", encoding="utf-8").write(text)
                continue
            if not os.path.exists(b) or os.path.getmtime(a) > os.path.getmtime(b) or os.path.getsize(a) != os.path.getsize(b):
                shutil.copy2(a, b)


def lighten(text: str, rel: str, name: str) -> str:
    """WebP in the pack (decoded on load) instead of a GPU format per platform; nothing over 1024."""
    def setp(t: str, key: str, value: str) -> str:
        if re.search(r"^%s=.*$" % re.escape(key), t, flags=re.M):
            return re.sub(r"^%s=.*$" % re.escape(key), "%s=%s" % (key, value), t, flags=re.M)
        return t.replace("[params]\n", "[params]\n\n%s=%s\n" % (key, value), 1)
    text = setp(text, "compress/mode", "1")
    text = setp(text, "compress/lossy_quality", "0.82")
    text = setp(text, "detect_3d/compress_to", "0")
    text = setp(text, "process/size_limit", "128" if "icons" in rel else "1024")
    return text


def keep_clips() -> str:
    """The hero clips some script names in quotes: the rest are left out of the browser build."""
    import json
    names = list(json.load(open(os.path.join(SRC, "assets", "data", "clips.json"), encoding="utf-8"))["clips"].keys())
    names += list(json.load(open(os.path.join(SRC, "assets", "data", "authored_meta.json"), encoding="utf-8")).keys())
    code = ""
    for f in os.listdir(os.path.join(SRC, "scripts")):
        if f.endswith(".gd"):
            code += open(os.path.join(SRC, "scripts", f), encoding="utf-8").read()
    keep = sorted(n for n in names if '"%s"' % n in code)
    path = os.path.join(BUILD, "tools", "keep_clips.txt")
    open(path, "w", encoding="utf-8").write(chr(10).join(keep))
    print("keeping %d clips" % len(keep))
    return path


def main() -> None:
    out = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(SRC, "web")
    os.makedirs(BUILD, exist_ok=True)
    sync()
    open(os.path.join(BUILD, "export_presets.cfg"), "w", encoding="utf-8").write(PRESET)
    print("importing", BUILD)
    subprocess.run([GODOT, "--headless", "--path", BUILD, "--import"], check=False)
    subprocess.run([GODOT, "--headless", "--path", BUILD, "--script", "res://tools/trim_anims.gd", "--", keep_clips()], check=True)
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.startswith("index."):
            os.remove(os.path.join(out, f))
    print("exporting to", out)
    subprocess.run([GODOT, "--headless", "--path", BUILD, "--export-release", "Web", os.path.join(out, "index.html")], check=True)
    for f in sorted(os.listdir(out)):
        print("%10.1f MB  %s" % (os.path.getsize(os.path.join(out, f)) / 1048576, f))


if __name__ == "__main__":
    main()
