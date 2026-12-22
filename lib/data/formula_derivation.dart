/// 方剂组成/派生关系的纯 Dart 识别引擎。
///
/// 本文件不依赖 Flutter、SQLite 或任何 I/O，可直接用于读方页、自拟方页
/// 和单元测试。
///
/// ## 输入约定
/// 调用方负责把每味药归入一个“基原组正名”：例如 炙甘草/甘草 → 甘草，
/// 法半夏/半夏 → 半夏，川牛膝/牛膝 → 牛膝。只有 [FormulaStructure.normalizedHerbs]
/// 参与组成比较；[FormulaStructure.displayByNormalized] 只决定展示给用户的
/// 药名写法。正名相同而展示名不同，会被视为同组内的炮制规格/药名差异。
///
/// ## 方向约定（重要）
/// * [FormulaDerivationMatch.otherIsBase] 为 `true` 时：以 `other` 为底方，
///   当前方 `subject` 为派生方；为 `false` 时：以当前方为底，`other` 为派生方。
/// * [FormulaDerivationMatch.added] 与 [FormulaDerivationMatch.removed] 始终表示
///   “从底方到派生方”的变更：`added = 派生方 - 底方`，
///   `removed = 底方 - 派生方`，元素均为基原组正名。
/// * 真子集/真超集关系里，`other` 永远是底方（`otherIsBase == true`）：
///   当前方比 `other` 多药 → 加味；当前方比 `other` 少药 → 减味。也就是
///   “当前方是以 `other` 为底派生出来的那一方”。例如：
///   - `recognizeFormulaDerivations(subject: 六君子汤, corpus: [四君子汤])`
///     报告六君子汤为四君子汤加味；
///   - `recognizeFormulaDerivations(subject: 四君子汤, corpus: [六君子汤])`
///     报告四君子汤为六君子汤减味。
/// * 加减化裁没有天然方向：默认取药味较少的一方为底；两方药味数相同时，
///   取 `formulaId` 较小的一方为底。结果与 corpus 中排列顺序无关。
/// * 同组成没有方向，`otherIsBase` 固定为 `false`，`added`/`removed` 为空。
///
/// ## 语义边界
/// 识别结果只描述药味组成上的结构关系，不等于对历史文献源流、方剂出处、
/// 临床等效或可替换性的考证。界面展示时请保留这一语义边界。
library;

/// 方剂之间药味组成关系的类型。
enum FormulaMatchKind {
  /// 双方基原组正名集合完全相等。展示名可能相同，也可能只是炮制规格不同。
  sameComposition('同组成'),

  /// 当前方为加味方：当前方 = 他方 + [FormulaDerivationMatch.added]，
  /// 他方为底（`otherIsBase == true`）。
  addHerbs('加味'),

  /// 当前方为减味方：当前方 = 他方 - [FormulaDerivationMatch.removed]，
  /// 他方为底（`otherIsBase == true`）。
  removeHerbs('减味'),

  /// 双方各有独有药，且共享药味达到默认阈值。底方按药味数（相同则按
  /// `formulaId`）选定，变更按“底方 → 派生方”记录。
  modified('加减化裁');

  const FormulaMatchKind(this.label);

  /// 可直接展示的中文标签。
  final String label;
}

/// 默认最小共享药味数（正名组数）。
///
/// 加味、减味、加减化裁都要求至少共享 3 个基原组，避免两味小方偶然相交
/// 就报出关系。
const int kFormulaDerivationMinSharedHerbs = 3;

/// 默认最小 Jaccard 相似度：`|A ∩ B| / |A ∪ B|`。
const double kFormulaDerivationMinJaccard = 0.5;

/// 加减化裁时，交集至少占较小一方药味数的默认比例。
const double kFormulaDerivationMinOverlapRatio = 0.8;

const double _epsilon = 1e-9;
const String _noChangesText = '组成相同';

/// 一首方剂用于组成比较的结构快照。
///
/// [normalizedHerbs] 与 [displayByNormalized] 会在构造时被防御性复制为不可变
/// 集合/映射，外部之后修改传入的集合不会影响本对象。
class FormulaStructure {
  FormulaStructure({
    required this.formulaId,
    required this.name,
    required Set<String> normalizedHerbs,
    Map<String, String> displayByNormalized = const {},
  }) : normalizedHerbs = Set<String>.unmodifiable(normalizedHerbs),
       displayByNormalized = Map<String, String>.unmodifiable(
         displayByNormalized,
       );

