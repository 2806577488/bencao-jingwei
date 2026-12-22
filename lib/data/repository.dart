import 'package:flutter/services.dart' show rootBundle;
import 'dart:convert';

import 'catalog.dart';
import 'compat_logic.dart';
import 'database.dart';
import 'models.dart';

class RepositoryException implements Exception {
  RepositoryException(this.message);
  final String message;
  @override
  String toString() => message;
}

String _friendlyError(Object error) {
  final raw = error.toString();
  if (raw.contains('UNIQUE constraint failed')) {
    if (raw.contains('herb.name_cn')) return '已存在同名药材';
    if (raw.contains('herb_proc')) return '该药材下已存在同名炮制品';
    if (raw.contains('herb_alias')) return '这个别名已经存在';
    if (raw.contains('herb_rel')) return '这条药对关系已经存在';
    if (raw.contains('guiding')) return '相同炮制品、角色与去向的引导记录已经存在';
    if (raw.contains('herb_tag') || raw.contains('herb_locus') || raw.contains('herb_effect')) {
      return '相同出处下已经录入过这条记录';
    }
    return '已存在相同的记录';
  }
  if (raw.contains('FOREIGN KEY constraint failed')) {
    return '该记录仍被其他数据引用，无法完成此操作';
  }
  if (raw.contains('CHECK constraint failed')) return '字段取值不符合约束，请检查等级或类型';
  if (raw.contains('NOT NULL constraint failed')) return '必填字段不能为空';
  if (raw.contains('no such table') || raw.contains('database')) {
    return '本地数据库暂时不可用：$raw';
  }
  return raw;
}

String _escapeLike(String value) {
  return value.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');
}

String _marks(int count) => List.filled(count, '?').join(',');

int _asInt(Object? v) => (v as num?)?.toInt() ?? 0;
int? _asNullableInt(Object? v) => (v as num?)?.toInt();
String? _asString(Object? v) => v as String?;

