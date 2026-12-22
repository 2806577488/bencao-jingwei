import 'catalog.dart';

List<String> uniqueStrings(Iterable<String> values) {
  final seen = <String>{};
  final out = <String>[];
  for (final v in values) {
    if (v.isEmpty) continue;
    if (seen.add(v)) out.add(v);
  }
  return out;
}

class DictEntry {
  const DictEntry({
    required this.code,
    required this.label,
    required this.cat,
    this.kind,
    this.refId,
    this.usage = 0,
  });

  final String code;
  final String label;
  final String cat;
  final String? kind;
  final int? refId;
  final int usage;
}

class RefEntry {
  const RefEntry({
    required this.id,
    required this.title,
    this.author,
    this.era,
    this.note,
    this.usage = 0,
  });

  final int id;
  final String title;
  final String? author;
  final String? era;
  final String? note;
  final int usage;
}

class ProcInfo {
  const ProcInfo({required this.id, required this.name, this.note});

  final int id;
  final String name;
  final String? note;
}

class TagLink {
  const TagLink({
    required this.id,
    required this.herbId,
    this.procId,
    this.procName,
    required this.code,
    required this.cat,
    required this.label,
    this.lv,
    this.refId,
    this.refTitle,
    this.quote,
    this.conf,
  });

  final int id;
  final int herbId;
  final int? procId;
  final String? procName;
  final String code;
  final String cat;
  final String label;
  final int? lv;
  final int? refId;
  final String? refTitle;
  final String? quote;
  final String? conf;
}

class LocusLink {
  const LocusLink({
    required this.id,
    required this.herbId,
    this.procId,
    this.procName,
    required this.sys,
    required this.code,
    this.refId,
    this.refTitle,
    this.quote,
  });

  final int id;
  final int herbId;
  final int? procId;
  final String? procName;
  final String sys;
  final String code;
  final int? refId;
  final String? refTitle;
  final String? quote;
}

class EffectLink {
  const EffectLink({
    required this.id,
    required this.herbId,
    this.procId,
    this.procName,
    required this.code,
    required this.label,
    required this.cat,
    required this.lv,
    this.refId,
    this.refTitle,
    this.quote,
    this.conf,
  });

  final int id;
  final int herbId;
  final int? procId;
  final String? procName;
  final String code;
  final String label;
  final String cat;
  final int lv;
  final int? refId;
  final String? refTitle;
  final String? quote;
  final String? conf;
}

class GuidingLink {
  const GuidingLink({
    required this.id,
    required this.herbId,
    this.procId,
    this.procName,
    required this.role,
    this.kind,
    this.target,
    this.targetSys,
    this.dir,
    this.refId,
    this.refTitle,
    this.quote,
  });

  final int id;
  final int herbId;
  final int? procId;
  final String? procName;
  final String role;
  final String? kind;
  final String? target;
  final String? targetSys;
  final String? dir;
  final int? refId;
  final String? refTitle;
  final String? quote;

  String get roleLabel => kGuideRoleLabels[role] ?? role;
  String get kindLabel => kind == null ? '未注明类型' : (kGuideKindLabels[kind] ?? kind!);
  String get destination => guidingDirectionText(kind, target, dir);
}

class BingjiLink {
  const BingjiLink({required this.code, required this.label, required this.cat, required this.lv, this.quote});

  final String code;
  final String label;
  final String cat;
  final int lv;
  final String? quote;
}

class RelationLink {
  const RelationLink({
    required this.id,
    required this.aId,
    required this.aName,
    required this.bId,
    required this.bName,
    required this.rel,
    this.refId,
    this.refTitle,
    this.quote,
  });

  final int id;
  final int aId;
  final String aName;
  final int bId;
  final String bName;
  final String rel;
  final int? refId;
  final String? refTitle;
  final String? quote;

  bool get isContraindicated => rel == 'fan' || rel == 'jiuwei';
  String get relLabel => kRelLabels[rel] ?? rel;
  int otherId(int herbId) => herbId == aId ? bId : aId;
  String otherName(int herbId) => herbId == aId ? bName : aName;
}

class SourceRef {
  const SourceRef({required this.id, required this.title, this.author, this.era, this.note});

  final int id;
  final String title;
  final String? author;
  final String? era;
  final String? note;
}

