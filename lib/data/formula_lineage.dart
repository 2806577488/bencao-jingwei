import 'formula_derivation.dart';
import 'models.dart';

/// Maps each herb id to the name of its top-level family group.
///
/// 炙甘草 → 甘草, 黑顺片 → 附子, 法半夏 → 半夏, 川牛膝 → 牛膝.  Each group is
/// treated as one "药味" for composition comparison, while the actual name in
/// a formula is kept for display and 炮制规格变化 detection.
class FormulaHerbFamilyIndex {
  FormulaHerbFamilyIndex._(this._rootByHerbId);

  factory FormulaHerbFamilyIndex.fromHerbs(Iterable<HerbData> herbs) {
    final byId = <int, HerbData>{for (final h in herbs) h.id: h};
    final roots = <int, String>{};
    // Distinct Pharmacopoeia drugs that happen to share a source plant (or a
    // UI comparison family) must NOT be folded together for composition
    // matching.  e.g. 四逆汤 uses 干姜 while 桂枝加附子汤 uses 生姜: folding
    // 干姜 → 生姜 makes unrelated formulae look like 加减方.  胆南星 differs
    // from 天南星 in nature (凉 vs 温).  Origin variants (川牛膝 vs 牛膝,
    // 南沙参 vs 北沙参, 关黄柏 vs 黄柏, 南五味子 vs 五味子, 川木香 vs 木香)
    // are different source species/regions and stay separate too.
    const keepSeparate = {'干姜', '熟地黄', '红参', '胆南星'};
    for (final h in herbs) {
      var current = h;
      final seen = <int>{current.id};
      var guard = 0;
      while (true) {
        if (keepSeparate.contains(current.nameCn) || current.variantKind == 'origin') break;
        final pid = current.parentId;
        if (pid == null || !byId.containsKey(pid) || guard++ >= 20) break;
        final parent = byId[pid]!;
        if (!seen.add(parent.id)) break;
        current = parent;
      }
      roots[h.id] = current.nameCn;
    }
    return FormulaHerbFamilyIndex._(roots);
  }

  final Map<int, String> _rootByHerbId;

  String rootNameForHerbId(int herbId, String fallback) => _rootByHerbId[herbId] ?? fallback;

  String rootNameForItem(FormulaItemData item) {
    final id = item.herbId;
    if (id != null) return _rootByHerbId[id] ?? item.herbName;
    return item.herbName;
  }

  FormulaStructure structureOf(FormulaData formula) {
    final normalized = <String>{};
    final display = <String, String>{};
    for (final item in formula.items) {
      final root = rootNameForItem(item);
      if (root.isEmpty) continue;
      normalized.add(root);
      display.putIfAbsent(root, () => item.herbName);
    }
    return FormulaStructure(
      formulaId: formula.id,
      name: formula.name,
      normalizedHerbs: normalized,
      displayByNormalized: display,
    );
  }
}

/// One lineage item shown in the reader: either a curated source-backed edge
/// or a purely structural match found by comparing ingredient families.
class FormulaLineageEntry {
  const FormulaLineageEntry({
    required this.otherId,
    required this.otherName,
    required this.relation,
    required this.otherIsBase,
    required this.curated,
    this.note,
    this.source,
    this.changes,
    this.similarity,
    this.kindLabel,
  });

  final int otherId;
  final String otherName;
  /// One of kFormulaDerivationLabels keys (add/remove/modify/merge/derive/modern/same).
  final String relation;
  final String? kindLabel;
  /// true: other is the base, subject is derived; false: subject is the base.
  final bool otherIsBase;
  final bool curated;
  final String? note;
  final String? source;
  /// Ingredient-level change summary from base → derived.
  final String? changes;
  final double? similarity;

  String get relationLabel => kindLabel ?? kFormulaDerivationLabels[relation] ?? relation;
}

class FormulaLineage {
  const FormulaLineage({
    required this.entries,
    this.declaredBaseId,
    this.declaredBaseName,
    this.declaredBaseChanges,
  });

  final List<FormulaLineageEntry> entries;
  /// For a saved "我的方": the base name recorded in alias (`底方：…`), when it
  /// still matches a built-in formula.
  final int? declaredBaseId;
  final String? declaredBaseName;
  final String? declaredBaseChanges;
}