class AppRepository {
  AppRepository(this.db);
  final AppDatabase db;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on RepositoryException {
      rethrow;
    } catch (error) {
      throw RepositoryException(_friendlyError(error));
    }
  }

  // ---------------------------------------------------------------------------
  // Read: dictionaries and stats
  // ---------------------------------------------------------------------------

  Future<DashboardStats> stats() async {
    final rows = await db.select('''
      SELECT
        (SELECT COUNT(*) FROM herb) AS herbs,
        (SELECT COUNT(*) FROM herb WHERE COALESCE(variant_kind,'base') <> 'base') AS variants,
        (SELECT COUNT(*) FROM effect_dict) AS effect_terms,
        (SELECT COUNT(*) FROM herb_effect) AS effect_links,
        (SELECT COUNT(*) FROM herb_tag) AS property_links,
        (SELECT COUNT(*) FROM bingji_dict) AS bingji_terms,
        (SELECT COUNT(*) FROM ref) AS refs,
        (SELECT COUNT(*) FROM guiding) AS guides
    ''');
    final r = rows.first;
    return DashboardStats(
      herbs: _asInt(r['herbs']),
      variants: _asInt(r['variants']),
      effectTerms: _asInt(r['effect_terms']),
      effectLinks: _asInt(r['effect_links']),
      propertyLinks: _asInt(r['property_links']),
      bingjiTerms: _asInt(r['bingji_terms']),
      references: _asInt(r['refs']),
      guides: _asInt(r['guides']),
    );
  }

  List<DictEntry> _sortDict(List<DictEntry> items, {List<String>? catOrder}) {
    items.sort((a, b) {
      final ca = catOrder?.indexOf(a.cat) ?? -1;
      final cb = catOrder?.indexOf(b.cat) ?? -1;
      if (ca != cb) return ca.compareTo(cb);
      final c = a.cat.compareTo(b.cat);
      if (c != 0) return c;
      return a.label.compareTo(b.label);
    });
    return items;
  }

  Future<List<DictEntry>> tagDict() async {
    final rows = await db.select('''
      SELECT d.code, d.cat, d.label, d.kind, d.ref_id,
        (SELECT COUNT(*) FROM herb_tag t WHERE t.code = d.code) AS usage_count
      FROM tag_dict d
    ''');
    return _sortDict([
      for (final r in rows)
        DictEntry(
          code: r['code'] as String,
          label: r['label'] as String,
          cat: r['cat'] as String,
          kind: _asString(r['kind']),
          refId: _asNullableInt(r['ref_id']),
          usage: _asInt(r['usage_count']),
        ),
    ], catOrder: kTagCategoryOrder);
  }

  Future<List<DictEntry>> effectDict() async {
    final rows = await db.select('''
      SELECT d.code, d.cat, d.label, d.ref_id,
        (SELECT COUNT(*) FROM herb_effect e WHERE e.code = d.code) AS usage_count
      FROM effect_dict d
    ''');
    return _sortDict([
      for (final r in rows)
        DictEntry(
          code: r['code'] as String,
          label: r['label'] as String,
          cat: r['cat'] as String,
          refId: _asNullableInt(r['ref_id']),
          usage: _asInt(r['usage_count']),
        ),
    ]);
  }

  Future<List<DictEntry>> bingjiDict() async {
    final rows = await db.select('''
      SELECT d.code, d.cat, d.label, d.ref_id,
        (SELECT COUNT(*) FROM herb_bingji b WHERE b.code = d.code) AS usage_count
      FROM bingji_dict d
    ''');
    return _sortDict([
      for (final r in rows)
        DictEntry(
          code: r['code'] as String,
          label: r['label'] as String,
          cat: r['cat'] as String,
          refId: _asNullableInt(r['ref_id']),
          usage: _asInt(r['usage_count']),
        ),
    ], catOrder: const ['郁', '滞', '堵', '湿', '痰', '瘀', '积']);
  }

  Future<List<RefEntry>> refs() async {
    final rows = await db.select('''
      SELECT r.id, r.title, r.author, r.era, r.note,
        (SELECT COUNT(*) FROM herb_tag t WHERE t.ref_id = r.id) +
        (SELECT COUNT(*) FROM herb_locus l WHERE l.ref_id = r.id) +
        (SELECT COUNT(*) FROM herb_effect e WHERE e.ref_id = r.id) +
        (SELECT COUNT(*) FROM guiding g WHERE g.ref_id = r.id) +
        (SELECT COUNT(*) FROM herb_rel x WHERE x.ref_id = r.id) +
        (SELECT COUNT(*) FROM tag_dict d WHERE d.ref_id = r.id) +
        (SELECT COUNT(*) FROM effect_dict d WHERE d.ref_id = r.id) +
        (SELECT COUNT(*) FROM bingji_dict d WHERE d.ref_id = r.id) AS usage_count
      FROM ref r ORDER BY r.id
    ''');
    return [
      for (final r in rows)
        RefEntry(
          id: _asInt(r['id']),
          title: r['title'] as String,
          author: _asString(r['author']),
          era: _asString(r['era']),
          note: _asString(r['note']),
          usage: _asInt(r['usage_count']),
        ),
    ];
  }

  Future<List<Map<String, String>>> meridianMap() async {
    final rows = await db.select('SELECT zangfu, meridian FROM meridian_map ORDER BY rowid');
    return [
      for (final r in rows) {'zangfu': r['zangfu'] as String, 'meridian': r['meridian'] as String},
    ];
  }

  // ---------------------------------------------------------------------------
  // Read: herbs
  // ---------------------------------------------------------------------------

  static const _herbColumns = 'h.id, h.name_cn, h.latin, h.family, h.part, h.is_guide, '
      'h.effect_raw, h.indication_raw, h.parent_id, COALESCE(h.variant_kind, \'base\') AS variant_kind, '
      'h.variant_note, h.usage_text, h.caution_text, h.du_listed, parent.name_cn AS parent_name';

  Future<List<HerbData>> _hydrate(List<Map<String, Object?>> baseRows) async {
    if (baseRows.isEmpty) return [];
    final ids = [for (final r in baseRows) _asInt(r['id'])];
    final marks = _marks(ids.length);
    final aliasRows = await db.select(
      'SELECT herb_id, alias FROM herb_alias WHERE herb_id IN ($marks) ORDER BY alias', ids);
    final procRows = await db.select(
      'SELECT id, herb_id, proc_name, note FROM herb_proc WHERE herb_id IN ($marks) ORDER BY id', ids);
    final tagRows = await db.select('''
      SELECT t.id, t.herb_id, t.proc_id, p.proc_name, t.code, d.cat, d.label, t.lv, t.ref_id,
             r.title AS ref_title, t.quote, t.conf
      FROM herb_tag t
      JOIN tag_dict d ON d.code = t.code
      LEFT JOIN herb_proc p ON p.id = t.proc_id
      LEFT JOIN ref r ON r.id = t.ref_id
      WHERE t.herb_id IN ($marks)
      ORDER BY t.id
    ''', ids);
    final locusRows = await db.select('''
      SELECT l.id, l.herb_id, l.proc_id, p.proc_name, l.sys, l.code, l.ref_id,
             r.title AS ref_title, l.quote
      FROM herb_locus l
      LEFT JOIN herb_proc p ON p.id = l.proc_id
      LEFT JOIN ref r ON r.id = l.ref_id
      WHERE l.herb_id IN ($marks)
      ORDER BY l.id
    ''', ids);
    final effectRows = await db.select('''
      SELECT e.id, e.herb_id, e.proc_id, p.proc_name, e.code, d.label, d.cat, COALESCE(e.lv, 0) AS lv,
             e.ref_id, r.title AS ref_title, e.quote, e.conf
      FROM herb_effect e
      JOIN effect_dict d ON d.code = e.code
      LEFT JOIN herb_proc p ON p.id = e.proc_id
      LEFT JOIN ref r ON r.id = e.ref_id
      WHERE e.herb_id IN ($marks)
      ORDER BY e.id
    ''', ids);
    final guideRows = await db.select('''
      SELECT g.id, g.herb_id, g.proc_id, p.proc_name, g.role, g.kind, g.target, g.target_sys,
             g.dir, g.ref_id, r.title AS ref_title, g.quote
      FROM guiding g
      LEFT JOIN herb_proc p ON p.id = g.proc_id
      LEFT JOIN ref r ON r.id = g.ref_id
      WHERE g.herb_id IN ($marks)
      ORDER BY g.id
    ''', ids);
    final bingjiRows = await db.select('''
      SELECT b.herb_id, b.code, d.label, d.cat, COALESCE(b.lv, 0) AS lv, b.quote
      FROM herb_bingji b JOIN bingji_dict d ON d.code = b.code
      WHERE b.herb_id IN ($marks)
      ORDER BY b.lv DESC, b.rowid
    ''', ids);
    final relationRows = await db.select('''
      SELECT r.id, r.a_id, ha.name_cn AS a_name, r.b_id, hb.name_cn AS b_name, r.rel,
             r.ref_id, rf.title AS ref_title, r.quote
      FROM herb_rel r
      JOIN herb ha ON ha.id = r.a_id
      JOIN herb hb ON hb.id = r.b_id
      LEFT JOIN ref rf ON rf.id = r.ref_id
      WHERE r.a_id IN ($marks) OR r.b_id IN ($marks)
      ORDER BY r.id
    ''', [...ids, ...ids]);

    final aliases = <int, List<String>>{};
    for (final r in aliasRows) {
      aliases.putIfAbsent(_asInt(r['herb_id']), () => []).add(r['alias'] as String);
    }
    final procs = <int, List<ProcInfo>>{};
    for (final r in procRows) {
      procs.putIfAbsent(_asInt(r['herb_id']), () => []).add(ProcInfo(
            id: _asInt(r['id']),
            name: r['proc_name'] as String,
            note: _asString(r['note']),
          ));
    }
    final tags = <int, List<TagLink>>{};
    for (final r in tagRows) {
      tags.putIfAbsent(_asInt(r['herb_id']), () => []).add(TagLink(
            id: _asInt(r['id']),
            herbId: _asInt(r['herb_id']),
            procId: _asNullableInt(r['proc_id']),
            procName: _asString(r['proc_name']),
            code: r['code'] as String,
            cat: r['cat'] as String,
            label: r['label'] as String,
            lv: _asNullableInt(r['lv']),
            refId: _asNullableInt(r['ref_id']),
            refTitle: _asString(r['ref_title']),
            quote: _asString(r['quote']),
            conf: _asString(r['conf']),
          ));
    }
    final loci = <int, List<LocusLink>>{};
    for (final r in locusRows) {
      loci.putIfAbsent(_asInt(r['herb_id']), () => []).add(LocusLink(
            id: _asInt(r['id']),
            herbId: _asInt(r['herb_id']),
            procId: _asNullableInt(r['proc_id']),
            procName: _asString(r['proc_name']),
            sys: r['sys'] as String,
            code: r['code'] as String,
            refId: _asNullableInt(r['ref_id']),
            refTitle: _asString(r['ref_title']),
            quote: _asString(r['quote']),
          ));
    }
    final effects = <int, List<EffectLink>>{};
    for (final r in effectRows) {
      effects.putIfAbsent(_asInt(r['herb_id']), () => []).add(EffectLink(
            id: _asInt(r['id']),
            herbId: _asInt(r['herb_id']),
            procId: _asNullableInt(r['proc_id']),
            procName: _asString(r['proc_name']),
            code: r['code'] as String,
            label: r['label'] as String,
            cat: r['cat'] as String,
            lv: _asInt(r['lv']),
            refId: _asNullableInt(r['ref_id']),
            refTitle: _asString(r['ref_title']),
            quote: _asString(r['quote']),
            conf: _asString(r['conf']),
          ));
    }
    final guides = <int, List<GuidingLink>>{};
    for (final r in guideRows) {
      guides.putIfAbsent(_asInt(r['herb_id']), () => []).add(GuidingLink(
            id: _asInt(r['id']),
            herbId: _asInt(r['herb_id']),
            procId: _asNullableInt(r['proc_id']),
            procName: _asString(r['proc_name']),
            role: r['role'] as String,
            kind: _asString(r['kind']),
            target: _asString(r['target']),
            targetSys: _asString(r['target_sys']),
            dir: _asString(r['dir']),
            refId: _asNullableInt(r['ref_id']),
            refTitle: _asString(r['ref_title']),
            quote: _asString(r['quote']),
          ));
    }
    final bingji = <int, List<BingjiLink>>{};
    for (final r in bingjiRows) {
      bingji.putIfAbsent(_asInt(r['herb_id']), () => []).add(BingjiLink(
            code: r['code'] as String,
            label: r['label'] as String,
            cat: r['cat'] as String,
            lv: _asInt(r['lv']),
            quote: _asString(r['quote']),
          ));
    }
    final relations = <int, List<RelationLink>>{};
    for (final r in relationRows) {
      final rel = RelationLink(
        id: _asInt(r['id']),
        aId: _asInt(r['a_id']),
        aName: r['a_name'] as String,
        bId: _asInt(r['b_id']),
        bName: r['b_name'] as String,
        rel: r['rel'] as String,
        refId: _asNullableInt(r['ref_id']),
        refTitle: _asString(r['ref_title']),
        quote: _asString(r['quote']),
      );
      relations.putIfAbsent(rel.aId, () => []).add(rel);
      if (rel.bId != rel.aId) relations.putIfAbsent(rel.bId, () => []).add(rel);
    }
    return [
      for (final r in baseRows)
        HerbData(
          id: _asInt(r['id']),
          nameCn: r['name_cn'] as String,
          latin: _asString(r['latin']),
          family: _asString(r['family']),
          part: _asString(r['part']),
          isGuide: _asNullableInt(r['is_guide']),
          effectRaw: _asString(r['effect_raw']),
          indicationRaw: _asString(r['indication_raw']),
          aliases: aliases[_asInt(r['id'])],
          tags: tags[_asInt(r['id'])],
          loci: loci[_asInt(r['id'])],
          effects: effects[_asInt(r['id'])],
          bingji: bingji[_asInt(r['id'])],
          guides: guides[_asInt(r['id'])],
          procs: procs[_asInt(r['id'])],
          relations: relations[_asInt(r['id'])],
          parentId: _asNullableInt(r['parent_id']),
          parentName: _asString(r['parent_name']),
          variantKind: _asString(r['variant_kind']) ?? 'base',
          variantNote: _asString(r['variant_note']),
          usageText: _asString(r['usage_text']),
          cautionText: _asString(r['caution_text']),
          duListed: r['du_listed'] == null ? null : _asInt(r['du_listed']) == 1,
        ),
    ];
  }

  Future<HerbData?> getHerb(int id) async {
    final rows = await db.select(
      'SELECT $_herbColumns FROM herb h LEFT JOIN herb parent ON parent.id = h.parent_id WHERE h.id = ?',
      [id],
    );
    if (rows.isEmpty) return null;
    return (await _hydrate(rows)).first;
  }

  Future<List<HerbData>> allHerbs() async {
    final rows = await db.select(
      'SELECT $_herbColumns FROM herb h LEFT JOIN herb parent ON parent.id = h.parent_id ORDER BY h.name_cn',
    );
    return _hydrate(rows);
  }

  /// The base herb plus every related processed/origin variant (including
  /// nested links such as 生姜 → 干姜 → 炮姜). Used by the detail page for the
  /// side-by-side family card, so each member stays separately selectable.
  Future<List<HerbData>> familyOf(int herbId) async {
    final rootRows = await db.select('''
      WITH RECURSIVE anc(id, parent_id) AS (
        SELECT id, parent_id FROM herb WHERE id = ?
        UNION ALL
        SELECT h.id, h.parent_id FROM herb h JOIN anc a ON h.id = a.parent_id
      )
      SELECT id FROM anc WHERE parent_id IS NULL ORDER BY id LIMIT 1
    ''', [herbId]);
    if (rootRows.isEmpty) return [];
    final rootId = _asInt(rootRows.first['id']);
    final rows = await db.select('''
      WITH RECURSIVE tree(id) AS (
        SELECT ?
        UNION ALL
        SELECT h.id FROM herb h JOIN tree t ON h.parent_id = t.id
      )
      SELECT $_herbColumns FROM herb h LEFT JOIN herb parent ON parent.id = h.parent_id
      WHERE h.id IN (SELECT id FROM tree) ORDER BY h.id
    ''', [rootId]);
    return _hydrate(rows);
  }

  /// Builds the WHERE clause incrementally. Every condition is an independent
  /// EXISTS (AND at top level); value sets inside a condition are OR-ed.
  Future<List<HerbData>> search(HerbFilter filter) async {
    final where = <String>[];
    final args = <Object?>[];

    final q = filter.query.trim();
    if (q.isNotEmpty) {
      final like = '%${_escapeLike(q)}%';
      final parts = <String>[
        "h.name_cn LIKE ? ESCAPE '\\'",
        "IFNULL(parent.name_cn,'') LIKE ? ESCAPE '\\'",
        "IFNULL(h.latin,'') LIKE ? ESCAPE '\\'",
        "IFNULL(h.family,'') LIKE ? ESCAPE '\\'",
        "IFNULL(h.effect_raw,'') LIKE ? ESCAPE '\\'",
        "IFNULL(h.indication_raw,'') LIKE ? ESCAPE '\\'",
        "EXISTS (SELECT 1 FROM herb_alias qa WHERE qa.herb_id = h.id AND qa.alias LIKE ? ESCAPE '\\')",
        "EXISTS (SELECT 1 FROM herb_effect qe JOIN effect_dict qd ON qd.code = qe.code WHERE qe.herb_id = h.id AND qd.label LIKE ? ESCAPE '\\')",
        "EXISTS (SELECT 1 FROM herb_bingji qb JOIN bingji_dict qj ON qj.code = qb.code WHERE qb.herb_id = h.id AND qj.label LIKE ? ESCAPE '\\')",
      ];
      args.addAll(List.filled(9, like));
      if (q.charactersLength >= 3) {
        // The FTS table uses the trigram tokenizer; shorter needles are served
        // by the LIKE predicates above (trigrams cannot match < 3 characters).
        parts.add('h.id IN (SELECT herb_id FROM herb_fts WHERE herb_fts MATCH ?)');
        args.add('"${q.replaceAll('"', '""')}"');
      }
      where.add('(${parts.join(' OR ')})');
    }

    if (filter.effectCodes.isNotEmpty || filter.effectCats.isNotEmpty) {
      final parts = <String>[];
      if (filter.effectCodes.isNotEmpty) {
        parts.add('fe.code IN (${_marks(filter.effectCodes.length)})');
        args.addAll(filter.effectCodes);
      }
      if (filter.effectCats.isNotEmpty) {
        parts.add('fd.cat IN (${_marks(filter.effectCats.length)})');
        args.addAll(filter.effectCats);
      }
      where.add('EXISTS (SELECT 1 FROM herb_effect fe JOIN effect_dict fd ON fd.code = fe.code '
          'WHERE fe.herb_id = h.id AND fe.proc_id IS NULL AND (${parts.join(' OR ')}))');
    }

    for (final sys in kLocusSystemOrder) {
      final codes = filter.loci[sys];
      if (codes == null || codes.isEmpty) continue;
      if (filter.locusAll.contains(sys) && codes.length > 1) {
        where.add('(SELECT COUNT(DISTINCT fl.code) FROM herb_locus fl WHERE fl.herb_id = h.id '
            'AND fl.proc_id IS NULL AND fl.sys = ? AND fl.code IN (${_marks(codes.length)})) = ${codes.length}');
        args.add(sys);
        args.addAll(codes);
      } else {
        where.add('EXISTS (SELECT 1 FROM herb_locus fl WHERE fl.herb_id = h.id AND fl.proc_id IS NULL AND fl.sys = ? '
            'AND fl.code IN (${_marks(codes.length)}))');
        args.add(sys);
        args.addAll(codes);
      }
    }
    // Any custom coordinate system added outside the built-in list is still
    // honoured (future-proofing without a schema change).
    for (final entry in filter.loci.entries) {
      if (kLocusSystemOrder.contains(entry.key) || entry.value.isEmpty) continue;
      final codes = entry.value;
      where.add('EXISTS (SELECT 1 FROM herb_locus fl WHERE fl.herb_id = h.id AND fl.proc_id IS NULL AND fl.sys = ? '
          'AND fl.code IN (${_marks(codes.length)}))');
      args.add(entry.key);
      args.addAll(codes);
    }

    for (final entry in filter.tags.entries) {
      if (entry.value.isEmpty) continue;
      final codes = entry.value;
      where.add('EXISTS (SELECT 1 FROM herb_tag ft WHERE ft.herb_id = h.id AND ft.proc_id IS NULL AND ft.code IN (${_marks(codes.length)}))');
      args.addAll(codes);
    }

    if (filter.bingjiCodes.isNotEmpty) {
      where.add('EXISTS (SELECT 1 FROM herb_bingji fb WHERE fb.herb_id = h.id '
          'AND fb.code IN (${_marks(filter.bingjiCodes.length)}))');
      args.addAll(filter.bingjiCodes);
    }

    if (filter.guideRoles.isNotEmpty || filter.guideTargets.isNotEmpty || filter.guideDirs.isNotEmpty) {
      final g = <String>['fg.herb_id = h.id', 'fg.proc_id IS NULL'];
      final guideArgs = <Object?>[];
      if (filter.guideRoles.isNotEmpty) {
        g.add('fg.role IN (${_marks(filter.guideRoles.length)})');
        guideArgs.addAll(filter.guideRoles);
      }
      final place = <String>[];
      final placeArgs = <Object?>[];
      if (filter.guideTargets.isNotEmpty) {
        final targetParts = <String>['fg.target IN (${_marks(filter.guideTargets.length)})'];
        placeArgs.addAll(filter.guideTargets);
        if (filter.includeDirectionalGuides) {
          final wantsUp = filter.guideTargets.any(kUpperJiaoTargetOrgans.contains);
          final wantsDown = filter.guideTargets.any(kLowerJiaoTargetOrgans.contains);
          if (wantsUp) {
            targetParts.add("fg.dir = 'up'");
          }
          if (wantsDown) {
            targetParts.add("fg.dir = 'down'");
          }
        }
        place.add('(${targetParts.join(' OR ')})');
      }
      if (filter.guideDirs.isNotEmpty) {
        place.add('fg.dir IN (${_marks(filter.guideDirs.length)})');
        placeArgs.addAll(filter.guideDirs);
      }
      if (place.isNotEmpty) {
        g.add('(${place.join(' OR ')})');
        guideArgs.addAll(placeArgs);
      }
      where.add('EXISTS (SELECT 1 FROM guiding fg WHERE ${g.join(' AND ')})');
      args.addAll(guideArgs);
    }

    final sql = 'SELECT $_herbColumns FROM herb h LEFT JOIN herb parent ON parent.id = h.parent_id '
        '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} ORDER BY h.id';
    final rows = await db.select(sql, args);
    final items = await _hydrate(rows);
    _sort(items, filter);
    return items;
  }

  int _relevance(HerbData herb, HerbFilter f) {
    int score = 0;
    if (f.effectCodes.isNotEmpty || f.effectCats.isNotEmpty) {
      for (final e in herb.distinctEffects) {
        if (f.effectCodes.contains(e.code) || f.effectCats.contains(e.cat)) {
          score += e.lv == 0 ? 15 : e.lv * 20 + 5;
        }
      }
    }
    if (f.bingjiCodes.isNotEmpty) {
      for (final b in herb.distinctBingji) {
        if (f.bingjiCodes.contains(b.code)) score += b.lv * 14 + 4;
      }
    }
    if (f.guideRoles.isNotEmpty || f.guideTargets.isNotEmpty || f.guideDirs.isNotEmpty) {
      if (herb.hasGuide) score += 8;
    }
    score += herb.rankingWeight * 2;
    if (herb.hasGuide) score += 1;
    return score;
  }

  void _sort(List<HerbData> items, HerbFilter f) {
    switch (f.sortKey) {
      case 'name':
        items.sort((a, b) => a.nameCn.compareTo(b.nameCn));
      case 'weight':
        items.sort((a, b) {
          final w = b.rankingWeight.compareTo(a.rankingWeight);
          if (w != 0) return w;
          final r = _relevance(b, f).compareTo(_relevance(a, f));
          return r != 0 ? r : a.id.compareTo(b.id);
        });
      default:
        items.sort((a, b) {
          final s = _relevance(b, f).compareTo(_relevance(a, f));
          if (s != 0) return s;
          final w = b.rankingWeight.compareTo(a.rankingWeight);
          return w != 0 ? w : a.id.compareTo(b.id);
        });
    }
  }

  Future<CompatMatches> compatCandidates({
    required HerbData principal,
    required Map<String, Set<String>> tagCodes,
    Set<String>? targetMeridians,
  }) async {
    final meridians = targetMeridians ?? principal.organs.toSet();
    if (meridians.isEmpty || tagCodes.values.every((s) => s.isEmpty)) {
      return const CompatMatches(items: [], excludedByContraindication: []);
    }
    final filter = HerbFilter(
      tags: {for (final e in tagCodes.entries) e.key: {...e.value}},
      loci: {'jingluo': {...meridians}},
      sortKey: 'weight',
    );
    final matches = await search(filter);
    final unsafe = <int>{
      for (final r in principal.relations)
        if (r.isContraindicated) r.otherId(principal.id),
    };
    final excluded = <String>[];
    final items = <HerbData>[];
    for (final h in matches) {
      if (h.id == principal.id) continue;
      if (unsafe.contains(h.id)) {
        excluded.add(h.nameCn);
      } else {
        items.add(h);
      }
    }
    return CompatMatches(
      items: rankCompatReferences(principal, items, meridians),
      excludedByContraindication: excluded,
    );
  }

  // ---------------------------------------------------------------------------
  // Write: herbs and their child records
  // ---------------------------------------------------------------------------

  Future<int> createHerb(HerbBasicInput input) {
    return _guard(() async {
      final name = input.nameCn.trim();
      if (name.isEmpty) throw RepositoryException('药名不能为空');
      final kind = const {'base', 'processed', 'origin'}.contains(input.variantKind) ? input.variantKind : 'base';
      final parentId = kind == 'base' ? null : input.parentId;
      return db.transaction((tx) async {
        final id = await tx.runInsert(
          'INSERT INTO herb (name_cn, latin, family, part, is_guide, effect_raw, indication_raw, '
          'parent_id, variant_kind, variant_note) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [name, cleanNullable(input.latin), cleanNullable(input.family), cleanNullable(input.part),
            input.isGuide, cleanNullable(input.effectRaw), cleanNullable(input.indicationRaw),
            parentId, kind, kind == 'base' ? null : cleanNullable(input.variantNote)],
        );
        for (final alias in uniqueStrings(input.aliases.map((e) => e.trim()))) {
          await tx.runInsert('INSERT INTO herb_alias (herb_id, alias) VALUES (?, ?)', [id, alias]);
        }
        return id;
      });
    });
  }

  Future<void> updateHerb(int id, HerbBasicInput input) {
    return _guard(() async {
      final name = input.nameCn.trim();
      if (name.isEmpty) throw RepositoryException('药名不能为空');
      final kind = const {'base', 'processed', 'origin'}.contains(input.variantKind) ? input.variantKind : 'base';
      final parentId = kind == 'base' ? null : input.parentId;
      if (parentId == id) throw RepositoryException('药材不能把自己作为同组归属');
      await db.transaction((tx) async {
        final changed = await tx.runUpdate(
          'UPDATE herb SET name_cn = ?, latin = ?, family = ?, part = ?, is_guide = ?, effect_raw = ?, indication_raw = ?, '
          'parent_id = ?, variant_kind = ?, variant_note = ? WHERE id = ?',
          [name, cleanNullable(input.latin), cleanNullable(input.family), cleanNullable(input.part),
            input.isGuide, cleanNullable(input.effectRaw), cleanNullable(input.indicationRaw),
            parentId, kind, kind == 'base' ? null : cleanNullable(input.variantNote), id],
        );
        if (changed == 0) throw RepositoryException('药材不存在或已被删除');
        await tx.runDelete('DELETE FROM herb_alias WHERE herb_id = ?', [id]);
        for (final alias in uniqueStrings(input.aliases.map((e) => e.trim()))) {
          await tx.runInsert('INSERT INTO herb_alias (herb_id, alias) VALUES (?, ?)', [id, alias]);
        }
      });
    });
  }

  Future<void> deleteHerb(int id) {
    return _guard(() async {
      final changed = await db.delete('DELETE FROM herb WHERE id = ?', [id]);
      if (changed == 0) throw RepositoryException('药材不存在或已被删除');
    });
  }

  Future<int> addProc(int herbId, String name, String? note) {
    return _guard(() async {
      final n = name.trim();
      if (n.isEmpty) throw RepositoryException('炮制名称不能为空');
      return db.write('INSERT INTO herb_proc (herb_id, proc_name, note) VALUES (?, ?, ?)',
          [herbId, n, cleanNullable(note)]);
    });
  }

  Future<void> deleteProc(int id) => _guard(() => db.delete('DELETE FROM herb_proc WHERE id = ?', [id]));

  Future<int> addTag({
    required int herbId,
    int? procId,
    required String code,
    int? lv,
    int? refId,
    String? quote,
    String? conf,
  }) {
    return _guard(() => db.write(
          'INSERT INTO herb_tag (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (?, ?, ?, ?, ?, ?, ?)',
          [herbId, procId, code, lv, refId, cleanNullable(quote), cleanNullable(conf)],
        ));
  }

  Future<void> deleteTag(int id) => _guard(() => db.delete('DELETE FROM herb_tag WHERE id = ?', [id]));

  Future<int> addLocus({
    required int herbId,
    int? procId,
    required String sys,
    required String code,
    int? refId,
    String? quote,
  }) {
    return _guard(() => db.write(
          'INSERT INTO herb_locus (herb_id, proc_id, sys, code, ref_id, quote) VALUES (?, ?, ?, ?, ?, ?)',
          [herbId, procId, sys, code, refId, cleanNullable(quote)],
        ));
  }

  Future<void> deleteLocus(int id) => _guard(() => db.delete('DELETE FROM herb_locus WHERE id = ?', [id]));

  Future<int> addEffect({
    required int herbId,
    int? procId,
    required String code,
    int lv = 0,
    int? refId,
    String? quote,
    String? conf,
  }) {
    return _guard(() => db.write(
          'INSERT INTO herb_effect (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (?, ?, ?, ?, ?, ?, ?)',
          [herbId, procId, code, lv.clamp(0, 3), refId, cleanNullable(quote), cleanNullable(conf)],
        ));
  }

  Future<void> deleteEffect(int id) => _guard(() => db.delete('DELETE FROM herb_effect WHERE id = ?', [id]));

  Future<int> addGuiding({
    required int herbId,
    int? procId,
    required String role,
    String? kind,
    String? target,
    String? dir,
    int? refId,
    String? quote,
  }) {
    return _guard(() {
      final normalizedKind = (kind == null || kind.isEmpty) ? null : kind;
      final normalizedTarget = normalizedKind == 'jingluo' ? target : null;
      final normalizedDir = normalizedKind == 'fangwei' ? dir : null;
      final targetSys = normalizedKind == 'jingluo' ? 'jingluo' : null;
      return db.write(
        'INSERT INTO guiding (herb_id, proc_id, role, kind, target, target_sys, dir, ref_id, quote) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [herbId, procId, role, normalizedKind, normalizedTarget, targetSys, normalizedDir, refId, cleanNullable(quote)],
      );
    });
  }

  Future<void> deleteGuiding(int id) => _guard(() => db.delete('DELETE FROM guiding WHERE id = ?', [id]));

  Future<void> upsertHerbBingji({required int herbId, required String code, int lv = 0, String? quote}) {
    return _guard(() => db.execute(
          'INSERT INTO herb_bingji (herb_id, code, lv, quote) VALUES (?, ?, ?, ?) '
          'ON CONFLICT(herb_id, code) DO UPDATE SET lv = excluded.lv, quote = excluded.quote',
          [herbId, code, lv.clamp(0, 3), cleanNullable(quote)],
        ));
  }

  Future<void> deleteHerbBingji(int herbId, String code) =>
      _guard(() => db.delete('DELETE FROM herb_bingji WHERE herb_id = ? AND code = ?', [herbId, code]));

  Future<int> addRelation({
    required int aId,
    required int bId,
    required String rel,
    int? refId,
    String? quote,
  }) {
    return _guard(() {
      if (aId == bId) throw RepositoryException('药材不能与自身建立配伍关系');
      return db.write('INSERT INTO herb_rel (a_id, b_id, rel, ref_id, quote) VALUES (?, ?, ?, ?, ?)',
          [aId, bId, rel, refId, cleanNullable(quote)]);
    });
  }

  Future<void> deleteRelation(int id) => _guard(() => db.delete('DELETE FROM herb_rel WHERE id = ?', [id]));

  // ---------------------------------------------------------------------------
  // Write: dictionaries and references
  // ---------------------------------------------------------------------------

  String _newCode(String prefix) => '${prefix}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<String> addTagDict({required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('类别和取值都不能为空');
      final exists = await db.select('SELECT 1 FROM tag_dict WHERE cat = ? AND label = ?', [c, l]);
      if (exists.isNotEmpty) throw RepositoryException('该药性类别下已存在“$l”');
      final code = _newCode('tag');
      await db.write('INSERT INTO tag_dict (code, cat, label, kind) VALUES (?, ?, ?, ?)',
          [code, c, l, 'enum']);
      return code;
    });
  }

  Future<void> updateTagDict(String code, {required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('类别和取值都不能为空');
      await db.update('UPDATE tag_dict SET cat = ?, label = ? WHERE code = ?', [c, l, code]);
    });
  }

  Future<void> deleteTagDict(String code) => _guard(() => db.delete('DELETE FROM tag_dict WHERE code = ?', [code]));

  Future<String> addEffectDict({required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('功效类别和名称都不能为空');
      final exists = await db.select('SELECT 1 FROM effect_dict WHERE label = ?', [l]);
      if (exists.isNotEmpty) throw RepositoryException('功效词条“$l”已经存在');
      final code = _newCode('eff');
      await db.write('INSERT INTO effect_dict (code, label, cat) VALUES (?, ?, ?)', [code, l, c]);
      return code;
    });
  }

  Future<void> updateEffectDict(String code, {required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('功效类别和名称都不能为空');
      final clash = await db.select('SELECT 1 FROM effect_dict WHERE label = ? AND code <> ?', [l, code]);
      if (clash.isNotEmpty) throw RepositoryException('功效词条“$l”已经存在');
      await db.update('UPDATE effect_dict SET cat = ?, label = ? WHERE code = ?', [c, l, code]);
    });
  }

  Future<void> deleteEffectDict(String code) => _guard(() => db.delete('DELETE FROM effect_dict WHERE code = ?', [code]));

  Future<String> addBingjiDict({required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('病机类别和名称都不能为空');
      final exists = await db.select('SELECT 1 FROM bingji_dict WHERE label = ?', [l]);
      if (exists.isNotEmpty) throw RepositoryException('病机“$l”已经存在');
      final code = _newCode('bj');
      await db.write('INSERT INTO bingji_dict (code, label, cat) VALUES (?, ?, ?)', [code, l, c]);
      return code;
    });
  }

  Future<void> updateBingjiDict(String code, {required String cat, required String label}) {
    return _guard(() async {
      final c = cat.trim(), l = label.trim();
      if (c.isEmpty || l.isEmpty) throw RepositoryException('病机类别和名称都不能为空');
      final clash = await db.select('SELECT 1 FROM bingji_dict WHERE label = ? AND code <> ?', [l, code]);
      if (clash.isNotEmpty) throw RepositoryException('病机“$l”已经存在');
      await db.update('UPDATE bingji_dict SET cat = ?, label = ? WHERE code = ?', [c, l, code]);
    });
  }

  Future<void> deleteBingjiDict(String code) => _guard(() => db.delete('DELETE FROM bingji_dict WHERE code = ?', [code]));

  Future<int> addRef({required String title, String? author, String? era, String? note}) {
    return _guard(() async {
      final t = title.trim();
      if (t.isEmpty) throw RepositoryException('文献标题不能为空');
      return db.write('INSERT INTO ref (title, author, era, note) VALUES (?, ?, ?, ?)',
          [t, cleanNullable(author), cleanNullable(era), cleanNullable(note)]);
    });
  }

  Future<void> updateRef(int id, {required String title, String? author, String? era, String? note}) {
    return _guard(() async {
      final t = title.trim();
      if (t.isEmpty) throw RepositoryException('文献标题不能为空');
      await db.update('UPDATE ref SET title = ?, author = ?, era = ?, note = ? WHERE id = ?',
          [t, cleanNullable(author), cleanNullable(era), cleanNullable(note), id]);
    });
  }

  Future<void> deleteRef(int id) => _guard(() => db.delete('DELETE FROM ref WHERE id = ?', [id]));

  // ---------------------------------------------------------------------------
  // Formulas (读方 / 配药台)
  // ---------------------------------------------------------------------------

  FormulaItemData _formulaItemFromRow(Map<String, Object?> row) {
    return FormulaItemData(
      id: _asInt(row['id']),
      formulaId: _asInt(row['formula_id']),
      herbId: _asNullableInt(row['herb_id']),
      herbName: (row['herb_name'] as String?) ?? '',
      role: (row['role'] as String?) ?? 'add',
      doseText: _asString(row['dose_text']),
      sortOrder: _asInt(row['sort_order']),
      note: _asString(row['note']),
    );
  }

  FormulaData _formulaFromRow(Map<String, Object?> row, List<FormulaItemData> items) {
    return FormulaData(
      id: _asInt(row['id']),
      name: (row['name'] as String?) ?? '',
      alias: _asString(row['alias']),
      source: _asString(row['source']),
      category: _asString(row['category']),
      functionText: _asString(row['function_text']),
      indicationText: _asString(row['indication_text']),
      usageText: _asString(row['usage_text']),
      analysisText: _asString(row['analysis_text']),
      modificationText: _asString(row['modification_text']),
      cautionText: _asString(row['caution_text']),
      mnemonic: _asString(row['mnemonic']),
      isBuiltin: _asInt(row['is_builtin']) == 1,
      items: items,
    );
  }

  Future<List<FormulaData>> listFormulas() {
    return _guard(() async {
      final frows = await db.select('SELECT * FROM formula ORDER BY is_builtin ASC, id ASC');
      final irows = await db.select('SELECT * FROM formula_item ORDER BY formula_id ASC, sort_order ASC, id ASC');
      final grouped = <int, List<FormulaItemData>>{};
      for (final row in irows) {
        final item = _formulaItemFromRow(row);
        grouped.putIfAbsent(item.formulaId, () => []).add(item);
      }
      return [for (final row in frows) _formulaFromRow(row, grouped[_asInt(row['id'])] ?? const [])];
    });
  }

  Future<FormulaData?> getFormula(int id) {
    return _guard(() async {
      final frows = await db.select('SELECT * FROM formula WHERE id = ?', [id]);
      if (frows.isEmpty) return null;
      final irows = await db.select('SELECT * FROM formula_item WHERE formula_id = ? ORDER BY sort_order ASC, id ASC', [id]);
      return _formulaFromRow(frows.first, [for (final row in irows) _formulaItemFromRow(row)]);
    });
  }

  /// Source-backed derivation edges among built-in formulas. Composition-only
  /// recognition is separate (client-side) and covers custom formulas too.
  Future<List<FormulaDerivation>> formulaDerivations() {
    return _guard(() async {
      final rows = await db.select('''
        SELECT d.id, d.parent_id, d.child_id, d.relation, d.note, d.source,
               p.name AS parent_name, c.name AS child_name
        FROM formula_derivation d
        JOIN formula p ON p.id = d.parent_id
        JOIN formula c ON c.id = d.child_id
        ORDER BY d.id
      ''');
      return [
        for (final r in rows)
          FormulaDerivation(
            id: _asInt(r['id']),
            parentId: _asInt(r['parent_id']),
            childId: _asInt(r['child_id']),
            relation: r['relation'] as String,
            parentName: r['parent_name'] as String,
            childName: r['child_name'] as String,
            note: _asString(r['note']),
            source: _asString(r['source']),
          ),
      ];
    });
  }

  Future<int> createFormula(FormulaInput input) {
    return _guard(() async {
      final name = input.name.trim();
      if (name.isEmpty) throw RepositoryException('方名不能为空');
      if (input.items.isEmpty) throw RepositoryException('方中至少保留一味药');
      final clash = await db.select('SELECT 1 FROM formula WHERE name = ?', [name]);
      if (clash.isNotEmpty) throw RepositoryException('同名方剂已存在，请换一个名字');
      final now = DateTime.now().toIso8601String();
      var newId = 0;
      await db.transaction((tx) async {
        await tx.runCustom(
          'INSERT INTO formula (name, alias, source, category, function_text, indication_text, usage_text, analysis_text, modification_text, caution_text, mnemonic, is_builtin, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)',
          [name, input.alias, input.source, input.category, input.functionText, input.indicationText,
           input.usageText, input.analysisText, input.modificationText, input.cautionText, input.mnemonic, now, now],
        );
        final idRows = await tx.runSelect('SELECT last_insert_rowid() AS id', const []);
        newId = _asInt(idRows.first['id']);
        for (var i = 0; i < input.items.length; i++) {
          final item = input.items[i];
          await tx.runCustom(
            'INSERT INTO formula_item (formula_id, herb_id, herb_name, role, dose_text, sort_order, note) VALUES (?, ?, ?, ?, ?, ?, ?)',
            [newId, item.herbId, item.herbName, item.role, item.doseText, i, item.note],
          );
        }
      });
      return newId;
    });
  }

  Future<void> updateFormula(int id, FormulaInput input) {
    return _guard(() async {
      final name = input.name.trim();
      if (name.isEmpty) throw RepositoryException('方名不能为空');
      if (input.items.isEmpty) throw RepositoryException('方中至少保留一味药');
      final existing = await db.select('SELECT is_builtin FROM formula WHERE id = ?', [id]);
      if (existing.isEmpty) throw RepositoryException('要修改的方剂不存在');
      if (_asInt(existing.first['is_builtin']) == 1) {
        throw RepositoryException('内置底方为只读，请另存为「我的方」后再改');
      }
      final clash = await db.select('SELECT 1 FROM formula WHERE name = ? AND id <> ?', [name, id]);
      if (clash.isNotEmpty) throw RepositoryException('同名方剂已存在，请换一个名字');
      final now = DateTime.now().toIso8601String();
      await db.transaction((tx) async {
        await tx.runCustom(
          'UPDATE formula SET name = ?, alias = ?, source = ?, category = ?, function_text = ?, indication_text = ?, usage_text = ?, analysis_text = ?, modification_text = ?, caution_text = ?, mnemonic = ?, updated_at = ? WHERE id = ?',
          [name, input.alias, input.source, input.category, input.functionText, input.indicationText,
           input.usageText, input.analysisText, input.modificationText, input.cautionText, input.mnemonic, now, id],
        );
        await tx.runCustom('DELETE FROM formula_item WHERE formula_id = ?', [id]);
        for (var i = 0; i < input.items.length; i++) {
          final item = input.items[i];
          await tx.runCustom(
            'INSERT INTO formula_item (formula_id, herb_id, herb_name, role, dose_text, sort_order, note) VALUES (?, ?, ?, ?, ?, ?, ?)',
            [id, item.herbId, item.herbName, item.role, item.doseText, i, item.note],
          );
        }
      });
    });
  }

  Future<void> deleteFormula(int id) {
    return _guard(() async {
      final rows = await db.select('SELECT is_builtin FROM formula WHERE id = ?', [id]);
      if (rows.isEmpty) return;
      if (_asInt(rows.first['is_builtin']) == 1) throw RepositoryException('内置底方不可删除');
      await db.delete('DELETE FROM formula WHERE id = ?', [id]);
    });
  }

  /// Restores the labelled demo dataset. Used by the data panel and tests.
  Future<void> resetDemoData() {
    return _guard(() async {
      final raw = await rootBundle.loadString('assets/seed/seed.json');
      final statements = (jsonDecode(raw) as List<dynamic>).cast<String>();
      await db.transaction((tx) async {
        for (final table in const [
          'formula_derivation', 'formula_item', 'formula', 'herb_rel', 'guiding', 'herb_bingji', 'herb_tag', 'herb_locus', 'herb_effect',
          'herb_proc', 'herb_alias', 'herb', 'effect_dict', 'bingji_dict', 'tag_dict', 'meridian_map', 'ref',
        ]) {
          await tx.runCustom('DELETE FROM $table');
        }
        await tx.runCustom('DELETE FROM herb_fts');
        for (final statement in statements) {
          await tx.runCustom(statement);
        }
      });
    });
  }
}

extension on String {
  int get charactersLength => runes.length;
}