/// Complete herb profile. The same class backs list rows and the detail page;
/// list loading still fetches all child rows for the matched ids so chips can
/// be rendered without N+1 queries.
class HerbData {
  HerbData({
    required this.id,
    required this.nameCn,
    this.latin,
    this.family,
    this.part,
    this.isGuide,
    this.effectRaw,
    this.indicationRaw,
    List<String>? aliases,
    List<TagLink>? tags,
    List<LocusLink>? loci,
    List<EffectLink>? effects,
    List<BingjiLink>? bingji,
    List<GuidingLink>? guides,
    List<ProcInfo>? procs,
    List<RelationLink>? relations,
    this.parentId,
    this.parentName,
    this.variantKind = 'base',
    this.variantNote,
    this.usageText,
    this.cautionText,
    this.duListed,
  })  : aliases = aliases ?? const [],
        tags = tags ?? const [],
        loci = loci ?? const [],
        effects = effects ?? const [],
        bingji = bingji ?? const [],
        guides = guides ?? const [],
        procs = procs ?? const [],
        relations = relations ?? const [];

  final int id;
  final String nameCn;
  final String? latin;
  final String? family;
  final String? part;
  final int? isGuide;
  final String? effectRaw;
  final String? indicationRaw;
  final List<String> aliases;
  final List<TagLink> tags;
  final List<LocusLink> loci;
  final List<EffectLink> effects;
  final List<BingjiLink> bingji;
  final List<GuidingLink> guides;
  final List<ProcInfo> procs;
  final List<RelationLink> relations;
  /// Same-family parent: e.g. 炙甘草 → 甘草, 川牛膝 → 牛膝.
  final int? parentId;
  final String? parentName;
  /// 'base' = independently entered herb, 'processed' = 炮制品,
  /// 'origin' = different region/species source.
  final String variantKind;
  /// Human-readable explanation of how this row differs from its parent.
  final String? variantNote;
  /// Pharmacopoeia 【用法与用量】 when available (361 matched base herbs).
  final String? usageText;
  /// Pharmacopoeia 【注意】 when available.
  final String? cautionText;
  /// Whether the source Pharmacopoeia nature line actually listed a toxicity.
  /// false means "无毒" is only our database's encoding for "药典未列毒性",
  /// not an affirmative safety claim.
  final bool? duListed;

  bool get isVariant => variantKind != 'base';
  bool get duUnlisted => duListed == false && duLabels.contains('无毒');
  bool get isProcessedVariant => variantKind == 'processed';
  bool get isOriginVariant => variantKind == 'origin';
  String get variantKindLabel => switch (variantKind) {
        'processed' => '炮制品',
        'origin' => '地域/品种',
        _ => '',
      };

  // The legacy proc_id dimension is superseded by separate herb rows.  Only
  // herb-level rows feed the profile used by search, picker and composer, so
  // old proc-scoped rows in an upgraded database can never bleed into the
  // base herb's displayed 性味 / 功效 again.
  Iterable<TagLink> get ownTags => tags.where((t) => t.procId == null);
  Iterable<LocusLink> get ownLoci => loci.where((l) => l.procId == null);
  Iterable<EffectLink> get ownEffects => effects.where((e) => e.procId == null);
  Iterable<GuidingLink> get ownGuides => guides.where((g) => g.procId == null);

  List<String> labelsInTag(String cat) => uniqueStrings(ownTags.where((t) => t.cat == cat).map((t) => t.label));
  List<TagLink> linksInTag(String cat) => ownTags.where((t) => t.cat == cat).toList();

  List<String> get qiLabels => labelsInTag('qi');
  List<String> get weiLabels => labelsInTag('wei');
  List<String> get duLabels => labelsInTag('du');

  List<String> codesInLocus(String sys) => uniqueStrings(ownLoci.where((l) => l.sys == sys).map((l) => l.code));
  List<LocusLink> linksInLocus(String sys) => ownLoci.where((l) => l.sys == sys).toList();
  List<String> get organs => codesInLocus('jingluo');
  List<String> get sanjiao => codesInLocus('sanjiao');

  List<String> get effectCats => uniqueStrings(ownEffects.map((e) => e.cat));
  List<String> get bingjiLabels => uniqueStrings(bingji.map((b) => b.label));
  List<String> get guideRoleLabels => uniqueStrings(ownGuides.map((g) => g.roleLabel));
  bool get hasGuide => ownGuides.isNotEmpty;

  /// Distinct effects, keeping the highest level when several evidence rows
  /// (e.g. different sources or processed products) exist for the same code.
  List<EffectLink> get distinctEffects {
    final byCode = <String, EffectLink>{};
    for (final e in ownEffects) {
      final old = byCode[e.code];
      if (old == null || e.lv > old.lv) byCode[e.code] = e;
    }
    final list = byCode.values.toList();
    list.sort((a, b) {
      final lv = b.lv.compareTo(a.lv);
      // Keep source order when levels tie (new textbook-derived records are
      // ungraded, so alphabetical order would bury their first-listed actions).
      return lv != 0 ? lv : a.id.compareTo(b.id);
    });
    return list;
  }

