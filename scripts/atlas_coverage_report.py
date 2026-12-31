#!/usr/bin/env python3
"""
Atlas 195-Chunk Coverage Auditor.

Reports exact unique phrase coverage across:
  - Forces (forceBoards)
  - Scenes (illustrated scenes + hotspots)
  - StoryChains (all 3-stop chains available for Studio & Storyboards)
  - Storyboards (illustrated 3-panel comic storyboards)
across both ios/Speaking/Resources/seed_data.json and packs/daily-80-20-expansion-v1.json,
and verifies every referenced imageName exists inside ios/Speaking/Resources/Visuals/.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SEED_PATH = ROOT / "ios/Speaking/Resources/seed_data.json"
EXP_PATH = ROOT / "packs/daily-80-20-expansion-v1.json"
VISUALS_DIR = ROOT / "ios/Speaking/Resources/Visuals"


def asset_exists(name: str) -> bool:
    for ext in ("jpg", "jpeg", "png", "webp"):
        if (VISUALS_DIR / f"{name}.{ext}").exists():
            return True
    return False


def main() -> int:
    seed = json.loads(SEED_PATH.read_text(encoding="utf-8"))
    exp = json.loads(EXP_PATH.read_text(encoding="utf-8"))

    all_phrases = seed["phrases"] + exp["phrases"]
    seed_ids = {p["id"] for p in seed["phrases"]}
    exp_ids = {p["id"] for p in exp["phrases"]}
    all_ids = seed_ids | exp_ids

    all_chains = seed.get("chains", []) + exp.get("chains", [])
    chain_map = {c["id"]: c for c in all_chains}

    packs = [("seed", seed), ("expansion", exp)]
    verb_physics = []
    scenes = []
    force_boards = []
    storyboards = []

    for _, pack in packs:
        vis = pack.get("visuals") or {}
        verb_physics.extend(vis.get("verbPhysics", []))
        scenes.extend(vis.get("scenes", []))
        force_boards.extend(vis.get("forceBoards", []))
        storyboards.extend(vis.get("storyboards", []))

    force_ids = {i["phraseId"] for b in force_boards for i in b.get("items", [])}
    scene_ids = {h["phraseId"] for s in scenes for h in s.get("hotspots", [])}
    chain_phrase_ids = {nid for c in all_chains for nid in c.get("nodeIds", [])}
    sb_phrase_ids = set()
    for sb in storyboards:
        ch = chain_map.get(sb["chainId"])
        if ch:
            sb_phrase_ids.update(ch.get("nodeIds", []))

    missing_assets: list[str] = []
    for s in scenes:
        if not asset_exists(s["imageName"]):
            missing_assets.append(f"scene:{s['id']} -> {s['imageName']}")
    for sb in storyboards:
        for p in sb.get("panels", []):
            if not asset_exists(p["imageName"]):
                missing_assets.append(f"storyboard:{sb['id']}[{p['index']}] -> {p['imageName']}")

    def pct(n: int, total: int) -> str:
        return f"{(n / total * 100):.1f}%" if total else "0.0%"

    print("=== ATLAS 195-CHUNK COVERAGE REPORT ===")
    print(f"Total Phrases: {len(all_ids)} ({len(seed_ids)} seed + {len(exp_ids)} expansion)")
    print(f"Verb Physics:  {len(verb_physics)} verbs")
    print(
        f"Forces:        {len(force_ids & all_ids):3d}/{len(all_ids)} ({pct(len(force_ids & all_ids), len(all_ids))}) "
        f"[seed {len(force_ids & seed_ids)}/{len(seed_ids)}, exp {len(force_ids & exp_ids)}/{len(exp_ids)}] "
        f"across {len(force_boards)} boards"
    )
    print(
        f"Scenes:        {len(scene_ids & all_ids):3d}/{len(all_ids)} ({pct(len(scene_ids & all_ids), len(all_ids))}) "
        f"[seed {len(scene_ids & seed_ids)}/{len(seed_ids)}, exp {len(scene_ids & exp_ids)}/{len(exp_ids)}] "
        f"across {len(scenes)} scenes"
    )
    print(
        f"StoryChains:   {len(chain_phrase_ids & all_ids):3d}/{len(all_ids)} ({pct(len(chain_phrase_ids & all_ids), len(all_ids))}) "
        f"[seed {len(chain_phrase_ids & seed_ids)}/{len(seed_ids)}, exp {len(chain_phrase_ids & exp_ids)}/{len(exp_ids)}] "
        f"across {len(all_chains)} chains"
    )
    print(
        f"Storyboards:   {len(sb_phrase_ids & all_ids):3d}/{len(all_ids)} ({pct(len(sb_phrase_ids & all_ids), len(all_ids))}) "
        f"[seed {len(sb_phrase_ids & seed_ids)}/{len(seed_ids)}, exp {len(sb_phrase_ids & exp_ids)}/{len(exp_ids)}] "
        f"across {len(storyboards)} illustrated stories"
    )

    if missing_assets:
        print(f"\nMISSING ASSETS ({len(missing_assets)}):", file=sys.stderr)
        for m in missing_assets:
            print(f"  x {m}", file=sys.stderr)
        return 1

    print("\nAssets check: OK (all referenced scene & storyboard images exist).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
