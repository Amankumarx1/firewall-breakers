"""Data layer & safety validator for Firewall Breakers (MP-2)."""

import glob
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REQUIRED_UNITS = {"phishing_bait", "ddos_swarm", "sql_injection", "worm", "mini_worm", "trojan", "data_exfiltrator"}
REQUIRED_ABILITIES = {"scan", "spoof", "pivot", "obfuscate", "exfil"}
UNSAFE_PATTERNS = [
    r"\bnmap\b",
    r"\bsqlmap\b",
    r"\bmetasploit\b",
    r"\bmsfconsole\b",
    r"\bnc\s+-e\b",
    r"/bin/sh",
    r"SELECT\s+\*\s+FROM",
    r"OR\s+1=1",
]

errors: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        errors.append(msg)


tower_ids = {Path(p).stem for p in glob.glob(str(ROOT / "data/towers/*.tres"))}
unit_files = sorted(Path(p) for p in glob.glob(str(ROOT / "data/attack_units/*.tres")))
ability_files = sorted(Path(p) for p in glob.glob(str(ROOT / "data/abilities/*.tres")))
layout_files = sorted(Path(p) for p in glob.glob(str(ROOT / "data/defender_layouts/*.tres")))
mission_files = sorted(Path(p) for p in glob.glob(str(ROOT / "data/missions/*.tres")))

found_units: set[str] = set()
unit_texts: dict[str, str] = {}
for uf in unit_files:
    txt = uf.read_text(encoding="utf-8")
    unit_texts[uf.stem] = txt
    m_id = re.search(r'^id = "([^"]+)"', txt, re.M)
    check(m_id is not None and m_id.group(1) == uf.stem, f"Unit id mismatch in {uf.name}")
    if m_id:
        found_units.add(m_id.group(1))
    m_weak = re.search(r'weak_to_controls = Array\[String\]\(\[([^\]]*)\]\)', txt)
    if m_weak and m_weak.group(1).strip():
        for cid in re.findall(r'"([^"]+)"', m_weak.group(1)):
            check(cid in tower_ids, f"Unknown control id '{cid}' in {uf.name}")
    m_split = re.search(r'^splits_into = "([^"]+)"', txt, re.M)
    if m_split:
        check(m_split.group(1) in {p.stem for p in unit_files}, f"Missing splits_into '{m_split.group(1)}' in {uf.name}")

check(REQUIRED_UNITS.issubset(found_units), f"Missing required units: {sorted(REQUIRED_UNITS - found_units)}")

found_abilities: set[str] = set()
for af in ability_files:
    txt = af.read_text(encoding="utf-8")
    m_id = re.search(r'^id = "([^"]+)"', txt, re.M)
    check(m_id is not None and m_id.group(1) == af.stem, f"Ability id mismatch in {af.name}")
    if m_id:
        found_abilities.add(m_id.group(1))

check(REQUIRED_ABILITIES.issubset(found_abilities), f"Missing required abilities: {sorted(REQUIRED_ABILITIES - found_abilities)}")

layout_ids = {lf.stem for lf in layout_files}
for lf in layout_files:
    txt = lf.read_text(encoding="utf-8")
    for tid in re.findall(r'"tower_id":\s*"([^"]+)"', txt):
        check(tid in tower_ids, f"Invalid tower_id '{tid}' in {lf.name}")

check(len(mission_files) >= 2, f"Expected >= 2 missions, found {len(mission_files)}")
for mf in mission_files:
    txt = mf.read_text(encoding="utf-8")
    check('roe_scope = "' in txt and 'roe_authorization = "' in txt, f"Missing Rules of Engagement fields in {mf.name}")

# Verify res:// references & safety scan across new MP-2 files
res_re = re.compile(r"res://[A-Za-z0-9_./\-]+")
for p in unit_files + ability_files + layout_files + mission_files:
    txt = p.read_text(encoding="utf-8")
    for ref in res_re.findall(txt):
        disk = ROOT / ref.replace("res://", "")
        check(disk.exists(), f"Broken res:// path {ref} in {p.name}")
    for pat in UNSAFE_PATTERNS:
        check(re.search(pat, txt, re.I) is None, f"Unsafe pattern '{pat}' detected in {p.name}")

print(f"Units={len(unit_files)} Abilities={len(ability_files)} Layouts={len(layout_files)} Missions={len(mission_files)} Errors={len(errors)}")
for e in errors:
    print("ERROR:", e)
if errors:
    sys.exit(1)
print("BREAKERS_DATA_VALIDATOR_PASS")