  List<BingjiLink> get distinctBingji {
    final byCode = <String, BingjiLink>{};
    for (final b in bingji) {
      final old = byCode[b.code];
      if (old == null || b.lv > old.lv) byCode[b.code] = b;
    }
    final list = byCode.values.toList();
    list.sort((a, b) {
      final lv = b.lv.compareTo(a.lv);
      return lv != 0 ? lv : a.label.compareTo(b.label);
    });
    return list;
  }

  int get totalEffectWeight => distinctEffects.fold(0, (sum, e) => sum + e.lv);

  /// Ranking helper: ungraded (lv = 0) effects count as a low neutral level for
  /// sorting only, so new third-party records can still appear but do not
  /// outrank curated 主用 / 常用 weights wholesale. They are still displayed
  /// as 未分级, never as a curated 主用 / 常用 / 兼用 judgement.
  int get rankingWeight => distinctEffects.fold(0, (sum, e) => sum + (e.lv == 0 ? 1 : e.lv));

  /// Distinct sources cited somewhere in this herb's profile.
  List<SourceRef> get refsUsed {
    final byId = <int, SourceRef>{};
    void add(int? id, String? title, {String? author, String? era, String? note}) {
      if (id == null || title == null) return;
      byId.putIfAbsent(id, () => SourceRef(id: id, title: title, author: author, era: era, note: note));
    }

    for (final t in ownTags) {
      add(t.refId, t.refTitle);
    }
    for (final l in ownLoci) {
      add(l.refId, l.refTitle);
    }
    for (final e in ownEffects) {
      add(e.refId, e.refTitle);
    }
    for (final g in ownGuides) {
      add(g.refId, g.refTitle);
    }
    for (final r in relations) {
      add(r.refId, r.refTitle);
    }
    final list = byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    return list;
  }
}

/// All conditions in the same group are OR-ed (unless the group is marked
/// "require all"). Different groups are AND-ed. That mirrors the conversation's
/// EXISTS-per-condition rule and avoids JOIN row multiplication.
class HerbFilter {
  HerbFilter({
    this.query = '',
    Set<String>? effectCats,
    Set<String>? effectCodes,
    Map<String, Set<String>>? loci,
    Set<String>? locusAll,
    Map<String, Set<String>>? tags,
    Set<String>? bingjiCodes,
    Set<String>? guideRoles,
    Set<String>? guideTargets,
    Set<String>? guideDirs,
    this.includeDirectionalGuides = true,
    this.sortKey = 'smart',
  })  : effectCats = effectCats ?? <String>{},
        effectCodes = effectCodes ?? <String>{},
        loci = loci ?? <String, Set<String>>{},
        locusAll = locusAll ?? <String>{},
        tags = tags ?? <String, Set<String>>{},
        bingjiCodes = bingjiCodes ?? <String>{},
        guideRoles = guideRoles ?? <String>{},
        guideTargets = guideTargets ?? <String>{},
        guideDirs = guideDirs ?? <String>{};

  String query;
  final Set<String> effectCats;
  final Set<String> effectCodes;
  final Map<String, Set<String>> loci;
  final Set<String> locusAll;
  final Map<String, Set<String>> tags;
  final Set<String> bingjiCodes;
  final Set<String> guideRoles;
  final Set<String> guideTargets;
  final Set<String> guideDirs;
  bool includeDirectionalGuides;
  String sortKey;

  HerbFilter copy() {
    return HerbFilter(
      query: query,
      effectCats: {...effectCats},
      effectCodes: {...effectCodes},
      loci: {for (final e in loci.entries) e.key: {...e.value}},
      locusAll: {...locusAll},
      tags: {for (final e in tags.entries) e.key: {...e.value}},
      bingjiCodes: {...bingjiCodes},
      guideRoles: {...guideRoles},
      guideTargets: {...guideTargets},
      guideDirs: {...guideDirs},
      includeDirectionalGuides: includeDirectionalGuides,
      sortKey: sortKey,
    );
  }

  bool get hasAnyCondition =>
      query.trim().isNotEmpty ||
      effectCats.isNotEmpty ||
      effectCodes.isNotEmpty ||
      loci.values.any((s) => s.isNotEmpty) ||
      tags.values.any((s) => s.isNotEmpty) ||
      bingjiCodes.isNotEmpty ||
      guideRoles.isNotEmpty ||
      guideTargets.isNotEmpty ||
      guideDirs.isNotEmpty;