String? _matchKindToRelation(FormulaMatchKind kind) {
  return switch (kind) {
    FormulaMatchKind.sameComposition => 'same',
    FormulaMatchKind.addHerbs => 'add',
    FormulaMatchKind.removeHerbs => 'remove',
    FormulaMatchKind.modified => 'modify',
  };
}

/// Combines curated lineage rows with structural recognition. Curated edges
/// win over structure-only matches for the same other formula.
FormulaLineage buildFormulaLineage({
  required FormulaData subject,
  required List<FormulaData> allFormulas,
  required List<FormulaDerivation> curatedEdges,
  required FormulaHerbFamilyIndex familyIndex,
  int limit = 8,
}) {
  final structures = <int, FormulaStructure>{
    for (final f in allFormulas) f.id: familyIndex.structureOf(f),
  };
  final subjectStructure = structures[subject.id] ?? familyIndex.structureOf(subject);
  final byId = <int, FormulaData>{for (final f in allFormulas) f.id: f};

  final entries = <FormulaLineageEntry>[];
  final curatedOtherIds = <int>{};

  for (final edge in curatedEdges) {
    if (edge.parentId != subject.id && edge.childId != subject.id) continue;
    final otherIsBase = edge.childId == subject.id;
    final otherId = otherIsBase ? edge.parentId : edge.childId;
    final otherName = otherIsBase ? edge.parentName : edge.childName;
    curatedOtherIds.add(otherId);
    String? changes;
    final otherFormula = byId[otherId];
    if (otherFormula != null) {
      final otherStruct = structures[otherId];
      if (otherStruct != null) {
        final base = otherIsBase ? otherStruct : subjectStructure;
        final derived = otherIsBase ? subjectStructure : otherStruct;
        final summary = describeFormulaChanges(base, derived);
        if (summary != '组成相同') changes = summary;
      }
    }
    entries.add(FormulaLineageEntry(
      otherId: otherId,
      otherName: otherName,
      relation: edge.relation,
      otherIsBase: otherIsBase,
      curated: true,
      note: edge.note,
      source: edge.source,
      changes: changes,
    ));
  }

  // Declared base on a custom formula (alias "底方：…"): show it even when the
  // composition has changed beyond structural thresholds.
  int? declaredBaseId;
  String? declaredBaseName;
  String? declaredBaseChanges;
  final declaredName = subject.declaredBaseName;
  if (declaredName != null) {
    FormulaData? declared;
    for (final f in allFormulas) {
      if (f.name == declaredName) {
        declared = f;
        break;
      }
    }
    if (declared != null) {
      declaredBaseId = declared.id;
      declaredBaseName = declared.name;
      final baseStruct = structures[declared.id];
      if (baseStruct != null) {
        final summary = describeFormulaChanges(baseStruct, subjectStructure);
        if (summary != '组成相同') declaredBaseChanges = summary;
      }
    }
  }

  final corpus = [for (final f in allFormulas) if (f.id != subject.id) structures[f.id] ?? familyIndex.structureOf(f)];
  final matches = recognizeFormulaDerivations(subject: subjectStructure, corpus: corpus, limit: limit);
  for (final m in matches) {
    if (curatedOtherIds.contains(m.otherId)) continue;
    if (declaredBaseId != null && m.otherId == declaredBaseId) continue;
    String? changes;
    if (m.added.isNotEmpty || m.removed.isNotEmpty) {
      final clean = m.summary;
      // The summary already speaks in the subject's direction; keep it as note.
      changes = clean;
    }
    entries.add(FormulaLineageEntry(
      otherId: m.otherId,
      otherName: m.otherName,
      relation: _matchKindToRelation(m.kind) ?? 'derive',
      kindLabel: m.kind.label,
      otherIsBase: m.otherIsBase,
      curated: false,
      note: m.summary,
      changes: changes,
      similarity: m.similarity,
    ));
  }

  return FormulaLineage(
    entries: entries,
    declaredBaseId: declaredBaseId,
    declaredBaseName: declaredBaseName,
    declaredBaseChanges: declaredBaseChanges,
  );
}
