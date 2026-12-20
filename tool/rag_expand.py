"""Merge the curated 95-herb demo set with the 410-entry textbook-based extract.

The packaged source extract sits in `tool/source_data/rag_herbs_410.json`.
Only factual fields (name, chapter, nature/flavour/meridians, effects text and
application headings) are used; see docs/audit-report.md for provenance and
the exact exclusions.
"""
from __future__ import annotations

import copy
import json
import re
from collections import Counter
from pathlib import Path

SOURCE_PATH = Path(__file__).with_name("source_data") / "rag_herbs_410.json"

# Old demo names that differ from the textbook's canonical name.
OLD_TO_NEW = {"紫苏": "紫苏叶", "藿香": "广藿香", "白芥子": "芥子"}

CHAPTER_TO_CAT = {
    "解表药": "解表", "清热药": "清热", "泻下药": "泻下", "祛风湿药": "祛风湿",
    "化湿药": "祛湿", "利水渗湿药": "祛湿", "温里药": "温里", "理气药": "理气",
    "消食药": "消食", "驱虫药": "驱虫", "止血药": "止血", "活血化瘀药": "活血",
    "化痰止咳平喘药": "化痰止咳", "安神药": "安神", "平肝息风药": "平肝息风",
    "开窍药": "开窍", "补虚药": "补虚", "收涩药": "收涩", "涌吐药": "其他",
    "攻毒杀虫止痒药": "其他", "拔毒化腐生肌药": "其他",
}

# Sources without a machine-readable "功效" record: supplemented manually with
# standard textbook effect phrases (recorded as overrides in the audit report).
MANUAL_EFFECTS = {
    "火麻仁": ["润肠通便"],
    "猪苓": ["利水渗湿"],
    "香加皮": ["利水消肿", "祛风湿", "强筋骨"],
    "柿蒂": ["降逆止呃"],
    "六神曲": ["消食和胃"],
    "使君子": ["杀虫消积"],
    "南瓜子": ["杀虫"],
    "鹤草芽": ["杀虫"],
    "雷丸": ["杀虫消积"],
    "鹤虱": ["杀虫消积"],
    "芜荑": ["杀虫消积"],
    "花蕊石": ["化瘀止血"],
    "棕榈炭": ["收敛止血"],
    "麻黄根": ["固表止汗"],
    # Mixed raw/processed effect sentences in the source → explicit phrases.
    "石膏": ["清热泻火", "除烦止渴", "收湿", "生肌", "敛疮", "止血"],
    "何首乌": ["补肝肾", "益精血", "乌须发", "强筋骨", "化浊降脂", "解毒", "消痈", "截疟", "润肠通便"],
}

# 何首乌 indications in the 2020 Pharmacopoeia distinguish the raw and
# processed monographs. The NMPA hepatotoxicity alert is kept separately in
# lib/data/herb_safety.dart; the Pharmacopoeia's 性味与归经 lists neither
# 有毒 nor 小毒, so the `du` tag is not overridden.
INDICATION_OVERRIDES = {
    "何首乌": "生何首乌：疮痈，瘰疬，风疹瘙痒，久疟体虚，肠燥便秘。制何首乌：血虚萎黄，眩晕耳鸣，须发早白，腰膝酸软，肢体麻木，崩漏带下，高脂血症。",
}

EXTRA_BASIC = {
    "萆薢": {
        "latin": "Dioscorea septemloba Thunb. / Dioscorea hypoglauca Palib.",
        "family": "薯蓣科", "part": "根茎", "aliases": ["粉萆薢", "绵萆薢"],
    },
    "紫苏叶": {"aliases": ["紫苏", "苏叶"]},
}

EXTRA_PROCS = {
    "何首乌": {"生何首乌": "生用解毒、消痈、截疟、润肠通便。", "制何首乌": "制用补肝肾、益精血、乌须发、强筋骨、化浊降脂。"},
}

