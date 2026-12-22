"""Apply the 中国药典 2020 audit facts to the merged herb cards.

For the 361 matched herbs this overrides 四气/五味/毒性/归经 and rebuilds the
base 功效词条 from the Pharmacopoeia function text. Process-specific effects
from the old curated cards are preserved. The 42 herbs not found in the
Pharmacopoeia index keep their previous textbook-derived data and sources.
"""
from __future__ import annotations

import json
import re
from collections import Counter, defaultdict
from pathlib import Path

from rag_expand import CHAPTER_TO_CAT

SOURCE = Path(__file__).with_name("source_data") / "bopu_2020_facts.json"
BOPU_REF_ID = 6

# Pharmacopoeia effect words that are semantically clear but whose majority
# textbook chapter would put them in a misleading filter category.
CATEGORY_OVERRIDES = {
    "宁心": "安神",
    "养心补肝": "安神",
    "清心": "安神",
    "止汗": "收涩",
    "开窍": "开窍",
    "解痉": "平肝息风",
    "凉肝": "平肝息风",
    "息风": "平肝息风",
    "平肝明目": "平肝息风",
    "豁痰": "化痰止咳",
    "通淋": "祛湿",
    "化湿": "祛湿",
    "润肺止咳": "化痰止咳",
    "润燥滑肠": "泻下",
}


def _tokens(function_text: str):
    out = []
    for part in re.split(r"[，,；;。]", function_text):
        label = re.sub(r"\s+", "", part).strip(" 、")
        if label:
            out.append(label)
    return out


_TEXT_FIXES = (
    ("瓜萎皮", "瓜蒌皮"), ("瓜篓皮", "瓜蒌皮"), ("瓜萎子", "瓜蒌子"), ("瓜萎", "瓜蒌"),
    ("白薮", "白蔹"), ("胸胱", "胸脘"), ("阳萎遗精", "阳痿遗精"),
)


def _fix_text(value):
    if not isinstance(value, str):
        return value
    for wrong, right in _TEXT_FIXES:
        value = value.replace(wrong, right)
    return value


def apply_bopu_audit(herbs: list[dict]) -> list[dict]:
    payload = json.loads(SOURCE.read_text(encoding="utf-8"))
    facts = payload["facts"]
    by_name = {h["name"]: h for h in herbs}

    old_cat_by_label = {}
    for h in herbs:
        for e in h["effects"]:
            old_cat_by_label.setdefault(e[1], e[0])

    # Chapter-based category for new words the curated set never used.
    label_chapters = defaultdict(Counter)
    for name, f in facts.items():
        h = by_name.get(name)
        if h is None or name == "何首乌":
            continue
        cat = CHAPTER_TO_CAT.get(h.get("_chapter", ""), "其他")
        for t in _tokens(f["function"]):
            label_chapters[t][cat] += 1
    cat_order = []
    for v in CHAPTER_TO_CAT.values():
        if v not in cat_order:
            cat_order.append(v)
    label_cat = {}
    for label, counter in label_chapters.items():
        if label in CATEGORY_OVERRIDES:
            label_cat[label] = CATEGORY_OVERRIDES[label]
        elif label in old_cat_by_label:
            label_cat[label] = old_cat_by_label[label]
        else:
            best = max(counter.values())
            tied = [c for c, n in counter.items() if n == best]
            label_cat[label] = tied[0] if len(tied) == 1 else min(tied, key=cat_order.index)

    applied = 0
    for name, f in facts.items():
        h = by_name.get(name)
        if h is None:
            continue
        h["_qi"] = f["qi"]
        h["_wei"] = f["wei"]
        h["_du"] = f["du"]
        h["meridian"] = f["meridians"]
        h["_ref_id"] = BOPU_REF_ID
        h["_conf"] = "mid"
        h["_bopu_title"] = f["source_title"]
        h["_audit_status"] = "bopu2020"
        h["_usage"] = _fix_text((f.get("usage") or "").strip()) or None
        h["_caution"] = _fix_text((f.get("caution") or "").strip()) or None
        h["_du_listed"] = bool(f.get("du_listed")) if f.get("du_listed") is not None else None
        applied += 1

        if name == "何首乌":
            # Kept combined 生/制 text from the previous full-Pharmacopoeia fix.
            continue

        old_base_lv = {}
        proc_effects = []
        for e in h["effects"]:
            if len(e) > 3 and e[3] is not None:
                proc_effects.append(e)
            else:
                old_base_lv.setdefault(e[1], e[2])

        new_effects = []
        seen_labels = set()
        for label in _tokens(f["function"]):
            if label in seen_labels:
                continue
            if label not in label_cat:
                raise ValueError(f"{name}: no category for Pharmacopoeia effect {label!r}")
            cat = label_cat[label]
            new_effects.append((cat, label, old_base_lv.get(label, 0)))
            seen_labels.add(label)
        for e in proc_effects:
            if e[1] not in seen_labels:
                new_effects.append(e)
                seen_labels.add(e[1])
        h["effects"] = new_effects
        h["raw"] = _fix_text(f["function"])
        h["indications"] = _fix_text(f["indication"]) or None

    missing = [h["name"] for h in herbs if h["name"] in facts and h.get("_ref_id") != BOPU_REF_ID]
    if missing:
        raise ValueError(f"bopu facts not applied: {missing[:5]}")
    return herbs