  /// 方剂主键，用于跳过自身比较及加减化裁同味数时的确定性定底。
  final int formulaId;

  /// 方剂名。
  final String name;

  /// 调用方归一后的“药材基原组正名”集合，例如 `{人参, 白术, 茯苓, 甘草}`。
  final Set<String> normalizedHerbs;

  /// 正名 → 该方中实际展示的药名，例如 `甘草 → 炙甘草`、`半夏 → 法半夏`。
  ///
  /// 展示名按此映射的迭代顺序输出（建议调用方按方中药味顺序构造）；
  /// 未提供的正名会回退为正名本身。
  final Map<String, String> displayByNormalized;
}

/// 一条方剂组成关系命中，用于“当前方 subject”的读方/化裁展示。
class FormulaDerivationMatch {
  FormulaDerivationMatch({
    required this.otherId,
    required this.otherName,
    required this.kind,
    required this.otherIsBase,
    required Set<String> added,
    required Set<String> removed,
    required this.similarity,
    required this.summary,
  }) : added = Set<String>.unmodifiable(added),
       removed = Set<String>.unmodifiable(removed);

  /// 关系另一方（corpus 中的方剂）的主键。
  final int otherId;

  /// 关系另一方的方名。
  final String otherName;

  /// 结构关系类型。
  final FormulaMatchKind kind;

  /// `true`：以 `other` 为底、当前方 `subject` 派生；
  /// `false`：以当前方为底、`other` 派生。
  final bool otherIsBase;

  /// 从底方到派生方新增的基原组正名集合。
  final Set<String> added;

  /// 从底方到派生方减去的基原组正名集合。
  final Set<String> removed;

  /// 正名集合的 Jaccard 相似度；同组成恒为 1.0。
  final double similarity;

  /// 面向当前方的中文摘要（包含方向与变更药味展示名）。
  final String summary;

  @override
  String toString() {
    return 'FormulaDerivationMatch(otherId: $otherId, otherName: $otherName, '
        'kind: ${kind.name}, otherIsBase: $otherIsBase, added: $added, '
        'removed: $removed, similarity: $similarity, summary: $summary)';
  }
}

/// 返回从 [base] 变到 [derived] 的中文变更摘要。
///
/// 输出顺序固定为：`加 …；减 …；炮制规格变化：…`。仅输出实际发生的部分；
/// 三者都没有时返回“组成相同”。新增药名取 [derived] 的展示名，减去药名取
/// [base] 的展示名，炮制规格变化按 `底方药名→派生方药名` 输出。同一方内
/// 的药味顺序按对应方 [FormulaStructure.displayByNormalized] 的迭代顺序，
/// 未提供展示名的药味在末尾按正名排序。
///
/// 示例：
/// * 四君子汤 → 六君子汤：`加陈皮、法半夏`
/// * 二陈汤 → 温胆汤：`加竹茹、枳实、大枣；减乌梅`
/// * 生甘草方 → 炙甘草方：`炮制规格变化：甘草→炙甘草`
String describeFormulaChanges(FormulaStructure base, FormulaStructure derived) {
  final addedKeys = derived.normalizedHerbs.difference(base.normalizedHerbs);
  final removedKeys = base.normalizedHerbs.difference(derived.normalizedHerbs);
  final addedNames = <String>[
    for (final key in _orderedKeys(derived, addedKeys))
      _displayName(derived, key),
  ];
  final removedNames = <String>[
    for (final key in _orderedKeys(base, removedKeys)) _displayName(base, key),
  ];
  final processing = _processingChanges(base, derived);

  final parts = <String>[];
  if (addedNames.isNotEmpty) {
    parts.add('加${addedNames.join('、')}');
  }
  if (removedNames.isNotEmpty) {
    parts.add('减${removedNames.join('、')}');
  }
  if (processing.isNotEmpty) {
    parts.add(
      '炮制规格变化：${processing.map((change) => '${change.from}→${change.to}').join('、')}',
    );
  }
  return parts.isEmpty ? _noChangesText : parts.join('；');
}

