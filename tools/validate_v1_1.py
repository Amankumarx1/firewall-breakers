"""Static project validator for Firewall Defenders v1.1.0."""

import glob
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        errors.append(msg)


# 1. project.godot version & display settings
pg = (ROOT / "project.godot").read_text(encoding="utf-8")
check('config/version="1.1.0"' in pg, "project.godot must be version 1.1.0")
check('GameplayLearningManager="*res://scripts/autoload/gameplay_learning_manager.gd"' in pg, "Missing GameplayLearningManager autoload")
check('NetworkManager="*res://scripts/autoload/network_manager.gd"' in pg, "Missing NetworkManager autoload")

# 2. All res:// references across .gd, .tscn, .tres
res_re = re.compile(r"res://[A-Za-z0-9_./\-]+")
for ext in ("*.gd", "*.tscn", "*.tres"):
    for p in glob.glob(str(ROOT / "**" / ext), recursive=True):
        if "releases" in p or ".godot" in p:
            continue
        txt = Path(p).read_text(encoding="utf-8")
        for m in res_re.findall(txt):
            disk = ROOT / m.replace("res://", "").replace("/", os.sep)
            if not disk.exists():
                errors.append(f"Broken res:// path {m} in {os.path.relpath(p, ROOT)}")

# 3. Verify Attack Mode / Learning Hub remain removed & only releases/v1.1.0 exists
rel_dirs = sorted(d.name for d in (ROOT / "releases").iterdir() if d.is_dir())
check(rel_dirs == ["v1.1.0"], f"Expected only ['v1.1.0'] in releases/, got {rel_dirs}")

# 4. Validate @onready paths in active scenes
def parse_tscn_nodes(tscn_path: Path) -> set[str]:
    nodes: set[str] = set()
    for line in tscn_path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if s.startswith("[node "):
            mn = re.search(r'name="([^"]+)"', s)
            if not mn:
                continue
            mp = re.search(r'parent="([^"]+)"', s)
            nodes.add("." if not mp else (mn.group(1) if mp.group(1) == "." else f"{mp.group(1)}/{mn.group(1)}"))
    return nodes


scene_pairs = [
    ("scenes/ui/screens/main_menu.tscn", "scripts/ui/main_menu.gd"),
    ("scenes/ui/screens/map_select.tscn", "scripts/ui/map_select.gd"),
    ("scenes/ui/screens/gameplay_ui.tscn", "scripts/ui/gameplay_ui.gd"),
    ("scenes/ui/screens/threat_forecast.tscn", "scripts/ui/threat_forecast.gd"),
    ("scenes/ui/screens/threat_report.tscn", "scripts/ui/threat_report.gd"),
    ("scenes/ui/screens/player_profile.tscn", "scripts/ui/player_profile.gd"),
    ("scenes/ui/screens/campaign_screen.tscn", "scripts/ui/campaign_screen.gd"),
    ("scenes/ui/screens/challenge_screen.tscn", "scripts/ui/challenge_screen.gd"),
    ("scenes/ui/screens/settings_screen.tscn", "scripts/ui/settings_screen.gd"),
    ("scenes/ui/screens/multiplayer_lobby.tscn", "scripts/ui/multiplayer_lobby.gd"),
    ("scenes/levels/level_01.tscn", "scripts/systems/level_controller.gd"),
]
onready_re = re.compile(r"@onready var [A-Za-z0-9_]+(?:\s*:\s*[^=]+)?=\s*\$([A-Za-z0-9_/]+)")
for tscn_rel, gd_rel in scene_pairs:
    nodes = parse_tscn_nodes(ROOT / tscn_rel)
    gd_src = (ROOT / gd_rel).read_text(encoding="utf-8")
    for path_ref in onready_re.findall(gd_src):
        check(path_ref in nodes, f"Broken @onready ${path_ref} in {gd_rel} (not in {tscn_rel})")

# 5. Validate JSON files
for jp in glob.glob(str(ROOT / "data" / "**" / "*.json"), recursive=True):
    try:
        json.loads(Path(jp).read_text(encoding="utf-8"))
    except Exception as ex:
        errors.append(f"Invalid JSON {os.path.relpath(jp, ROOT)}: {ex}")

ep_cfg = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
check('file_version="1.1.0.0"' in ep_cfg and "releases/v1.1.0/windows/FirewallDefenders.exe" in ep_cfg, "export_presets.cfg not set to v1.1.0")
check("releases/v1.1.0/web" in (ROOT / "vercel.json").read_text(encoding="utf-8"), "vercel.json not pointing to releases/v1.1.0/web")

print(f"@onready scene pairs checked: {len(scene_pairs)} | Errors: {len(errors)}")
for e in errors:
    print("ERROR:", e)
if errors:
    raise SystemExit(1)
print("V1_1_0_VALIDATION_PASS")
