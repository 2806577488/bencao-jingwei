import 'models.dart';

/// How the system arrived at the suggested 反佐 direction for a principal herb.
enum CompatAutoKind {
  /// Principal is cold/cool → look for warm/hot (prefer warm + dry) herbs.
  coldMain,

  /// Principal is warm/hot → look for cold/cool herbs.
  warmMain,

  /// Neutral (or mixed / unrecorded) nature → no thermal opposite can be
  /// inferred. The UI must say so instead of pretending a direction is deducted.
  neutral,
}

class AutoCompatSuggestion {
  const AutoCompatSuggestion({
    required this.kind,
    required this.primaryPresetKey,
    required this.tryPresetKeys,
    required this.oppositeInferred,
  });

  final CompatAutoKind kind;
  final String primaryPresetKey;

  /// Ordered directions the UI may try in auto mode. The first direction that
  /// yields at least one same-meridian candidate wins. Currently only cold
  /// principals have a fallback: 温燥 → 温热 (relax the "dry" requirement).
  final List<String> tryPresetKeys;
  final bool oppositeInferred;
}

/// Derives the default anti-assistant direction from the principal's 四气.
///
/// This is deliberately a small, explainable rule — not a clinical inference:
///   cold/cool principal  → 温燥 first, then 温热 if no same-meridian result
///   warm/hot principal   → 寒凉
///   neutral/mixed/empty  → no thermal opposite; warm-dry is only a reference
AutoCompatSuggestion autoCompatSuggestion(HerbData principal) {
  final qi = principal.qiLabels.toSet();
  final cold = qi.contains('寒') || qi.contains('凉');
  final warm = qi.contains('温') || qi.contains('热');
  if (cold && !warm) {
    return const AutoCompatSuggestion(
      kind: CompatAutoKind.coldMain,
      primaryPresetKey: 'warm_dry',
      tryPresetKeys: ['warm_dry', 'warm'],
      oppositeInferred: true,
    );
  }
  if (warm && !cold) {
    return const AutoCompatSuggestion(
      kind: CompatAutoKind.warmMain,
      primaryPresetKey: 'cold',
      tryPresetKeys: ['cold'],
      oppositeInferred: true,
    );
  }
  return const AutoCompatSuggestion(
    kind: CompatAutoKind.neutral,
    primaryPresetKey: 'warm_dry',
    tryPresetKeys: ['warm_dry'],
    oppositeInferred: false,
  );
}

/// Shared meridians between principal and candidate, restricted to the organs
/// currently selected for the "intersection must be non-empty" rule.
List<String> sharedTargetMeridians(HerbData principal, HerbData candidate, Set<String> targetOrgans) {
  final candidateOrgans = candidate.organs.toSet();
  return [
    for (final organ in principal.organs)
      if (targetOrgans.contains(organ) && candidateOrgans.contains(organ)) organ,
  ];
}

/// Mechanical relevance for a 反佐 reference list:
/// more shared meridians first, then higher total effect weight.
/// This is retrieval relevance, not a clinical ranking or dosage advice.
int compatFitScore(HerbData principal, HerbData candidate, Set<String> targetOrgans) {
  return sharedTargetMeridians(principal, candidate, targetOrgans).length * 100 + candidate.rankingWeight;
}

List<HerbData> rankCompatReferences(HerbData principal, Iterable<HerbData> candidates, Set<String> targetOrgans) {
  final list = candidates.toList();
  list.sort((a, b) {
    final score = compatFitScore(principal, b, targetOrgans).compareTo(compatFitScore(principal, a, targetOrgans));
    return score != 0 ? score : a.id.compareTo(b.id);
  });
  return list;
}