/// 识别 [subject] 与 [corpus] 中其他方剂的组成/派生关系。
///
/// 与 corpus 中除相同 [FormulaStructure.formulaId] 外的每一方比较：
///
/// 1. **同组成**：正名集合完全相等（非空）→ [FormulaMatchKind.sameComposition]，
///    不设相似度门槛；展示名不同时摘要会列出炮制规格变化。
/// 2. **加味**：`other` 是 `subject` 的真子集（`subject` 比 `other` 多药）→
///    [FormulaMatchKind.addHerbs]，`otherIsBase = true`，`added = subject - other`。
/// 3. **减味**：`other` 是 `subject` 的真超集（`subject` 比 `other` 少药）→
///    [FormulaMatchKind.removeHerbs]，`otherIsBase = true`，`removed = other - subject`。
/// 4. **加减化裁**：双方各有独有药但重叠足够 → [FormulaMatchKind.modified]。
///    默认取药味较少的一方为底；药味数相等时取 `formulaId` 较小的一方为底，
///    另一方的变更按“底方 → 派生方”记录。
///
/// 第 2–4 类都必须同时满足：
/// * 共享正名至少 [minSharedHerbs] 个（默认 3）；
/// * Jaccard 相似度 `|A ∩ B| / |A ∪ B|` 至少 [minJaccard]（默认 0.5）。
/// 第 4 类还要求 `|A ∩ B| / min(|A|, |B|)` 至少 [minOverlapRatio]（默认 0.8），
/// 以过滤“四味方共享三味、互换一味”这类高度相似却不足以视为化裁的噪声。
/// 任一方的正名集合为空时不产生任何关系。
///
/// [similarity] 为 Jaccard 相似度（同组成为 1.0）。结果按 [similarity] 降序；
/// 同分时保持 corpus 中的先后顺序，排序不依赖 `List.sort` 的稳定性。
/// [limit] 为返回条数上限，`<= 0` 时返回空列表。
List<FormulaDerivationMatch> recognizeFormulaDerivations({
  required FormulaStructure subject,
  required List<FormulaStructure> corpus,
  int limit = 8,
  int minSharedHerbs = kFormulaDerivationMinSharedHerbs,
  double minJaccard = kFormulaDerivationMinJaccard,
  double minOverlapRatio = kFormulaDerivationMinOverlapRatio,
}) {
  if (limit <= 0) return const <FormulaDerivationMatch>[];
  final subjectHerbs = subject.normalizedHerbs;
  if (subjectHerbs.isEmpty) return const <FormulaDerivationMatch>[];

  final subjectCount = subjectHerbs.length;
  final matches = <({int corpusIndex, FormulaDerivationMatch match})>[];

  for (var index = 0; index < corpus.length; index++) {
    final other = corpus[index];
    if (other.formulaId == subject.formulaId) continue;
    final otherHerbs = other.normalizedHerbs;
    if (otherHerbs.isEmpty) continue;

    final otherCount = otherHerbs.length;
    final sharedCount = subjectHerbs.intersection(otherHerbs).length;
    final unionCount = subjectCount + otherCount - sharedCount;
    final similarity = sharedCount / unionCount;

    // 1) 同组成：正名集合相等。即使基原组一个不差，只要展示名不同，
    //    也归入炮制规格差异，而不是加味/减味。
    if (sharedCount == subjectCount && subjectCount == otherCount) {
      final changes = describeFormulaChanges(subject, other);
      matches.add((
        corpusIndex: index,
        match: FormulaDerivationMatch(
          otherId: other.formulaId,
          otherName: other.name,
          kind: FormulaMatchKind.sameComposition,
          otherIsBase: false,
          added: const <String>{},
          removed: const <String>{},
          similarity: 1.0,
          summary: changes == _noChangesText
              ? '同组成（药味及炮制规格一致）'
              : '同组成，$changes',
        ),
      ));
      continue;
    }

    // 以下都是非同组成的结构关系，先过共享药味数与 Jaccard 阈值。
    if (sharedCount < minSharedHerbs) continue;
    if (similarity + _epsilon < minJaccard) continue;

    final otherIsSubset = sharedCount == otherCount;
    final subjectIsSubset = sharedCount == subjectCount;

    if (otherIsSubset) {
      // other 是真子集（subject 比 other 多药）：other 为底，subject 为加味方。
      matches.add((
        corpusIndex: index,
        match: FormulaDerivationMatch(
          otherId: other.formulaId,
          otherName: other.name,
          kind: FormulaMatchKind.addHerbs,
          otherIsBase: true,
          added: subjectHerbs.difference(otherHerbs),
          removed: const <String>{},
          similarity: similarity,
          summary:
              '本方即${other.name}${describeFormulaChanges(other, subject)}（加味）',
        ),
      ));
      continue;
    }

    if (subjectIsSubset) {
      // other 是真超集（subject 比 other 少药）：other 为底，subject 为减味方。
      matches.add((
        corpusIndex: index,
        match: FormulaDerivationMatch(
          otherId: other.formulaId,
          otherName: other.name,
          kind: FormulaMatchKind.removeHerbs,
          otherIsBase: true,
          added: const <String>{},
          removed: otherHerbs.difference(subjectHerbs),
          similarity: similarity,
          summary:
              '本方即${other.name}${describeFormulaChanges(other, subject)}（减味）',
        ),
      ));
      continue;
    }

    // 4) 非包含：双方各有独有药，再要求交集占较小一方的足够比例。
    final smallerCount = subjectCount < otherCount ? subjectCount : otherCount;
    if (sharedCount / smallerCount + _epsilon < minOverlapRatio) continue;

    // 底方选择与比较顺序无关：药味少者为底；同味数时 formulaId 小者为底。
    // formulaId 相等的情况已在循环开头跳过，所以这里可以安全地用 `<`。
    final subjectIsBase = subjectCount != otherCount
        ? subjectCount < otherCount
        : subject.formulaId < other.formulaId;
    final base = subjectIsBase ? subject : other;
    final derived = subjectIsBase ? other : subject;
    final changes = describeFormulaChanges(base, derived);
    final otherIsBase = !subjectIsBase;
    matches.add((
      corpusIndex: index,
      match: FormulaDerivationMatch(
        otherId: other.formulaId,
        otherName: other.name,
        kind: FormulaMatchKind.modified,
        otherIsBase: otherIsBase,
        added: derived.normalizedHerbs.difference(base.normalizedHerbs),
        removed: base.normalizedHerbs.difference(derived.normalizedHerbs),
        similarity: similarity,
        summary: otherIsBase
            ? '本方以${other.name}为底加减化裁：$changes'
            : '本方加减化裁为${other.name}：$changes',
      ),
    ));
  }

  // 显式携带 corpus 下标做次级键：同分时必然保持 corpus 顺序，
  // 不依赖具体 Dart 运行时 List.sort 的稳定性实现。
  matches.sort((a, b) {
    final bySimilarity = b.match.similarity.compareTo(a.match.similarity);
    if (bySimilarity != 0) return bySimilarity;
    return a.corpusIndex.compareTo(b.corpusIndex);
  });

  final count = limit < matches.length ? limit : matches.length;
  return <FormulaDerivationMatch>[
    for (var i = 0; i < count; i++) matches[i].match,
  ];
}