# Common herbs absent from the 410-entry extract, added from standard materia
# medica facts (listed in docs/audit-report.md).
CURATED_ADDITIONS = [
    {
        "name": "枳壳", "latin": "Citrus aurantium L.", "family": "芸香科", "part": "未成熟果实",
        "aliases": ["川枳壳", "江枳壳"], "_qi": "寒", "_wei": ["苦", "辛", "酸"], "_du": "无毒",
        "meridian": ["脾", "胃"], "sanjiao": [], "loci": [("qixue", "气分")],
        "effects": [("理气", "理气宽中", 3), ("理气", "行滞消胀", 3)],
        "tags": [], "bingji": [], "raw": "理气宽中，行滞消胀。",
        "indications": "胸胁气滞，胀满疼痛，食积不化，痰饮内停，脏器下垂。",
        "procs": {"枳壳": "生用偏于行气宽中。", "麸炒枳壳": "麸炒后缓和燥性，偏于理气消胀。"},
        "guiding": [], "rels": [], "_ref_id": 1, "_source": "curated_supplement",
        "_chapter": "理气药", "_section": "理气药",
    },
    {
        "name": "太子参", "latin": "Pseudostellaria heterophylla (Miq.) Pax ex Pax et Hoffm.",
        "family": "石竹科", "part": "块根", "aliases": ["孩儿参", "童参"],
        "_qi": "平", "_wei": ["甘", "苦"], "_du": "无毒",
        "meridian": ["脾", "肺"], "sanjiao": [], "loci": [],
        "effects": [("补虚", "益气健脾", 3), ("补虚", "生津润肺", 2)],
        "tags": [], "bingji": [], "raw": "益气健脾，生津润肺。",
        "indications": "脾虚体倦，食欲不振，病后虚弱，气阴不足，自汗口渴，肺燥干咳。",
        "procs": {}, "guiding": [], "rels": [], "_ref_id": 1, "_source": "curated_supplement",
        "_chapter": "补虚药", "_section": "补气药",
    },
]

SUPPLEMENT_CLASS = {
    "夏枯草": ("清热药", "清热泻火药"),
    "钩藤": ("平肝息风药", "息风止痉药"),
}


def parse_nature(text: str):
    """Return (qi, [wei...], du, [meridian...]) using the dataset's conventions."""
    text = text.strip()
    before, sep, after = text.partition("归")
    main = before.split("。")[0]
    rest = after if sep else ""
    merid_text = rest.split("。")[0]
    du = "无毒"
    if "大毒" in text:
        du = "大毒"
    elif "小毒" in text or "微毒" in text:
        du = "小毒"
    elif "有毒" in text:
        du = "有毒"
    qi = None
    wei = []
    for token in re.split(r"[、，,；;\s]+", main):
        token = token.strip("。；; ")
        if not token or "毒" in token:
            continue
        if token in {"大寒", "微寒", "寒"}:
            qi = "寒"
        elif token in {"大热", "热"}:
            qi = "热"
        elif token in {"微温", "温"}:
            qi = "温"
        elif token == "凉":
            qi = "凉"
        elif token == "平":
            qi = "平"
        elif token in {"微苦", "苦"}:
            wei.append("苦")
        elif token in {"微辛", "辛"}:
            wei.append("辛")
        elif token in {"微甘", "甘"}:
            wei.append("甘")
        elif token in {"微酸", "酸"}:
            wei.append("酸")
        elif token in {"微咸", "咸"}:
            wei.append("咸")
        elif token == "淡":
            wei.append("淡")
        elif token == "涩":
            wei.append("涩")
    # de-duplicate while preserving order
    wei = list(dict.fromkeys(wei))
    organs = [o.strip() for o in re.split(r"[、，,]", merid_text) if o.strip()]
    organs = [o[:-1] if o.endswith("经") else o for o in organs]
    organs = ["三焦经" if o == "三焦" else o for o in organs]
    return qi, wei, du, organs


def split_effects(text: str) -> list[str]:
    if not text:
        return []
    tokens = []
    for part in re.split(r"[，,；;、]", text):
        label = part.strip(" 。\u3000")
        label = re.sub(r"^[^：:]{1,8}[：:]", "", label).strip()
        if label:
            tokens.append(label)
    return list(dict.fromkeys(tokens))


