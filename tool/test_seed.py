#!/usr/bin/env python3
"""SQL-level regression checks for the demo seed and hand-off query rules."""
from __future__ import annotations

import json
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tool"))
from build_seed import schema_statements_from_dart  # noqa: E402


def connect() -> sqlite3.Connection:
    con = sqlite3.connect(":memory:")
    con.execute("PRAGMA foreign_keys=ON")
    for statement in schema_statements_from_dart():
        con.execute(statement)
    for statement in json.loads((ROOT / "assets/seed/seed.json").read_text(encoding="utf-8")):
        con.execute(statement)
    return con


def names(con, sql, args=()):
    return [r[0] for r in con.execute(sql, args).fetchall()]


def main() -> None:
    con = connect()
    assert con.execute("PRAGMA foreign_key_check").fetchall() == []
    assert con.execute("PRAGMA foreign_keys").fetchone()[0] == 1
    counts = {t: con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in (
        "herb", "herb_proc", "herb_tag", "herb_locus", "herb_effect", "guiding", "herb_rel",
        "bingji_dict", "herb_bingji", "effect_dict", "tag_dict", "ref", "herb_alias", "meridian_map", "herb_fts",
        "formula", "formula_item",
    )}
    assert counts == {
        "herb": 441, "herb_proc": 0, "herb_tag": 1605, "herb_locus": 1103, "herb_effect": 1180,
        "guiding": 8, "herb_rel": 17, "bingji_dict": 25, "herb_bingji": 167, "effect_dict": 583,
        "tag_dict": 47, "ref": 6, "herb_alias": 228, "meridian_map": 12, "herb_fts": 441,
        "formula": 28, "formula_item": 165,
    }, counts
    # v4: 38 new first-class variant rows + 2 existing rows relinked into a
    # family (干姜 → 生姜, 熟地黄 → 生地黄) = 40 separately selectable variants.
    kinds = dict(con.execute("SELECT variant_kind, COUNT(*) FROM herb GROUP BY variant_kind").fetchall())
    assert kinds == {"base": 401, "processed": 35, "origin": 5}, kinds
    assert names(con, "SELECT name_cn FROM herb WHERE variant_kind <> 'base' AND parent_id IS NULL") == []
    tables = names(con, """
        SELECT name FROM sqlite_master
        WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'herb_fts_%'
        ORDER BY name
    """)
    assert len(tables) == 17 and {"herb_fts", "formula", "formula_item"} <= set(tables)
    assert names(con, "SELECT name FROM sqlite_master WHERE type='view'") == ["v_meridian"]
    assert len(names(con, "SELECT name FROM sqlite_master WHERE type='trigger'")) == 3
    assert names(con, "SELECT DISTINCT code FROM herb_tag WHERE code NOT IN (SELECT code FROM tag_dict)") == []
    assert names(con, "SELECT h.name_cn FROM herb h WHERE NOT EXISTS (SELECT 1 FROM herb_tag t JOIN tag_dict d ON d.code=t.code WHERE t.herb_id=h.id AND d.cat='qi')") == []
    assert names(con, "SELECT h.name_cn FROM herb h WHERE NOT EXISTS (SELECT 1 FROM herb_effect e WHERE e.herb_id=h.id)") == []
    # 三焦归属不预置: the demo never turns 归经 into 三焦 labels.
    assert con.execute("SELECT COUNT(*) FROM herb_locus WHERE sys='sanjiao'").fetchone()[0] == 0
    assert con.execute("SELECT COUNT(*) FROM formula_item WHERE herb_id IS NULL").fetchone()[0] == 1
    assert "反佐" in con.execute("SELECT analysis_text FROM formula WHERE name='左金丸'").fetchone()[0]

    # 清热 + 归肺经：two independent EXISTS, 53 candidates after the 药典 audit.
    qingre_lung = names(con, """
        SELECT h.name_cn FROM herb h
        WHERE EXISTS (SELECT 1 FROM herb_effect e JOIN effect_dict d ON d.code=e.code
                      WHERE e.herb_id=h.id AND d.cat='清热')
          AND EXISTS (SELECT 1 FROM herb_locus l WHERE l.herb_id=h.id AND l.sys='jingluo' AND l.code='肺')
        ORDER BY h.id
    """)
    # v4 adds two separate 天南星-processed rows that also match 清热 + 归肺.
    assert len(qingre_lung) == 55 and {"黄芩", "鱼腥草", "地骨皮", "桑叶", "制天南星", "胆南星"} <= set(qingre_lung), qingre_lung

    # 反佐：温燥 + 与黄芩共同归经（交集非空），共 8 味。
    warm_dry = names(con, """
        SELECT h.name_cn FROM herb h
        WHERE h.name_cn <> '黄芩'
          AND EXISTS (SELECT 1 FROM herb_tag t JOIN tag_dict d ON d.code=t.code
                      WHERE t.herb_id=h.id AND d.cat='qi' AND d.label IN ('温','热'))
          AND EXISTS (SELECT 1 FROM herb_tag t JOIN tag_dict d ON d.code=t.code
                      WHERE t.herb_id=h.id AND d.cat='zaorun' AND d.label='燥')
          AND EXISTS (SELECT 1 FROM herb_locus l
                      WHERE l.herb_id=h.id AND l.sys='jingluo'
                        AND l.code IN (SELECT code FROM herb_locus
                                       WHERE herb_id=(SELECT id FROM herb WHERE name_cn='黄芩') AND sys='jingluo'))
        ORDER BY h.id
    """)
    assert set(warm_dry) == {"干姜", "吴茱萸", "陈皮", "厚朴", "苍术", "半夏", "天南星", "芥子"}, warm_dry

    # 中焦 → 脾胃 → 湿阻中焦：按脏腑归经 + 病机，共 11 味（不再依赖三焦标签）。
    middle_spleen = con.execute("""
        SELECT h.name_cn, b.lv FROM herb h JOIN herb_bingji b ON b.herb_id=h.id JOIN bingji_dict d ON d.code=b.code
        WHERE d.label='湿阻中焦'
          AND EXISTS (SELECT 1 FROM herb_locus l WHERE l.herb_id=h.id AND l.sys='jingluo' AND l.code IN ('脾','胃'))
        ORDER BY b.lv DESC, h.id
    """).fetchall()
    assert len(middle_spleen) == 11, middle_spleen
    assert {n for n, lv in middle_spleen if lv == 3} == {"厚朴", "苍术", "砂仁", "广藿香"}, middle_spleen

    # 中焦 → 肝胆 → 肝郁气滞。
    middle_liver = con.execute("""
        SELECT h.name_cn, b.lv FROM herb h JOIN herb_bingji b ON b.herb_id=h.id JOIN bingji_dict d ON d.code=b.code
        WHERE d.label='肝郁气滞'
          AND EXISTS (SELECT 1 FROM herb_locus l WHERE l.herb_id=h.id AND l.sys='jingluo' AND l.code IN ('肝','胆'))
        ORDER BY b.lv DESC, h.id
    """).fetchall()
    assert len(middle_liver) == 9 and {n for n, lv in middle_liver if lv == 3} == {"柴胡", "青皮", "香附", "川楝子", "郁金"}, middle_liver

    # 上焦 → 心神 + 安神类功效，共 22 味（按心、心包归经，不经三焦标签）。
    upper_heart = names(con, """
        SELECT h.name_cn FROM herb h
        WHERE EXISTS (SELECT 1 FROM herb_locus l WHERE l.herb_id=h.id AND l.sys='jingluo' AND l.code IN ('心','心包'))
          AND EXISTS (SELECT 1 FROM herb_effect e JOIN effect_dict d ON d.code=e.code WHERE e.herb_id=h.id AND d.cat='安神')
        ORDER BY h.id
    """)
    # v4: 南五味子 is now a separate herb row and also matches.
    assert len(upper_heart) == 23 and {"酸枣仁", "柏子仁", "远志", "合欢皮", "龙骨", "南五味子"} <= set(upper_heart), upper_heart

    # 引导关系独立于归经：能引药到肺的，按“靶向肺”或“方向型上行”合并两类记录。
    guides_to_lung = names(con, """
        SELECT DISTINCT h.name_cn FROM herb h JOIN guiding g ON g.herb_id=h.id
        WHERE g.role='yinjing' AND (g.target='肺' OR g.dir='up') ORDER BY h.id
    """)
    assert guides_to_lung == ["桔梗"], guides_to_lung
    # 走而不守 / 归经并不能推出引药：仅 8 条 guiding，而不是全部 95 味药。
    assert counts["guiding"] == 8
    assert con.execute("SELECT COUNT(*) FROM guiding WHERE herb_id=(SELECT id FROM herb WHERE name_cn='黄芩')").fetchone()[0] == 0

    # 十八反：附子反半夏，反佐候选必须在 SQL 层剔除。
    fan_with_fuzi = names(con, """
        SELECT DISTINCT CASE WHEN r.a_id=(SELECT id FROM herb WHERE name_cn='附子') THEN hb.name_cn ELSE ha.name_cn END
        FROM herb_rel r JOIN herb ha ON ha.id=r.a_id JOIN herb hb ON hb.id=r.b_id
        WHERE r.rel='fan' AND (r.a_id=(SELECT id FROM herb WHERE name_cn='附子') OR r.b_id=(SELECT id FROM herb WHERE name_cn='附子'))
    """)
    assert set(fan_with_fuzi) == {"半夏", "清半夏", "姜半夏", "法半夏", "瓜蒌", "川贝母", "浙贝母"}, fan_with_fuzi
    assert "半夏" in warm_dry  # 半夏本身符合温燥 + 与附子同经；因此安全过滤确实有实际作用
    # v4: 干姜、炮姜 are separate herb rows. 干姜 keeps its own 能走能守；
    # 炮姜 is selected by its own id and has 守而不走 + 温经止血.
    gj = con.execute("SELECT proc_id FROM herb_tag WHERE herb_id=(SELECT id FROM herb WHERE name_cn='干姜') AND code='zoushou_neng_zou_neng_shou'").fetchone()
    assert gj is not None and gj[0] is None
    assert names(con, """
        SELECT d.label FROM herb_tag t JOIN tag_dict d ON d.code=t.code JOIN herb h ON h.id=t.herb_id
        WHERE h.name_cn='炮姜' AND d.cat='zoushou'
    """) == ["守而不走"]
    assert set(names(con, """
        SELECT d.label FROM herb_effect e JOIN effect_dict d ON d.code=e.code JOIN herb h ON h.id=e.herb_id
        WHERE h.name_cn='炮姜'
    """)) == {"温经止血", "温中止痛"}
    # Distinct processed products of the same base do not share an id.
    assert con.execute("SELECT COUNT(DISTINCT id) FROM herb WHERE name_cn IN ('蜜麻黄','酒大黄','熟大黄','大黄炭')").fetchone()[0] == 4
    # Region/species variants are first-class, with their own effects.
    assert set(names(con, """
        SELECT d.label FROM herb_effect e JOIN effect_dict d ON d.code=e.code
        WHERE e.herb_id=(SELECT id FROM herb WHERE name_cn='川牛膝')
    """)) == {"逐瘀通经", "通利关节", "利尿通淋"}
    assert set(names(con, """
        SELECT d.label FROM herb_effect e JOIN effect_dict d ON d.code=e.code
        WHERE e.herb_id=(SELECT id FROM herb WHERE name_cn='牛膝')
    """)) == {"逐瘀通经", "补肝肾", "强筋骨", "利尿通淋", "引血下行"}
    # FTS5 trigram is maintained by triggers; queries shorter than 3 chars must fall back to LIKE (app rule).
    hits = names(con, "SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?", ('"肺热咳"',))
    assert hits, "trigram FTS should index 3+ character phrases"
    assert con.execute("SELECT id FROM herb WHERE name_cn='黄芩'").fetchone()[0] in hits
    assert names(con, "SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?", ('"湿热"',)) == []

    # Cascade delete and FTS trigger cleanup.
    con.execute("INSERT INTO herb (name_cn, effect_raw) VALUES ('测试药', '测试 unique_fts_needle')")
    hid = con.execute("SELECT id FROM herb WHERE name_cn='测试药'").fetchone()[0]
    con.execute("INSERT INTO herb_proc (herb_id, proc_name) VALUES (?, '生品')", (hid,))
    pid = con.execute("SELECT id FROM herb_proc WHERE herb_id=?", (hid,)).fetchone()[0]
    con.execute("INSERT INTO herb_tag (herb_id, proc_id, code) VALUES (?, ?, 'qi_han')", (hid, pid))
    con.execute("INSERT INTO herb_effect (herb_id, code, lv) VALUES (?, 'eff_001', 3)", (hid,))
    assert names(con, "SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?", ('"unique_fts_needle"',)) == [hid]
    con.execute("UPDATE herb SET effect_raw='改写后的词 needle_after_edit' WHERE id=?", (hid,))
    assert names(con, "SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?", ('"unique_fts_needle"',)) == []
    assert names(con, "SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?", ('"needle_after_edit"',)) == [hid]
    con.execute("DELETE FROM herb WHERE id=?", (hid,))
    for table in ("herb_tag", "herb_effect", "herb_proc", "herb_fts"):
        assert con.execute(f"SELECT COUNT(*) FROM {table} WHERE herb_id=?", (hid,)).fetchone()[0] == 0, table
    assert con.execute("PRAGMA foreign_key_check").fetchall() == []
    con.close()
    print("seed & SQL regression checks passed:", {k: counts[k] for k in ("herb", "effect_dict", "herb_effect", "guiding", "herb_rel", "formula", "formula_item")})


if __name__ == "__main__":
    main()