  int get activeConditionCount {
    int n = query.trim().isEmpty ? 0 : 1;
    n += effectCats.length + effectCodes.length;
    for (final s in loci.values) {
      n += s.length;
    }
    for (final s in tags.values) {
      n += s.length;
    }
    n += bingjiCodes.length + guideRoles.length + guideTargets.length + guideDirs.length;
    return n;
  }

  void clear() {
    query = '';
    effectCats.clear();
    effectCodes.clear();
    loci.clear();
    locusAll.clear();
    tags.clear();
    bingjiCodes.clear();
    guideRoles.clear();
    guideTargets.clear();
    guideDirs.clear();
    includeDirectionalGuides = true;
    sortKey = 'smart';
  }

  void toggleEffectCat(String cat, Iterable<DictEntry> allEffects) {
    if (effectCats.contains(cat)) {
      effectCats.remove(cat);
      return;
    }
    effectCats.add(cat);
    final inCat = allEffects.where((e) => e.cat == cat).map((e) => e.code).toSet();
    effectCodes.removeAll(inCat);
  }

  void toggleEffectCode(String code, String cat) {
    if (effectCodes.contains(code)) {
      effectCodes.remove(code);
    } else {
      effectCats.remove(cat);
      effectCodes.add(code);
    }
  }

  bool isEffectCatActive(String cat, Iterable<DictEntry> allEffects) {
    return effectCats.contains(cat) ||
        effectCodes.any((code) => allEffects.any((e) => e.code == code && e.cat == cat));
  }

  void toggleLocus(String sys, String code) {
    final set = loci.putIfAbsent(sys, () => <String>{});
    if (!set.add(code)) set.remove(code);
    if (set.length < 2) locusAll.remove(sys);
  }

  void toggleLocusAll(String sys) {
    if ((loci[sys]?.length ?? 0) < 2) return;
    if (!locusAll.add(sys)) locusAll.remove(sys);
  }

  void toggleTag(String cat, String code) {
    final set = tags.putIfAbsent(cat, () => <String>{});
    if (!set.add(code)) set.remove(code);
  }

  void toggleBingji(String code) {
    if (!bingjiCodes.add(code)) bingjiCodes.remove(code);
  }

  void toggleGuideRole(String role) {
    if (!guideRoles.add(role)) guideRoles.remove(role);
  }

  void toggleGuideTarget(String target) {
    if (!guideTargets.add(target)) guideTargets.remove(target);
  }

  void toggleGuideDir(String dir) {
    if (!guideDirs.add(dir)) guideDirs.remove(dir);
  }
}

class DashboardStats {
  const DashboardStats({
    required this.herbs,
    this.variants = 0,
    required this.effectTerms,
    required this.effectLinks,
    required this.propertyLinks,
    required this.bingjiTerms,
    required this.references,
    required this.guides,
  });

  final int herbs;
  /// Number of processed/origin rows that are separately selectable variant herbs.
  final int variants;
  final int effectTerms;
  final int effectLinks;
  final int propertyLinks;
  final int bingjiTerms;
  final int references;
  final int guides;
}

class CompatMatches {
  const CompatMatches({required this.items, required this.excludedByContraindication});

  final List<HerbData> items;
  final List<String> excludedByContraindication;
}

const Map<String, String> kFormulaRoles = {
  'jun': '君',
  'chen': '臣',
  'zuo': '佐',
  'shi': '使',
  'add': '加减',
};

const Map<String, String> kFormulaDerivationLabels = {
  'add': '加味派生',
  'remove': '减味派生',
  'modify': '加减化裁',
  'merge': '合方',
  'derive': '渊源化裁',
  'modern': '现代改制',
  'same': '同组成',
};

/// Explicit, source-backed derivation edge between two built-in formulas.
/// `parentId` is the source/base formula and `childId` is the derived one.
class FormulaDerivation {
  const FormulaDerivation({
    required this.id,
    required this.parentId,
    required this.childId,
    required this.relation,
    required this.parentName,
    required this.childName,
    this.note,
    this.source,
  });

  final int id;
  final int parentId;
  final int childId;
  final String relation;
  final String parentName;
  final String childName;
  final String? note;
  final String? source;

  String get relationLabel => kFormulaDerivationLabels[relation] ?? relation;
}

class FormulaItemData {
  const FormulaItemData({
    required this.id,
    required this.formulaId,
    required this.herbId,
    required this.herbName,
    required this.role,
    required this.doseText,
    required this.sortOrder,
    required this.note,
  });

  final int id;
  final int formulaId;
  final int? herbId;
  final String herbName;
  final String role;
  final String? doseText;
  final int sortOrder;
  final String? note;
}