String _displayName(FormulaStructure structure, String normalized) {
  final value = structure.displayByNormalized[normalized]?.trim();
  return (value == null || value.isEmpty) ? normalized : value;
}

/// 按展示映射的迭代顺序列出 [keys] 中的正名；映射里没有的正名排在末尾并
/// 按正名排序，保证同一输入下输出顺序确定。
List<String> _orderedKeys(FormulaStructure structure, Set<String> keys) {
  if (keys.isEmpty) return const <String>[];
  final ordered = <String>[];
  final seen = <String>{};
  for (final key in structure.displayByNormalized.keys) {
    if (keys.contains(key) && seen.add(key)) {
      ordered.add(key);
    }
  }
  final rest = keys.where((key) => !seen.contains(key)).toList()..sort();
  ordered.addAll(rest);
  return ordered;
}

List<_ProcessingChange> _processingChanges(
  FormulaStructure base,
  FormulaStructure derived,
) {
  final shared = base.normalizedHerbs.intersection(derived.normalizedHerbs);
  if (shared.isEmpty) return const <_ProcessingChange>[];
  final changes = <_ProcessingChange>[];
  for (final normalized in _orderedKeys(base, shared)) {
    final from = _displayName(base, normalized);
    final to = _displayName(derived, normalized);
    if (from != to) {
      changes.add(_ProcessingChange(from, to));
    }
  }
  return changes;
}

class _ProcessingChange {
  const _ProcessingChange(this.from, this.to);

  final String from;
  final String to;
}
