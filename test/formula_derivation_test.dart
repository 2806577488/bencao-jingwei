import 'package:bencao_jingwei/data/formula_derivation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// 测试用构造器：normalizedHerbs 决定正名组，displayNames 覆盖本方的展示药名。
  FormulaStructure formula(
    int id,
    String name,
    List<String> normalizedHerbs, {
    Map<String, String> displayNames = const {},
  }) {
    return FormulaStructure(
      formulaId: id,
      name: name,
      normalizedHerbs: normalizedHerbs.toSet(),
      displayByNormalized: <String, String>{
        for (final herb in normalizedHerbs) herb: displayNames[herb] ?? herb,
      },
    );
  }

  final sijunzi = formula(8, '四君子汤', ['人参', '白术', '茯苓', '甘草']);
  final liujunzi = formula(
    9,
    '六君子汤',
    ['人参', '白术', '茯苓', '甘草', '陈皮', '半夏'],
    displayNames: {'半夏': '法半夏'},
  );

  group('加味与减味方向', () {
    test('四君子汤→六君子汤：六君子为四君子加陈皮、法半夏（加味）', () {
      final matches = recognizeFormulaDerivations(
        subject: liujunzi,
        corpus: [sijunzi],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, sijunzi.formulaId);
      expect(match.otherName, '四君子汤');
      expect(match.kind, FormulaMatchKind.addHerbs);
      expect(match.otherIsBase, isTrue, reason: '四君子汤为底，六君子汤为加味派生方');
      expect(match.added, {'陈皮', '半夏'});
      expect(match.removed, isEmpty);
      expect(match.similarity, closeTo(4 / 6, 1e-12));
      expect(match.summary, '本方即四君子汤加陈皮、法半夏（加味）');
      expect(describeFormulaChanges(sijunzi, liujunzi), '加陈皮、法半夏');
    });

    test('六君子汤→四君子汤：四君子为六君子减陈皮、法半夏（减味）', () {
      final matches = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [liujunzi],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, liujunzi.formulaId);
      expect(match.otherName, '六君子汤');
      expect(match.kind, FormulaMatchKind.removeHerbs);
      expect(match.otherIsBase, isTrue, reason: '六君子汤为底，四君子汤为减味派生方');
      expect(match.added, isEmpty);
      expect(match.removed, {'陈皮', '半夏'});
      expect(match.similarity, closeTo(4 / 6, 1e-12));
      expect(match.summary, '本方即六君子汤减陈皮、法半夏（减味）');
      expect(describeFormulaChanges(liujunzi, sijunzi), '减陈皮、法半夏');
    });

    test('桂枝汤→桂枝加葛根汤：单加葛根，方向以桂枝汤为底', () {
      final guizhi = formula(2, '桂枝汤', ['桂枝', '白芍', '生姜', '大枣', '甘草']);
      final guizhiPlus = formula(29, '桂枝加葛根汤', [
        '桂枝',
        '白芍',
        '生姜',
        '大枣',
        '甘草',
        '葛根',
      ]);
      final matches = recognizeFormulaDerivations(
        subject: guizhiPlus,
        corpus: [guizhi],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, guizhi.formulaId);
      expect(match.kind, FormulaMatchKind.addHerbs);
      expect(match.otherIsBase, isTrue);
      expect(match.added, {'葛根'});
      expect(match.removed, isEmpty);
      expect(match.similarity, closeTo(5 / 6, 1e-12));
      expect(match.summary, '本方即桂枝汤加葛根（加味）');
      expect(describeFormulaChanges(guizhi, guizhiPlus), '加葛根');
    });
  });

  group('加减化裁', () {
    final erchen = formula(10, '二陈汤', ['半夏', '陈皮', '茯苓', '生姜', '乌梅', '甘草']);
    final wendan = formula(28, '温胆汤', [
      '半夏',
      '竹茹',
      '枳实',
      '陈皮',
      '茯苓',
      '生姜',
      '大枣',
      '甘草',
    ]);

    test('二陈汤→温胆汤：有加有减，以药味较少的二陈汤为底', () {
      final matches = recognizeFormulaDerivations(
        subject: erchen,
        corpus: [wendan],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, wendan.formulaId);
      expect(match.kind, FormulaMatchKind.modified);
      expect(match.otherIsBase, isFalse, reason: '当前方二陈汤为底，温胆汤为加减化裁派生方');
      expect(match.added, {'竹茹', '枳实', '大枣'});
      expect(match.removed, {'乌梅'});
      expect(match.similarity, closeTo(5 / 9, 1e-12));
      expect(match.summary, '本方加减化裁为温胆汤：加竹茹、枳实、大枣；减乌梅');
      expect(describeFormulaChanges(erchen, wendan), '加竹茹、枳实、大枣；减乌梅');
    });

    test('反向识别：温胆汤以二陈汤为底，added/removed 仍按底方→派生方记录', () {
      final matches = recognizeFormulaDerivations(
        subject: wendan,
        corpus: [erchen],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, erchen.formulaId);
      expect(match.kind, FormulaMatchKind.modified);
      expect(match.otherIsBase, isTrue);
      expect(match.added, {'竹茹', '枳实', '大枣'});
      expect(match.removed, {'乌梅'});
      expect(match.similarity, closeTo(5 / 9, 1e-12));
      expect(match.summary, '本方以二陈汤为底加减化裁：加竹茹、枳实、大枣；减乌梅');
    });
  });

  group('高度相似但非包含关系', () {
    final a = formula(20, '二陈加减方甲', ['半夏', '橘红', '茯苓', '甘草', '生姜']);
    final b = formula(21, '二陈加减方乙', ['半夏', '橘红', '茯苓', '甘草', '竹茹']);

    test('共享 4/5、各有一味独有：识别为加减化裁，而非加味/减味', () {
      final matches = recognizeFormulaDerivations(subject: a, corpus: [b]);
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, b.formulaId);
      expect(match.kind, FormulaMatchKind.modified);
      expect(match.added, {'竹茹'});
      expect(match.removed, {'生姜'});
      expect(match.similarity, closeTo(4 / 6, 1e-12));
    });

    test('同药味数且各有独有药：以 formulaId 较小方为底，交换比较顺序不改变方向', () {
      // a(20) 与 b(21) 同为 5 味：a 的 id 更小，故 a 恒为底、b 恒为派生方。
      final forward = recognizeFormulaDerivations(
        subject: a,
        corpus: [b],
      ).single;
      expect(forward.kind, FormulaMatchKind.modified);
      expect(forward.otherIsBase, isFalse);
      expect(forward.added, {'竹茹'});
      expect(forward.removed, {'生姜'});
      expect(forward.summary, '本方加减化裁为二陈加减方乙：加竹茹；减生姜');
      expect(describeFormulaChanges(a, b), '加竹茹；减生姜');

      final backward = recognizeFormulaDerivations(
        subject: b,
        corpus: [a],
      ).single;
      expect(backward.kind, FormulaMatchKind.modified);
      expect(backward.otherIsBase, isTrue);
      expect(backward.added, {'竹茹'});
      expect(backward.removed, {'生姜'});
      expect(backward.similarity, closeTo(4 / 6, 1e-12));
      expect(backward.summary, '本方以二陈加减方甲为底加减化裁：加竹茹；减生姜');
    });

    test('共享 3/4（Jaccard 0.6，但交集仅占较小方 75%）视为噪声，不报关系', () {
      final changedGancao = formula(30, '四君子汤换甘草为干姜', ['人参', '白术', '茯苓', '干姜']);
      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: [changedGancao]),
        isEmpty,
      );
      // 未达到 minOverlapRatio 的非包含关系，两个方向都不报。
      expect(
        recognizeFormulaDerivations(subject: changedGancao, corpus: [sijunzi]),
        isEmpty,
      );
    });
  });

  group('同组成与炮制规格差异', () {
    final plain = formula(40, '四君子汤（生品）', ['人参', '白术', '茯苓', '甘草']);
    final processed = formula(
      41,
      '四君子汤（炮制品）',
      ['人参', '白术', '茯苓', '甘草'],
      displayNames: {'白术': '炒白术', '甘草': '炙甘草'},
    );

    test('正名集合相同、展示名不同：归为同组成/炮制规格差异，不算加味或减味', () {
      final matches = recognizeFormulaDerivations(
        subject: processed,
        corpus: [plain],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, plain.formulaId);
      expect(match.otherName, '四君子汤（生品）');
      expect(match.kind, FormulaMatchKind.sameComposition);
      expect(match.otherIsBase, isFalse, reason: '同组成没有派生方向');
      expect(match.added, isEmpty);
      expect(match.removed, isEmpty);
      expect(match.similarity, 1.0);
      expect(match.summary, '同组成，炮制规格变化：炒白术→白术、炙甘草→甘草');
      expect(describeFormulaChanges(processed, plain), '炮制规格变化：炒白术→白术、炙甘草→甘草');
      expect(describeFormulaChanges(plain, processed), '炮制规格变化：白术→炒白术、甘草→炙甘草');
    });

    test('正名与展示名都相同的重复方仍识别为同组成（相似度 1.0、无增删）', () {
      final duplicate = formula(42, '四君子汤（重复录入）', ['人参', '白术', '茯苓', '甘草']);
      final matches = recognizeFormulaDerivations(
        subject: plain,
        corpus: [duplicate],
      );
      expect(matches, hasLength(1));
      final match = matches.single;
      expect(match.otherId, duplicate.formulaId);
      expect(match.kind, FormulaMatchKind.sameComposition);
      expect(match.otherIsBase, isFalse);
      expect(match.added, isEmpty);
      expect(match.removed, isEmpty);
      expect(match.similarity, 1.0);
      expect(match.summary, '同组成（药味及炮制规格一致）');
      expect(describeFormulaChanges(plain, duplicate), '组成相同');
    });
  });

  group('噪声阈值与边界', () {
    test('完全不同方不报关系', () {
      final yinqiao = formula(4, '银翘散', [
        '金银花',
        '连翘',
        '薄荷',
        '荆芥',
        '淡豆豉',
        '牛蒡子',
        '桔梗',
        '芦根',
        '甘草',
      ]);
      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: [yinqiao]),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(subject: yinqiao, corpus: [sijunzi]),
        isEmpty,
      );
    });

    test('仅偶尔共享 1–2 味药不报关系（最小共享药味数为 3）', () {
      final shareTwo = formula(50, '仅共享两味的大方', [
        '人参',
        '甘草',
        '当归',
        '川芎',
        '熟地黄',
        '白芍',
      ]);
      final twoHerbFormula = formula(51, '两味小方', ['人参', '甘草']);

      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: [shareTwo]),
        isEmpty,
      );
      // 两味小方是四君子汤的真子集，但共享药味不足 3，不报加味/减味。
      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: [twoHerbFormula]),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(subject: twoHerbFormula, corpus: [sijunzi]),
        isEmpty,
      );
    });

    test('非包含关系交集 ≥3 但 Jaccard 低于 0.5 不报关系', () {
      final bigA = formula(70, '大甲方', ['人参', '白术', '茯苓', '甘草', '当归', '川芎']);
      final bigB = formula(71, '大乙方', ['人参', '白术', '茯苓', '陈皮', '半夏', '生姜']);
      // 共享 3 味，并集 9 味，Jaccard = 1/3 < 0.5。
      expect(
        recognizeFormulaDerivations(subject: bigA, corpus: [bigB]),
        isEmpty,
      );
    });

    test('真包含关系也必须过 Jaccard 门槛：共享 3 味但一方过大不报', () {
      final small = formula(72, '三味方', ['人参', '白术', '茯苓']);
      final big = formula(73, '八味方', [
        '人参',
        '白术',
        '茯苓',
        '甘草',
        '当归',
        '川芎',
        '熟地黄',
        '白芍',
      ]);
      // 共享 3/8 = 0.375 < 0.5，虽然是真包含也不报加味/减味。
      expect(
        recognizeFormulaDerivations(subject: small, corpus: [big]),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(subject: big, corpus: [small]),
        isEmpty,
      );
    });

    test('三个可选阈值参数生效：放宽后原本被滤除的关系出现', () {
      // 放宽 minOverlapRatio 至 0.75：3/4 共享的“互换一味”成为加减化裁。
      final changedGancao = formula(30, '四君子汤换甘草为干姜', ['人参', '白术', '茯苓', '干姜']);
      final overlapRelaxed = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [changedGancao],
        minOverlapRatio: 0.75,
      ).single;
      expect(overlapRelaxed.kind, FormulaMatchKind.modified);
      expect(overlapRelaxed.otherIsBase, isFalse); // 同为 4 味，formulaId 8 < 30
      expect(overlapRelaxed.added, {'干姜'});
      expect(overlapRelaxed.removed, {'甘草'});
      expect(overlapRelaxed.similarity, closeTo(3 / 5, 1e-12));

      // 放宽 minSharedHerbs 至 2：两味小方成为四君子汤的底方（加味）。
      final twoHerbFormula = formula(51, '两味小方', ['人参', '甘草']);
      final sharedRelaxed = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [twoHerbFormula],
        minSharedHerbs: 2,
      ).single;
      expect(sharedRelaxed.kind, FormulaMatchKind.addHerbs);
      expect(sharedRelaxed.otherIsBase, isTrue);
      expect(sharedRelaxed.added, {'白术', '茯苓'});
      expect(sharedRelaxed.removed, isEmpty);
      expect(sharedRelaxed.similarity, closeTo(2 / 4, 1e-12));

      // 放宽 minJaccard 至 0.375：三味方与八味方的真包含关系出现（减味）。
      final small = formula(72, '三味方', ['人参', '白术', '茯苓']);
      final big = formula(73, '八味方', [
        '人参',
        '白术',
        '茯苓',
        '甘草',
        '当归',
        '川芎',
        '熟地黄',
        '白芍',
      ]);
      final jaccardRelaxed = recognizeFormulaDerivations(
        subject: small,
        corpus: [big],
        minJaccard: 0.375,
      ).single;
      expect(jaccardRelaxed.kind, FormulaMatchKind.removeHerbs);
      expect(jaccardRelaxed.otherIsBase, isTrue);
      expect(jaccardRelaxed.added, isEmpty);
      expect(jaccardRelaxed.removed, {'甘草', '当归', '川芎', '熟地黄', '白芍'});
      expect(jaccardRelaxed.similarity, closeTo(3 / 8, 1e-12));
    });

    test('空正名集合、空 corpus 不产生关系', () {
      final emptyA = FormulaStructure(
        formulaId: 60,
        name: '空方甲',
        normalizedHerbs: {},
      );
      final emptyB = FormulaStructure(
        formulaId: 61,
        name: '空方乙',
        normalizedHerbs: {},
      );
      expect(
        recognizeFormulaDerivations(subject: emptyA, corpus: [emptyB]),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(subject: emptyA, corpus: [sijunzi]),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: const []),
        isEmpty,
      );
    });
  });

  group('排序、limit 与确定性', () {
    final yigong = formula(80, '异功散', ['人参', '白术', '茯苓', '甘草', '陈皮']);
    final liujunzi81 = formula(
      81,
      '六君子汤（排序用）',
      ['人参', '白术', '茯苓', '甘草', '陈皮', '半夏'],
      displayNames: {'半夏': '法半夏'},
    );
    final xiangsha = formula(
      82,
      '香砂六君子汤',
      ['人参', '白术', '茯苓', '甘草', '陈皮', '半夏', '木香', '砂仁'],
      displayNames: {'半夏': '法半夏'},
    );
    final bazhen = formula(83, '八珍汤', [
      '人参',
      '白术',
      '茯苓',
      '甘草',
      '当归',
      '白芍',
      '熟地黄',
      '川芎',
    ]);
    final unrelated = formula(84, '麻杏甘石汤', ['麻黄', '苦杏仁', '石膏', '甘草']);

    test('相似度降序（1.0 > 加味/减味 > 阈值边缘），无关方与低分方被滤除', () {
      final corpus = [unrelated, xiangsha, bazhen, liujunzi81, yigong];
      final matches = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: corpus,
      );
      // 全部是四君子汤的真超集：按任务规则当前方为减味方，otherIsBase 为 true。
      expect(matches.map((m) => m.otherId).toList(), [80, 81, 82, 83]);
      expect(matches.map((m) => m.kind).toSet(), {
        FormulaMatchKind.removeHerbs,
      });
      expect(matches.every((m) => m.otherIsBase), isTrue);
      expect(matches[0].similarity, closeTo(4 / 5, 1e-12)); // 异功散 4/5 = 0.8
      expect(matches[1].similarity, closeTo(4 / 6, 1e-12)); // 六君子汤 4/6
      expect(matches[2].similarity, closeTo(4 / 8, 1e-12)); // 香砂六君子汤 4/8
      expect(matches[3].similarity, closeTo(4 / 8, 1e-12)); // 八珍汤 4/8
      expect(matches.any((m) => m.otherId == unrelated.formulaId), isFalse);
    });

    test('limit 截断最高分结果；默认 limit=8；limit<=0 返回空', () {
      final corpus = [unrelated, xiangsha, bazhen, liujunzi81, yigong];
      final top2 = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: corpus,
        limit: 2,
      );
      expect(top2.map((m) => m.otherId).toList(), [80, 81]);

      final top1 = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: corpus,
        limit: 1,
      );
      expect(top1.single.otherId, 80);

      final defaultLimit = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: corpus,
      );
      expect(defaultLimit, hasLength(4)); // 命中 4 条，未触及默认上限 8

      final overLimit = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [yigong],
        limit: 99,
      );
      expect(overLimit.map((m) => m.otherId).toList(), [80]);

      expect(
        recognizeFormulaDerivations(
          subject: sijunzi,
          corpus: [yigong],
          limit: 0,
        ),
        isEmpty,
      );
      expect(
        recognizeFormulaDerivations(
          subject: sijunzi,
          corpus: [yigong],
          limit: -3,
        ),
        isEmpty,
      );
    });

    test('同分时保持 corpus 中先出现的顺序，反序输入则反序输出', () {
      final first = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [xiangsha, bazhen],
      );
      expect(first.map((m) => m.otherId).toList(), [82, 83]);
      expect(first[0].similarity, first[1].similarity);

      final second = recognizeFormulaDerivations(
        subject: sijunzi,
        corpus: [bazhen, xiangsha],
      );
      expect(second.map((m) => m.otherId).toList(), [83, 82]);
      expect(second[0].similarity, second[1].similarity);
    });

    test('跳过与 subject 相同 formulaId 的条目，即使名称/组成不同', () {
      final sameIdOther = formula(sijunzi.formulaId, '同 id 的其他数据', [
        '人参',
        '白术',
        '茯苓',
        '甘草',
        '陈皮',
      ]);
      expect(
        recognizeFormulaDerivations(subject: sijunzi, corpus: [sameIdOther]),
        isEmpty,
      );
    });
  });

  group('describeFormulaChanges 中文变更摘要', () {
    test('加、减、炮制规格变化同时出现时按固定顺序用分号连接', () {
      final base = formula(90, '底方', ['人参', '白术', '茯苓', '甘草', '生姜']);
      final derived = formula(
        91,
        '化裁方',
        ['人参', '白术', '茯苓', '甘草', '陈皮', '半夏'],
        displayNames: {'甘草': '炙甘草', '半夏': '法半夏'},
      );
      expect(
        describeFormulaChanges(base, derived),
        '加陈皮、法半夏；减生姜；炮制规格变化：甘草→炙甘草',
      );
    });

    test('展示名用底方/派生方各自的 displayByNormalized；未提供时回退正名', () {
      final base = FormulaStructure(
        formulaId: 94,
        name: '无展示名底方',
        normalizedHerbs: const {'人参', '甘草'},
        displayByNormalized: const {},
      );
      final derived = FormulaStructure(
        formulaId: 95,
        name: '无展示名派生方',
        normalizedHerbs: const {'人参', '甘草', '陈皮'},
        displayByNormalized: const {},
      );
      expect(describeFormulaChanges(base, derived), '加陈皮');
    });

    test('仅炮制规格变化时逐项用箭头连接', () {
      final base = formula(96, '生品方', ['人参', '白术', '茯苓', '甘草']);
      final derived = formula(
        97,
        '炮制品方',
        ['人参', '白术', '茯苓', '甘草'],
        displayNames: {'白术': '炒白术', '甘草': '炙甘草'},
      );
      expect(describeFormulaChanges(base, derived), '炮制规格变化：白术→炒白术、甘草→炙甘草');
    });
  });

  group('FormulaStructure 输入防御', () {
    test('构造时复制集合与映射，外部修改不影响已建结构', () {
      final herbs = <String>{'人参', '甘草'};
      final display = <String, String>{'甘草': '炙甘草'};
      final structure = FormulaStructure(
        formulaId: 100,
        name: '防御性复制测试方',
        normalizedHerbs: herbs,
        displayByNormalized: display,
      );
      herbs.add('陈皮');
      display['甘草'] = '生甘草';
      expect(structure.normalizedHerbs, {'人参', '甘草'});
      expect(structure.displayByNormalized, {'甘草': '炙甘草'});
      expect(() => structure.normalizedHerbs.add('陈皮'), throwsUnsupportedError);
      expect(
        () => structure.displayByNormalized['甘草'] = '生甘草',
        throwsUnsupportedError,
      );
    });
  });
}