def expand_herbs(old_herbs: list[dict]) -> list[dict]:
    payload = json.loads(SOURCE_PATH.read_text(encoding="utf-8"))
    rag_herbs = payload["herbs"]
    old_by_name = {h["name"]: h for h in old_herbs}
    old_used: set[str] = set()
    new_by_name: dict[str, dict] = {}

    # Category and level mapping from the hand-curated demo cards.
    old_cat_by_label: dict[str, str] = {}
    for h in old_herbs:
        for eff in h["effects"]:
            old_cat_by_label.setdefault(eff[1], eff[0])

    # Reverse lookup: canonical RAG name → old curated record.
    old_for_canonical = {}
    for old in old_herbs:
        old_for_canonical[OLD_TO_NEW.get(old["name"], old["name"])] = old

    # Determine one canonical category per new effect label (a label can occur
    # under several textbook chapters). Old curated labels keep their category;
    # other labels use the most frequent chapter-category, with deterministic
    # tie-breaking by first appearance in the source order.
    label_chapters: dict[str, Counter] = {}
    first_seen: dict[str, int] = {}
    for idx, rec in enumerate(rag_herbs):
        labels = MANUAL_EFFECTS.get(rec["name"]) or split_effects(rec.get("effects", ""))
        chapter_cat = CHAPTER_TO_CAT.get(rec.get("chapter", ""), "其他")
        for label in labels:
            label_chapters.setdefault(label, Counter())[chapter_cat] += 1
            first_seen.setdefault(label, idx)
    label_cat: dict[str, str] = {}
    for label, counter in label_chapters.items():
        if label in old_cat_by_label:
            label_cat[label] = old_cat_by_label[label]
        else:
            best_count = max(counter.values())
            tied = [c for c, n in counter.items() if n == best_count]
            label_cat[label] = tied[0] if len(tied) == 1 else min(tied, key=lambda c: list(CHAPTER_TO_CAT.values()).index(c))

    for rec in rag_herbs:
        name = rec["name"]
        old = old_for_canonical.get(name)
        if old is not None:
            old_used.add(old["name"])
            # Existing 95 cards stay authoritative for this release. The RAG
            # extract is a cross-check here, not an overwrite: it contains
            # suspect rows (e.g. 百合 with 沙参-like effects/meridians).
            h = copy.deepcopy(old)
            h["name"] = name
            h["sanjiao"] = []
            aliases = [a for a in h["aliases"] if a != name]
            if old["name"] != name:
                aliases.insert(0, old["name"])
            basic = EXTRA_BASIC.get(name, {})
            for a in basic.get("aliases", []):
                if a not in aliases and a != name:
                    aliases.append(a)
            h["aliases"] = list(dict.fromkeys(aliases))
            for key in ("latin", "family", "part"):
                if not h.get(key) and basic.get(key):
                    h[key] = basic[key]
            h["_ref_id"] = 1
            h["_conf"] = "mid"
            h["_source"] = "curated_legacy"
            h["_chapter"] = rec.get("chapter", "")
            h["_section"] = rec.get("section", "")
            new_by_name[name] = h
            continue

        qi, wei, du, merid = parse_nature(rec["nature"])
        if qi is None or not wei or not merid:
            raise ValueError(f"nature parse failed for {name}: {rec['nature']!r}")
        labels = MANUAL_EFFECTS.get(name) or split_effects(rec.get("effects", ""))
        effects = []
        for label in labels:
            effects.append((label_cat[label], label, 0))
        procs = {}
        procs.update(EXTRA_PROCS.get(name, {}))
        basic = EXTRA_BASIC.get(name, {})
        aliases = [a for a in basic.get("aliases", []) if a != name]
        indications = INDICATION_OVERRIDES.get(name) or (
            "，".join(rec.get("applications", [])) if rec.get("applications") else None)
        raw_effect = rec.get("effects") or None
        merged = {
            "name": name,
            "latin": basic.get("latin"),
            "family": basic.get("family"),
            "part": basic.get("part"),
            "aliases": list(dict.fromkeys(aliases)),
            "_qi": qi, "_wei": wei, "_du": du,
            "meridian": merid, "sanjiao": [],
            "loci": [],
            "effects": effects,
            "tags": [],
            "bingji": [],
            "raw": raw_effect, "indications": indications, "procs": procs,
            "guiding": [],
            "rels": [],
            "_ref_id": 5, "_conf": "low", "_source": "RAG410",
            "_chapter": rec.get("chapter", ""), "_section": rec.get("section", ""),
        }
        new_by_name[name] = merged

    # Curated old cards whose herb is absent from the 410-entry source remain as
    # clearly marked supplemental records (they keep their original refs).
    for old in old_herbs:
        if old["name"] in old_used:
            continue
        h = copy.deepcopy(old)
        h["sanjiao"] = []
        h["_ref_id"] = 1
        h["_source"] = "curated_supplement"
        if h["name"] in SUPPLEMENT_CLASS:
            h["_chapter"], h["_section"] = SUPPLEMENT_CLASS[h["name"]]
        new_by_name[h["name"]] = h

    for extra in CURATED_ADDITIONS:
        if extra["name"] in new_by_name:
            continue
        h = copy.deepcopy(extra)
        h["rels"] = [tuple(r) for r in h.get("rels", [])]
        h["tags"] = [tuple(t) for t in h.get("tags", [])]
        h["bingji"] = [tuple(b) for b in h.get("bingji", [])]
        h["loci"] = [tuple(l) for l in h.get("loci", [])]
        new_by_name[h["name"]] = h

    missing_class = [name for name, h in new_by_name.items() if not h.get("_chapter")]
    if missing_class:
        raise ValueError(f"herb class missing: {missing_class}")

    canonical_names = set(new_by_name)
    for h in new_by_name.values():
        mapped_rels = []
        for other, rel, quote in h["rels"]:
            target = OLD_TO_NEW.get(other, other)
            if target in canonical_names:
                mapped_rels.append((target, rel, quote))
            else:
                raise ValueError(f"{h['name']}: relation target missing after merge: {other}")
        h["rels"] = mapped_rels

    return list(new_by_name.values())
