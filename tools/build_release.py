"""Automated Firewall Defenders v1.1.0 release builder (Windows + Web + cache-bust + CSP sync)."""

import base64
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REL_DIR = ROOT / "releases" / "v1.1.0"
WIN_OUT = REL_DIR / "windows" / "FirewallDefenders.exe"
WEB_DIR = REL_DIR / "web"
VERCEL_JSON = ROOT / "vercel.json"
GODOT_EXE = "Godot_v4.7.2-stable_win64_console.exe"


def run_export(preset: str, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        GODOT_EXE,
        "--headless",
        "--path",
        str(ROOT),
        "--export-release",
        preset,
        str(target),
    ]
    print(f"Exporting preset '{preset}' -> {target} ...")
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0 or not target.exists():
        print(res.stdout)
        print(res.stderr, file=sys.stderr)
        raise RuntimeError(f"Export failed for preset '{preset}' (rc={res.returncode})")


def bust_web_cache_and_sync_csp() -> tuple[str, int, str]:
    html_path = WEB_DIR / "index.html"
    pck_path = WEB_DIR / "index.pck"
    if not pck_path.exists():
        raise FileNotFoundError(f"Expected {pck_path} after Godot Web export")

    for old in WEB_DIR.glob("game.*.pck"):
        old.unlink()

    pck_bytes = pck_path.read_bytes()
    sha8 = hashlib.sha256(pck_bytes).hexdigest()[:8]
    hashed_name = f"game.{sha8}.pck"
    hashed_pck = WEB_DIR / hashed_name
    pck_path.rename(hashed_pck)

    html = html_path.read_text(encoding="utf-8")
    wasm_size = (WEB_DIR / "index.wasm").stat().st_size
    html = re.sub(r'src="index\.js(\?v=[^"]+)?"', f'src="index.js?v={sha8}"', html)
    html = html.replace('"mainPack":"index.pck"', f'"mainPack":"{hashed_name}"')
    html = html.replace('"executable":"index"', f'"executable":"index","mainPack":"{hashed_name}"') if '"mainPack"' not in html else html
    html = re.sub(
        r'"fileSizes":\{[^}]+\}',
        f'"fileSizes":{{"{hashed_name}":{len(pck_bytes)},"index.wasm":{wasm_size}}}',
        html,
    )
    # Show crisp loading bar color
    html = html.replace("#status-progress{bottom:10%;left:50%;transform:translateX(-50%);width:50%;height:8px}",
                        "#status-progress{bottom:10%;left:50%;transform:translateX(-50%);width:50%;height:10px;accent-color:#168BFF}")
    html_path.write_text(html, encoding="utf-8")

    scripts = re.findall(r"<script(?![^>]*\bsrc=)[^>]*>(.*?)</script>", html, flags=re.S)
    if len(scripts) != 1:
        raise RuntimeError(f"Expected 1 inline <script> in index.html, found {len(scripts)}")
    csp_hash = base64.b64encode(hashlib.sha256(scripts[0].encode("utf-8")).digest()).decode("ascii")

    vc_raw = VERCEL_JSON.read_text(encoding="utf-8")
    vc_updated = re.sub(r"sha256-[A-Za-z0-9+/=]+", f"sha256-{csp_hash}", vc_raw, count=1)
    VERCEL_JSON.write_text(vc_updated, encoding="utf-8")
    return hashed_name, len(pck_bytes), f"sha256-{csp_hash}"


def main() -> None:
    WEB_DIR.mkdir(parents=True, exist_ok=True)
    for stale in WEB_DIR.glob("game.*.pck"):
        stale.unlink()
    run_export("Windows Desktop", WIN_OUT)
    run_export("Web", WEB_DIR / "index.html")
    hashed_name, pck_sz, csp = bust_web_cache_and_sync_csp()
    print(f"BUILD_RELEASE_OK win={WIN_OUT.stat().st_size}B web_pck={hashed_name}({pck_sz}B) csp={csp}")


if __name__ == "__main__":
    main()
