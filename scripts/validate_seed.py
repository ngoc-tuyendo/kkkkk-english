#!/usr/bin/env python3
"""
Automated validator for Speaking Content Pack / seed_data.json (v1.0).

Enforces:
1. Schema structural rules matching guide/schema.json (with optional jsonschema Draft 2020-12 check).
2. All 8 DataValidator rules from guide/spec.md:
   - Rule 1: schemaVersion == 1
   - Rule 2: Unique kebab-case IDs across phrases, lanes, chains
   - Rule 3: Cross-verb targetId existence & target.verb != source.verb
   - Rule 4: Exact single-occurrence, non-overlapping spans for CrossExample
   - Rule 5: SpectrumLane shape invariants (scale, contrast, perspective)
   - Rule 6: StoryChain 3-stop invariants (3 distinct verbs, 2 links, 3 exact non-overlapping spans)
   - Rule 7: Non-empty fields, valid tier (1|2), valid SF Symbol pattern, valid enums
   - Rule 8: Coverage check (0 orphan phrases outside Spectrum Lanes; strict mode option)
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path
from typing import Any

KEBAB_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
VERB_RE = re.compile(r"^[A-Z][A-Z0-9_]{1,15}$")
SF_SYMBOL_RE = re.compile(r"^[a-z0-9]+(?:\.[a-z0-9]+)*$")

VALID_PALETTES = {"blue", "violet", "orange", "teal", "emerald", "rose", "indigo", "amber"}
VALID_CHUNK_CLASSES = {"core", "semi-fixed", "fixed"}
VALID_LANE_SHAPES = {"scale", "contrast", "perspective"}
VALID_LOGIC_TYPES = {
    "cause-effect",
    "problem-solution",
    "cause-result",
    "contrast-shift",
    "condition-outcome",
}
VALID_ACADEMIC_SLOTS = {"opener", "core", "closer"}
VALID_ACADEMIC_CONTEXTS = {"presentation", "qa"}


def find_exact_occurrences(haystack: str, needle: str) -> list[tuple[int, int]]:
    if not needle:
        return []
    matches: list[tuple[int, int]] = []
    start = 0
    while True:
        idx = haystack.find(needle, start)
        if idx == -1:
            break
        matches.append((idx, idx + len(needle)))
        start = idx + 1
    return matches


def ranges_overlap(r1: tuple[int, int], r2: tuple[int, int]) -> bool:
    return not (r1[1] <= r2[0] or r2[1] <= r1[0])


def has_clean_word_boundaries(haystack: str, span_range: tuple[int, int]) -> bool:
    start, end = span_range
    if start > 0 and haystack[start - 1].isalnum() and haystack[start].isalnum():
        return False
    if end < len(haystack) and haystack[end - 1].isalnum() and haystack[end].isalnum():
        return False
    return True


def validate_content_pack(
    data: dict[str, Any],
    schema_path: Path | None = None,
    strict_coverage: bool = True,
) -> tuple[list[str], list[str], dict[str, Any]]:
    errors: list[str] = []
    warnings: list[str] = []

    # Optional jsonschema check if library & schema are available
    if schema_path and schema_path.exists():
        try:
            import jsonschema  # type: ignore

            schema = json.loads(schema_path.read_text(encoding="utf-8"))
            validator = jsonschema.Draft202012Validator(schema)
            for err in sorted(validator.iter_errors(data), key=lambda e: list(e.path)):
                loc = ".".join(str(p) for p in err.path) or "<root>"
                errors.append(f"[Schema] {loc}: {err.message}")
        except ImportError:
            pass

    # Rule 1: schemaVersion & root keys
    if data.get("schemaVersion") != 1:
        errors.append(f"[Rule 1] schemaVersion must be 1, got {data.get('schemaVersion')!r}")

    pack_id = data.get("packId", "")
    if not isinstance(pack_id, str) or not KEBAB_RE.match(pack_id):
        errors.append(f"[Rule 2] Invalid packId: {pack_id!r}")

    if not isinstance(data.get("title"), str) or not data["title"].strip():
        errors.append("[Rule 7] Root title must be a non-empty string")

    # Verbs metadata
    verbs_list = data.get("verbs", [])
    declared_verbs: set[str] = set()
    if verbs_list is not None:
        if not isinstance(verbs_list, list) or len(verbs_list) == 0:
            errors.append("[Rule 7] verbs must be a non-empty list when provided")
        else:
            for v in verbs_list:
                vid = v.get("id", "")
                if not isinstance(vid, str) or not VERB_RE.match(vid):
                    errors.append(f"[Rule 7] Invalid verb id: {vid!r}")
                elif vid in declared_verbs:
                    errors.append(f"[Rule 2] Duplicate verb id: {vid}")
                else:
                    declared_verbs.add(vid)
                if v.get("palette") not in VALID_PALETTES:
                    errors.append(f"[Rule 7] Verb {vid} has invalid palette: {v.get('palette')!r}")

    # Rule 2 & 7: Phrases basic validation + uniqueness
    phrases = data.get("phrases")
    if not isinstance(phrases, list) or len(phrases) == 0:
        errors.append("[Rule 7] phrases must be a non-empty array")
        return errors, warnings, {}

    phrase_map: dict[str, dict[str, Any]] = {}
    verb_counts: Counter[str] = Counter()
    tier_counts: Counter[int] = Counter()
    chunk_class_counts: Counter[str] = Counter()
    ving_count = 0

    for idx, p in enumerate(phrases):
        pid = p.get("id", "")
        if not isinstance(pid, str) or not KEBAB_RE.match(pid):
            errors.append(f"[Rule 2] phrases[{idx}] invalid kebab-case id: {pid!r}")
            continue
        if pid in phrase_map:
            errors.append(f"[Rule 2] Duplicate phrase id: {pid}")
            continue
        phrase_map[pid] = p

        verb = p.get("verb", "")
        if not isinstance(verb, str) or not VERB_RE.match(verb):
            errors.append(f"[Rule 7] Phrase '{pid}' invalid verb: {verb!r}")
        else:
            verb_counts[verb] += 1
            if declared_verbs and verb not in declared_verbs:
                errors.append(f"[Rule 7] Phrase '{pid}' uses undeclared verb '{verb}'")

        if p.get("chunkClass") not in VALID_CHUNK_CLASSES:
            errors.append(f"[Rule 7] Phrase '{pid}' invalid chunkClass: {p.get('chunkClass')!r}")
        else:
            chunk_class_counts[p["chunkClass"]] += 1

        tier = p.get("tier")
        if tier not in (1, 2):
            errors.append(f"[Rule 7] Phrase '{pid}' invalid tier: {tier!r}")
        else:
            tier_counts[tier] += 1

        icon = p.get("icon", "")
        if not isinstance(icon, str) or not SF_SYMBOL_RE.match(icon):
            errors.append(f"[Rule 7] Phrase '{pid}' invalid SF Symbol icon: {icon!r}")

        for req_str, max_len in (("phrase", 100), ("nuanceTag", 48), ("meaning", 160)):
            val = p.get(req_str, "")
            if not isinstance(val, str) or not val.strip():
                errors.append(f"[Rule 7] Phrase '{pid}' missing/empty '{req_str}'")
            elif len(val) > max_len:
                errors.append(f"[Schema] Phrase '{pid}' '{req_str}' exceeds maxLength {max_len} (len={len(val)})")

        if not isinstance(p.get("trapNote"), str):
            errors.append(f"[Rule 7] Phrase '{pid}' trapNote must be a string")
        elif len(p["trapNote"]) > 280:
            errors.append(f"[Schema] Phrase '{pid}' trapNote exceeds maxLength 280 (len={len(p['trapNote'])})")

        if not isinstance(p.get("vIngTrap"), bool):
            errors.append(f"[Rule 7] Phrase '{pid}' vIngTrap must be a boolean")
        elif p["vIngTrap"]:
            ving_count += 1

    # Rule 3 & 4: CrossExample validation
    logic_counts_examples: Counter[str] = Counter()
    for pid, p in phrase_map.items():
        ex = p.get("example")
        if not isinstance(ex, dict):
            errors.append(f"[Rule 3] Phrase '{pid}' missing example object")
            continue

        lt = ex.get("logicType")
        if lt not in VALID_LOGIC_TYPES:
            errors.append(f"[Rule 7] Phrase '{pid}' invalid example.logicType: {lt!r}")
        else:
            logic_counts_examples[lt] += 1

        target_id = ex.get("targetId", "")
        if target_id not in phrase_map:
            errors.append(f"[Rule 3] Phrase '{pid}' targetId '{target_id}' does not exist")
        else:
            target_verb = phrase_map[target_id].get("verb")
            if target_verb == p.get("verb"):
                errors.append(
                    f"[Rule 3] Phrase '{pid}' ({p.get('verb')}) points to same-verb target '{target_id}' ({target_verb})"
                )

        sent_en = ex.get("fullSentenceEn", "")
        sent_vi = ex.get("fullSentenceVi", "")
        c1 = ex.get("clause1En", "")
        c2 = ex.get("clause2En", "")

        if not isinstance(sent_en, str) or len(sent_en.strip()) < 8:
            errors.append(f"[Rule 7] Phrase '{pid}' fullSentenceEn too short or missing")
            continue
        if not isinstance(sent_vi, str) or len(sent_vi.strip()) < 6:
            errors.append(f"[Rule 7] Phrase '{pid}' fullSentenceVi too short or missing")

        m1 = find_exact_occurrences(sent_en, c1)
        m2 = find_exact_occurrences(sent_en, c2)

        if len(m1) != 1:
            errors.append(
                f"[Rule 4] Phrase '{pid}' clause1En {c1!r} matched {len(m1)} times in fullSentenceEn: {sent_en!r}"
            )
        if len(m2) != 1:
            errors.append(
                f"[Rule 4] Phrase '{pid}' clause2En {c2!r} matched {len(m2)} times in fullSentenceEn: {sent_en!r}"
            )
        if len(m1) == 1 and not has_clean_word_boundaries(sent_en, m1[0]):
            errors.append(f"[Rule 4] Phrase '{pid}' clause1En {c1!r} cuts across word boundary in {sent_en!r}")
        if len(m2) == 1 and not has_clean_word_boundaries(sent_en, m2[0]):
            errors.append(f"[Rule 4] Phrase '{pid}' clause2En {c2!r} cuts across word boundary in {sent_en!r}")
        if len(m1) == 1 and len(m2) == 1 and ranges_overlap(m1[0], m2[0]):
            errors.append(
                f"[Rule 4] Phrase '{pid}' clause1En {c1!r} and clause2En {c2!r} overlap in fullSentenceEn"
            )

    # Rule 5: SpectrumLane validation + coverage tracking
    lanes = data.get("lanes", [])
    if not isinstance(lanes, list) or len(lanes) == 0:
        errors.append("[Rule 5] lanes must be a non-empty array")
        lanes = []

    lane_ids: set[str] = set()
    lane_shape_counts: Counter[str] = Counter()
    covered_phrases: set[str] = set()

    for idx, lane in enumerate(lanes):
        lid = lane.get("id", "")
        if not isinstance(lid, str) or not KEBAB_RE.match(lid):
            errors.append(f"[Rule 2] lanes[{idx}] invalid kebab-case id: {lid!r}")
            continue
        if lid in lane_ids:
            errors.append(f"[Rule 2] Duplicate lane id: {lid}")
            continue
        lane_ids.add(lid)

        shape = lane.get("shape")
        if shape not in VALID_LANE_SHAPES:
            errors.append(f"[Rule 5] Lane '{lid}' invalid shape: {shape!r}")
            continue
        lane_shape_counts[shape] += 1

        if not lane.get("title", "").strip() or not lane.get("subtitle", "").strip():
            errors.append(f"[Rule 7] Lane '{lid}' missing title or subtitle")

        if shape == "scale":
            items = lane.get("items")
            if not isinstance(items, list) or len(items) < 2:
                errors.append(f"[Rule 5] Scale lane '{lid}' must have >= 2 items")
            else:
                if len(set(items)) != len(items):
                    errors.append(f"[Rule 5] Scale lane '{lid}' has duplicate item IDs")
                for ref_id in items:
                    if ref_id not in phrase_map:
                        errors.append(f"[Rule 5] Scale lane '{lid}' references missing phrase '{ref_id}'")
                    else:
                        covered_phrases.add(ref_id)
                uturn = lane.get("uturnId")
                if uturn is not None and uturn not in items:
                    errors.append(f"[Rule 5] Scale lane '{lid}' uturnId '{uturn}' not in items")

        elif shape == "contrast":
            left_title = lane.get("leftTitle", "")
            right_title = lane.get("rightTitle", "")
            left_ids = lane.get("leftIds")
            right_ids = lane.get("rightIds")
            if not left_title.strip() or not right_title.strip():
                errors.append(f"[Rule 5] Contrast lane '{lid}' missing leftTitle or rightTitle")
            if not isinstance(left_ids, list) or len(left_ids) < 1:
                errors.append(f"[Rule 5] Contrast lane '{lid}' must have >= 1 leftIds")
                left_ids = []
            if not isinstance(right_ids, list) or len(right_ids) < 1:
                errors.append(f"[Rule 5] Contrast lane '{lid}' must have >= 1 rightIds")
                right_ids = []
            if len(set(left_ids)) != len(left_ids):
                errors.append(f"[Rule 5] Contrast lane '{lid}' has duplicate leftIds")
            if len(set(right_ids)) != len(right_ids):
                errors.append(f"[Rule 5] Contrast lane '{lid}' has duplicate rightIds")
            overlap = set(left_ids) & set(right_ids)
            if overlap:
                errors.append(f"[Rule 5] Contrast lane '{lid}' shares IDs between left and right: {sorted(overlap)}")
            for ref_id in list(left_ids) + list(right_ids):
                if ref_id not in phrase_map:
                    errors.append(f"[Rule 5] Contrast lane '{lid}' references missing phrase '{ref_id}'")
                else:
                    covered_phrases.add(ref_id)

        elif shape == "perspective":
            pairs = lane.get("pairs")
            if not isinstance(pairs, list) or len(pairs) < 1:
                errors.append(f"[Rule 5] Perspective lane '{lid}' must have >= 1 pairs")
            else:
                for p_idx, pair in enumerate(pairs):
                    a = pair.get("a", "")
                    b = pair.get("b", "")
                    lbl = pair.get("label", "")
                    if not lbl.strip():
                        errors.append(f"[Rule 5] Perspective lane '{lid}' pair[{p_idx}] missing label")
                    if a == b:
                        errors.append(f"[Rule 5] Perspective lane '{lid}' pair[{p_idx}] has identical a == b ({a})")
                    for ref_id in (a, b):
                        if ref_id not in phrase_map:
                            errors.append(
                                f"[Rule 5] Perspective lane '{lid}' pair[{p_idx}] references missing phrase '{ref_id}'"
                            )
                        else:
                            covered_phrases.add(ref_id)

    # Rule 6: StoryChain validation
    chains = data.get("chains", [])
    if not isinstance(chains, list):
        errors.append("[Rule 6] chains must be an array")
        chains = []

    chain_ids: set[str] = set()
    chain_start_verbs: Counter[str] = Counter()
    chain_logic_counts: Counter[str] = Counter()

    for idx, ch in enumerate(chains):
        cid = ch.get("id", "")
        if not isinstance(cid, str) or not KEBAB_RE.match(cid):
            errors.append(f"[Rule 2] chains[{idx}] invalid kebab-case id: {cid!r}")
            continue
        if cid in chain_ids:
            errors.append(f"[Rule 2] Duplicate chain id: {cid}")
            continue
        chain_ids.add(cid)

        node_ids = ch.get("nodeIds", [])
        links = ch.get("links", [])
        spans = ch.get("spans", [])
        full_en = ch.get("fullEn", "")
        full_vi = ch.get("fullVi", "")

        if not ch.get("title", "").strip():
            errors.append(f"[Rule 7] Chain '{cid}' missing title")
        if len(node_ids) != 3:
            errors.append(f"[Rule 6] Chain '{cid}' must have exactly 3 nodeIds, got {len(node_ids)}")
            continue
        if len(links) != 2:
            errors.append(f"[Rule 6] Chain '{cid}' must have exactly 2 links, got {len(links)}")
        if len(spans) != 3:
            errors.append(f"[Rule 6] Chain '{cid}' must have exactly 3 spans, got {len(spans)}")
            continue

        for lt in links:
            if lt not in VALID_LOGIC_TYPES:
                errors.append(f"[Rule 6] Chain '{cid}' invalid link logicType: {lt!r}")
            else:
                chain_logic_counts[lt] += 1

        missing_nodes = [nid for nid in node_ids if nid not in phrase_map]
        if missing_nodes:
            errors.append(f"[Rule 6] Chain '{cid}' references missing nodeIds: {missing_nodes}")
        else:
            verbs_in_chain = [phrase_map[nid]["verb"] for nid in node_ids]
            chain_start_verbs[verbs_in_chain[0]] += 1
            if len(set(verbs_in_chain)) != 3:
                errors.append(
                    f"[Rule 6] Chain '{cid}' must span 3 distinct verbs, got {verbs_in_chain} for {node_ids}"
                )

        if not isinstance(full_en, str) or len(full_en.strip()) < 15:
            errors.append(f"[Rule 7] Chain '{cid}' fullEn too short or missing")
            continue
        if not isinstance(full_vi, str) or len(full_vi.strip()) < 10:
            errors.append(f"[Rule 7] Chain '{cid}' fullVi too short or missing")

        span_ranges: list[tuple[int, int]] = []
        for s_idx, sp in enumerate(spans):
            matches = find_exact_occurrences(full_en, sp)
            if len(matches) != 1:
                errors.append(
                    f"[Rule 6] Chain '{cid}' spans[{s_idx}] {sp!r} matched {len(matches)} times in fullEn: {full_en!r}"
                )
            else:
                span_ranges.append(matches[0])

        if len(span_ranges) == 3:
            for s_idx, sr in enumerate(span_ranges):
                if not has_clean_word_boundaries(full_en, sr):
                    errors.append(
                        f"[Rule 6] Chain '{cid}' spans[{s_idx}] ({spans[s_idx]!r}) cuts across word boundary"
                    )
            for i in range(3):
                for j in range(i + 1, 3):
                    if ranges_overlap(span_ranges[i], span_ranges[j]):
                        errors.append(
                            f"[Rule 6] Chain '{cid}' spans[{i}] ({spans[i]!r}) and spans[{j}] ({spans[j]!r}) overlap"
                        )

    # Rule 8: Coverage check
    orphans = sorted(set(phrase_map.keys()) - covered_phrases)
    if orphans:
        msg = f"[Rule 8] {len(orphans)} orphan phrases not in any SpectrumLane: {orphans[:15]}"
        if strict_coverage:
            errors.append(msg)
        else:
            warnings.append(msg)

    # Nuance Axes validation (optional extension field)
    axes = data.get("axes")
    axis_ids: set[str] = set()
    axis_stop_total = 0
    if axes is not None:
        if not isinstance(axes, list):
            errors.append("[Rule 7] axes must be an array when provided")
        else:
            for idx, ax in enumerate(axes):
                aid = ax.get("id", "")
                if not isinstance(aid, str) or not KEBAB_RE.match(aid):
                    errors.append(f"[Rule 2] axes[{idx}] invalid kebab-case id: {aid!r}")
                    continue
                if aid in axis_ids:
                    errors.append(f"[Rule 2] Duplicate axis id: {aid}")
                    continue
                axis_ids.add(aid)

                for key in ("title", "leftAnchor", "rightAnchor"):
                    if not isinstance(ax.get(key), str) or not ax[key].strip():
                        errors.append(f"[Rule 7] Axis '{aid}' missing '{key}'")

                stops = ax.get("stops")
                if not isinstance(stops, list) or len(stops) < 2:
                    errors.append(f"[Rule 7] Axis '{aid}' must have >= 2 stops")
                    continue
                seen_stop_ids: set[str] = set()
                for s_idx, st in enumerate(stops):
                    spid = st.get("phraseId", "")
                    if spid in seen_stop_ids:
                        errors.append(f"[Rule 2] Axis '{aid}' duplicate stop phraseId '{spid}'")
                    seen_stop_ids.add(spid)
                    if spid not in phrase_map:
                        errors.append(f"[Rule 5] Axis '{aid}' stop[{s_idx}] references missing phrase '{spid}'")
                    for key in ("shortTag", "shortMeaning", "boundaryNote"):
                        if not isinstance(st.get(key), str) or not st[key].strip():
                            errors.append(f"[Rule 7] Axis '{aid}' stop '{spid}' missing '{key}'")
                    axis_stop_total += 1

    # Academic Pack validation (optional extension field)
    academic = data.get("academic")
    academic_stats: dict[str, int] = {}
    if academic is not None:
        if not isinstance(academic, dict):
            errors.append("[Rule 7] academic must be an object when provided")
        else:
            ac_groups = academic.get("groups", [])
            ac_chunks = academic.get("chunks", [])
            ac_formulas = academic.get("formulas", [])
            ac_prompts = academic.get("qaPrompts", [])
            ac_sprints = academic.get("flowSprints", [])
            ac_presets = academic.get("domainPresets", [])

            group_map: dict[str, dict[str, Any]] = {}
            for idx, grp in enumerate(ac_groups):
                gid = grp.get("id", "")
                if not isinstance(gid, str) or not KEBAB_RE.match(gid):
                    errors.append(f"[Rule 2] academic.groups[{idx}] invalid kebab-case id: {gid!r}")
                    continue
                if gid in group_map:
                    errors.append(f"[Rule 2] Duplicate academic group id: {gid}")
                    continue
                if grp.get("slot") not in VALID_ACADEMIC_SLOTS:
                    errors.append(f"[Rule 7] Academic group '{gid}' invalid slot: {grp.get('slot')!r}")
                if not isinstance(grp.get("icon"), str) or not SF_SYMBOL_RE.match(grp["icon"]):
                    errors.append(f"[Rule 7] Academic group '{gid}' invalid SF Symbol icon: {grp.get('icon')!r}")
                for key in ("title", "subtitleVi"):
                    if not isinstance(grp.get(key), str) or not grp[key].strip():
                        errors.append(f"[Rule 7] Academic group '{gid}' missing '{key}'")
                group_map[gid] = grp

            chunk_map: dict[str, dict[str, Any]] = {}
            for idx, ch in enumerate(ac_chunks):
                cid = ch.get("id", "")
                if not isinstance(cid, str) or not KEBAB_RE.match(cid):
                    errors.append(f"[Rule 2] academic.chunks[{idx}] invalid kebab-case id: {cid!r}")
                    continue
                if cid in chunk_map:
                    errors.append(f"[Rule 2] Duplicate academic chunk id: {cid}")
                    continue
                slot = ch.get("slot")
                if slot not in VALID_ACADEMIC_SLOTS:
                    errors.append(f"[Rule 7] Academic chunk '{cid}' invalid slot: {slot!r}")
                gid = ch.get("groupId", "")
                if gid not in group_map:
                    errors.append(f"[Rule 5] Academic chunk '{cid}' references missing groupId '{gid}'")
                elif group_map[gid].get("slot") != slot:
                    errors.append(f"[Rule 5] Academic chunk '{cid}' slot '{slot}' mismatches group '{gid}' slot '{group_map[gid].get('slot')}'")
                for key in ("template", "spokenForm", "grammarTag", "meaningVi", "nuanceNote"):
                    if not isinstance(ch.get(key), str) or not ch[key].strip():
                        errors.append(f"[Rule 7] Academic chunk '{cid}' missing '{key}'")
                chunk_map[cid] = ch

            def check_three_spans(label: str, text: str, s1: str, s2: str, s3: str) -> None:
                spans = [("openerSpan", s1), ("coreSpan", s2), ("closerSpan", s3)]
                found_ranges: list[tuple[str, tuple[int, int]]] = []
                for name, sp in spans:
                    matches = find_exact_occurrences(text, sp)
                    if len(matches) != 1:
                        errors.append(f"[Rule 4] {label} {name} {sp!r} matched {len(matches)} times in {text!r}")
                    else:
                        found_ranges.append((name, matches[0]))
                if len(found_ranges) == 3:
                    for i in range(3):
                        for j in range(i + 1, 3):
                            if ranges_overlap(found_ranges[i][1], found_ranges[j][1]):
                                errors.append(f"[Rule 4] {label} {found_ranges[i][0]} and {found_ranges[j][0]} overlap")

            formula_map: dict[str, dict[str, Any]] = {}
            example_ids: set[str] = set()
            for idx, fm in enumerate(ac_formulas):
                fid = fm.get("id", "")
                if not isinstance(fid, str) or not KEBAB_RE.match(fid):
                    errors.append(f"[Rule 2] academic.formulas[{idx}] invalid kebab-case id: {fid!r}")
                    continue
                if fid in formula_map:
                    errors.append(f"[Rule 2] Duplicate academic formula id: {fid}")
                    continue
                if fm.get("context") not in VALID_ACADEMIC_CONTEXTS:
                    errors.append(f"[Rule 7] Academic formula '{fid}' invalid context: {fm.get('context')!r}")
                if not isinstance(fm.get("icon"), str) or not SF_SYMBOL_RE.match(fm["icon"]):
                    errors.append(f"[Rule 7] Academic formula '{fid}' invalid SF Symbol icon: {fm.get('icon')!r}")
                for key in ("title", "subtitleVi", "triggerVi"):
                    if not isinstance(fm.get(key), str) or not fm[key].strip():
                        errors.append(f"[Rule 7] Academic formula '{fid}' missing '{key}'")
                for field, expected_slot in (
                    ("openerGroupIds", "opener"),
                    ("coreGroupIds", "core"),
                    ("closerGroupIds", "closer"),
                ):
                    gids = fm.get(field, [])
                    if not isinstance(gids, list) or len(gids) == 0:
                        errors.append(f"[Rule 5] Academic formula '{fid}' {field} must be non-empty")
                    else:
                        for gid in gids:
                            if gid not in group_map:
                                errors.append(f"[Rule 5] Academic formula '{fid}' references missing group '{gid}'")
                            elif group_map[gid].get("slot") != expected_slot:
                                errors.append(f"[Rule 5] Academic formula '{fid}' group '{gid}' is not slot '{expected_slot}'")
                examples = fm.get("examples", [])
                if not isinstance(examples, list) or len(examples) == 0:
                    errors.append(f"[Rule 7] Academic formula '{fid}' must have >= 1 example")
                for ex in examples:
                    eid = ex.get("id", "")
                    if not isinstance(eid, str) or not KEBAB_RE.match(eid):
                        errors.append(f"[Rule 2] Academic formula '{fid}' invalid example id: {eid!r}")
                        continue
                    if eid in example_ids:
                        errors.append(f"[Rule 2] Duplicate academic example id: {eid}")
                    example_ids.add(eid)
                    for id_key, expected_slot in (
                        ("openerId", "opener"),
                        ("coreId", "core"),
                        ("closerId", "closer"),
                    ):
                        cid = ex.get(id_key, "")
                        if cid not in chunk_map:
                            errors.append(f"[Rule 5] Academic example '{eid}' references missing {id_key} '{cid}'")
                        elif chunk_map[cid].get("slot") != expected_slot:
                            errors.append(f"[Rule 5] Academic example '{eid}' {id_key} '{cid}' has wrong slot")
                    check_three_spans(
                        f"Academic example '{eid}'",
                        ex.get("fullEn", ""),
                        ex.get("openerSpan", ""),
                        ex.get("coreSpan", ""),
                        ex.get("closerSpan", ""),
                    )
                formula_map[fid] = fm

            prompt_ids: set[str] = set()
            for idx, pr in enumerate(ac_prompts):
                pid = pr.get("id", "")
                if not isinstance(pid, str) or not KEBAB_RE.match(pid):
                    errors.append(f"[Rule 2] academic.qaPrompts[{idx}] invalid kebab-case id: {pid!r}")
                    continue
                if pid in prompt_ids:
                    errors.append(f"[Rule 2] Duplicate academic qaPrompt id: {pid}")
                prompt_ids.add(pid)
                if pr.get("formulaId") not in formula_map:
                    errors.append(f"[Rule 5] Academic qaPrompt '{pid}' references missing formula '{pr.get('formulaId')}'")
                check_three_spans(
                    f"Academic qaPrompt '{pid}'",
                    pr.get("modelAnswerEn", ""),
                    pr.get("openerSpan", ""),
                    pr.get("coreSpan", ""),
                    pr.get("closerSpan", ""),
                )

            sprint_ids: set[str] = set()
            for idx, sp in enumerate(ac_sprints):
                sid = sp.get("id", "")
                if not isinstance(sid, str) or not KEBAB_RE.match(sid):
                    errors.append(f"[Rule 2] academic.flowSprints[{idx}] invalid kebab-case id: {sid!r}")
                    continue
                if sid in sprint_ids:
                    errors.append(f"[Rule 2] Duplicate academic flowSprint id: {sid}")
                sprint_ids.add(sid)
                steps = sp.get("steps", [])
                if len(steps) != 3:
                    errors.append(f"[Rule 6] Academic flowSprint '{sid}' must have exactly 3 steps")
                for st_idx, st in enumerate(steps):
                    if st.get("formulaId") not in formula_map:
                        errors.append(f"[Rule 5] Academic flowSprint '{sid}' step[{st_idx}] references missing formula '{st.get('formulaId')}'")
                    check_three_spans(
                        f"Academic flowSprint '{sid}' step[{st_idx}]",
                        st.get("lineEn", ""),
                        st.get("openerSpan", ""),
                        st.get("coreSpan", ""),
                        st.get("closerSpan", ""),
                    )

            preset_ids: set[str] = set()
            for idx, pre in enumerate(ac_presets):
                pre_id = pre.get("id", "")
                if not isinstance(pre_id, str) or not KEBAB_RE.match(pre_id):
                    errors.append(f"[Rule 2] academic.domainPresets[{idx}] invalid kebab-case id: {pre_id!r}")
                    continue
                if pre_id in preset_ids:
                    errors.append(f"[Rule 2] Duplicate academic domainPreset id: {pre_id}")
                preset_ids.add(pre_id)

            academic_stats = {
                "academicGroups": len(group_map),
                "academicChunks": len(chunk_map),
                "academicFormulas": len(formula_map),
                "academicExamples": len(example_ids),
                "academicQAPrompts": len(prompt_ids),
                "academicFlowSprints": len(sprint_ids),
                "academicPresets": len(preset_ids),
            }

    # Visual Atlas Pack validation (optional extension field)
    visuals = data.get("visuals")
    visual_stats: dict[str, int] = {}
    if visuals is not None:
        if not isinstance(visuals, dict):
            errors.append("[Rule 7] visuals must be an object when provided")
        else:
            vp_list = visuals.get("verbPhysics", [])
            sc_list = visuals.get("scenes", [])
            fb_list = visuals.get("forceBoards", [])
            sb_list = visuals.get("storyboards", [])

            seen_vp_verbs: set[str] = set()
            for vp in vp_list:
                v = vp.get("verb", "")
                if v in seen_vp_verbs:
                    errors.append(f"[Rule 2] Duplicate verbPhysics verb: {v}")
                seen_vp_verbs.add(v)
                for pid in vp.get("featuredPhraseIds", []):
                    if pid not in phrase_map:
                        errors.append(f"[Rule 5] verbPhysics '{v}' references missing phrase '{pid}'")

            seen_scene_ids: set[str] = set()
            hotspot_total = 0
            for sc in sc_list:
                sid = sc.get("id", "")
                if not isinstance(sid, str) or not KEBAB_RE.match(sid):
                    errors.append(f"[Rule 2] Invalid scene id: {sid!r}")
                elif sid in seen_scene_ids:
                    errors.append(f"[Rule 2] Duplicate scene id: {sid}")
                seen_scene_ids.add(sid)
                hs_ids: set[str] = set()
                for hs in sc.get("hotspots", []):
                    hid = hs.get("id", "")
                    if hid in hs_ids:
                        errors.append(f"[Rule 2] Scene '{sid}' duplicate hotspot id '{hid}'")
                    hs_ids.add(hid)
                    pid = hs.get("phraseId", "")
                    if pid not in phrase_map:
                        errors.append(f"[Rule 5] Scene '{sid}' hotspot '{hid}' references missing phrase '{pid}'")
                    x = hs.get("x", -1)
                    y = hs.get("y", -1)
                    if not (0.03 <= x <= 0.97 and 0.03 <= y <= 0.97):
                        errors.append(f"[Rule 7] Scene '{sid}' hotspot '{hid}' coords ({x}, {y}) out of range")
                    hotspot_total += 1

            seen_fb_ids: set[str] = set()
            fb_item_total = 0
            for fb in fb_list:
                bid = fb.get("id", "")
                if not isinstance(bid, str) or not KEBAB_RE.match(bid):
                    errors.append(f"[Rule 2] Invalid forceBoard id: {bid!r}")
                elif bid in seen_fb_ids:
                    errors.append(f"[Rule 2] Duplicate forceBoard id: {bid}")
                seen_fb_ids.add(bid)
                seen_item_ids: set[str] = set()
                for item in fb.get("items", []):
                    pid = item.get("phraseId", "")
                    if pid in seen_item_ids:
                        errors.append(f"[Rule 2] ForceBoard '{bid}' duplicate phraseId '{pid}'")
                    seen_item_ids.add(pid)
                    if pid not in phrase_map:
                        errors.append(f"[Rule 5] ForceBoard '{bid}' references missing phrase '{pid}'")
                    fb_item_total += 1

            seen_sb_ids: set[str] = set()
            for sb in sb_list:
                sbid = sb.get("id", "")
                if not isinstance(sbid, str) or not KEBAB_RE.match(sbid):
                    errors.append(f"[Rule 2] Invalid storyboard id: {sbid!r}")
                elif sbid in seen_sb_ids:
                    errors.append(f"[Rule 2] Duplicate storyboard id: {sbid}")
                seen_sb_ids.add(sbid)
                cid = sb.get("chainId", "")
                if cid not in chain_ids:
                    errors.append(f"[Rule 5] Storyboard '{sbid}' references missing chain '{cid}'")
                if len(sb.get("panels", [])) != 3:
                    errors.append(f"[Rule 6] Storyboard '{sbid}' must have exactly 3 panels")

            visual_stats = {
                "visualVerbPhysics": len(seen_vp_verbs),
                "visualScenes": len(seen_scene_ids),
                "visualHotspots": hotspot_total,
                "visualForceBoards": len(seen_fb_ids),
                "visualForceItems": fb_item_total,
                "visualStoryboards": len(seen_sb_ids),
            }

    stats = {
        "phrases": len(phrase_map),
        "verbs": dict(sorted(verb_counts.items())),
        "tiers": dict(sorted(tier_counts.items())),
        "chunkClasses": dict(sorted(chunk_class_counts.items())),
        "vIngTrap": ving_count,
        "lanes": len(lane_ids),
        "laneShapes": dict(sorted(lane_shape_counts.items())),
        "coveredPhrases": len(covered_phrases),
        "orphanPhrases": len(orphans),
        "chains": len(chain_ids),
        "chainStartVerbs": dict(sorted(chain_start_verbs.items())),
        "chainLogics": dict(sorted(chain_logic_counts.items())),
        "exampleLogics": dict(sorted(logic_counts_examples.items())),
        "axes": len(axis_ids),
        "axisStops": axis_stop_total,
        **academic_stats,
        **visual_stats,
    }
    return errors, warnings, stats


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Speaking seed_data.json / Content Pack JSON.")
    parser.add_argument(
        "target",
        nargs="?",
        default="ios/Speaking/Resources/seed_data.json",
        help="Path to Content Pack JSON file (default: ios/Speaking/Resources/seed_data.json)",
    )
    parser.add_argument(
        "--schema",
        default="guide/schema.json",
        help="Path to JSON Schema file (default: guide/schema.json)",
    )
    parser.add_argument(
        "--allow-orphans",
        action="store_true",
        help="Downgrade Rule 8 orphan phrases from error to warning (useful for partial extension packs).",
    )
    args = parser.parse_args()

    target_path = Path(args.target)
    schema_path = Path(args.schema)

    if not target_path.exists():
        print(f"ERROR: Target file not found: {target_path}", file=sys.stderr)
        return 2

    try:
        data = json.loads(target_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        print(f"ERROR: Invalid JSON in {target_path}: {exc}", file=sys.stderr)
        return 2

    errors, warnings, stats = validate_content_pack(
        data,
        schema_path=schema_path,
        strict_coverage=not args.allow_orphans,
    )

    print("=== Speaking Dataset Validation Summary ===")
    for k, v in stats.items():
        print(f"  {k}: {v}")

    if warnings:
        print(f"\nWARNINGS ({len(warnings)}):")
        for w in warnings:
            print(f"  ! {w}")

    if errors:
        print(f"\nERRORS ({len(errors)}):", file=sys.stderr)
        for e in errors[:50]:
            print(f"  x {e}", file=sys.stderr)
        if len(errors) > 50:
            print(f"  ... and {len(errors) - 50} more errors", file=sys.stderr)
        return 1

    print("\nPASSED: 0 errors! Dataset satisfies all 8 DataValidator rules.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