class FormulaData {
  const FormulaData({
    required this.id,
    required this.name,
    required this.alias,
    required this.source,
    required this.category,
    required this.functionText,
    required this.indicationText,
    required this.usageText,
    required this.analysisText,
    required this.modificationText,
    required this.cautionText,
    required this.mnemonic,
    required this.isBuiltin,
    required this.items,
  });

  final int id;
  final String name;
  final String? alias;
  final String? source;
  final String? category;
  final String? functionText;
  final String? indicationText;
  final String? usageText;
  final String? analysisText;
  final String? modificationText;
  final String? cautionText;
  final String? mnemonic;
  final bool isBuiltin;
  final List<FormulaItemData> items;

  /// Custom formulas saved from a base formula keep `底方：方名` in alias.
  /// This is the declared base name; composition-only recognition is separate.
  String? get declaredBaseName {
    final a = alias?.trim();
    if (a == null || !a.startsWith('底方：')) return null;
    final name = a.substring(3).trim();
    return name.isEmpty ? null : name;
  }
}

class FormulaItemInput {
  const FormulaItemInput({
    required this.herbId,
    required this.herbName,
    required this.role,
    required this.doseText,
    required this.sortOrder,
    this.note,
  });

  final int? herbId;
  final String herbName;
  final String role;
  final String? doseText;
  final int sortOrder;
  final String? note;
}

class FormulaInput {
  const FormulaInput({
    required this.name,
    this.alias,
    this.source,
    this.category,
    this.functionText,
    this.indicationText,
    this.usageText,
    this.analysisText,
    this.modificationText,
    this.cautionText,
    this.mnemonic,
    required this.items,
  });

  final String name;
  final String? alias;
  final String? source;
  final String? category;
  final String? functionText;
  final String? indicationText;
  final String? usageText;
  final String? analysisText;
  final String? modificationText;
  final String? cautionText;
  final String? mnemonic;
  final List<FormulaItemInput> items;
}

class FormulaDraftItem {
  FormulaDraftItem({
    required this.herbId,
    required this.herbName,
    required this.role,
    required this.doseText,
    required this.note,
  });

  int? herbId;
  String herbName;
  String role;
  String doseText;
  String note;
}

/// In-memory 配药台 composition. It survives page switches via
/// [AppState.formulaDraft]; only an explicit save persists it to SQLite.
class FormulaDraft {
  FormulaDraft({
    required this.name,
    required this.base,
    required this.savedFormulaId,
    required this.items,
  });

  String name;
  FormulaData? base;
  int? savedFormulaId;
  List<FormulaDraftItem> items;

  factory FormulaDraft.empty() => FormulaDraft(name: '我的自拟方', base: null, savedFormulaId: null, items: []);

  factory FormulaDraft.fromFormula(FormulaData formula, {required bool editing}) {
    return FormulaDraft(
      name: editing ? formula.name : '${formula.name}（加减）',
      base: formula,
      savedFormulaId: editing && !formula.isBuiltin ? formula.id : null,
      items: [
        for (final item in formula.items)
          FormulaDraftItem(
            herbId: item.herbId,
            herbName: item.herbName,
            role: item.role,
            doseText: item.doseText ?? '',
            note: item.note ?? '',
          ),
      ],
    );
  }

  FormulaInput toInput() {
    return FormulaInput(
      name: name.trim(),
      alias: base == null ? null : (base!.isBuiltin ? '底方：${base!.name}' : base!.alias),
      source: base?.source,
      category: base?.category,
      items: [
        for (var i = 0; i < items.length; i++)
          FormulaItemInput(
            herbId: items[i].herbId,
            herbName: items[i].herbName,
            role: items[i].role,
            doseText: cleanNullable(items[i].doseText),
            sortOrder: i,
            note: cleanNullable(items[i].note),
          ),
      ],
    );
  }
}

class HerbBasicInput {
  const HerbBasicInput({
    required this.nameCn,
    this.latin,
    this.family,
    this.part,
    this.aliases = const [],
    this.isGuide,
    this.effectRaw,
    this.indicationRaw,
    this.parentId,
    this.variantKind = 'base',
    this.variantNote,
  });

  final String nameCn;
  final String? latin;
  final String? family;
  final String? part;
  final List<String> aliases;
  final int? isGuide;
  final String? effectRaw;
  final String? indicationRaw;
  final int? parentId;
  final String variantKind;
  final String? variantNote;
}

String? cleanNullable(String? value) {
  final v = value?.trim();
  return (v == null || v.isEmpty) ? null : v;
}
