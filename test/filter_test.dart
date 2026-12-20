import 'package:bencao_jingwei/data/catalog.dart';
import 'package:bencao_jingwei/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const effects = [
    DictEntry(code: 'e1', label: '清热泻火', cat: '清热'),
    DictEntry(code: 'e2', label: '清热燥湿', cat: '清热'),
    DictEntry(code: 'e3', label: '清热解毒', cat: '清热'),
    DictEntry(code: 'e4', label: '补气', cat: '补虚'),
  ];

  group('HerbFilter combination rules', () {
    test('same locus system accumulates (OR), other systems stay separate (AND)', () {
      final f = HerbFilter();
      f.toggleLocus('jingluo', '肺');
      f.toggleLocus('jingluo', '脾');
      f.toggleLocus('sanjiao', '中焦');
      expect(f.loci['jingluo'], {'肺', '脾'});
      expect(f.loci['sanjiao'], {'中焦'});
      expect(f.activeConditionCount, 3);
      expect(f.hasAnyCondition, isTrue);
    });

    test('locusAll appears with >=2 selected and is dropped when fewer remain', () {
      final f = HerbFilter();
      f.toggleLocus('jingluo', '肺');
      f.toggleLocusAll('jingluo');
      expect(f.locusAll, isEmpty);
      f.toggleLocus('jingluo', '脾');
      f.toggleLocusAll('jingluo');
      expect(f.locusAll, {'jingluo'});
      f.toggleLocus('jingluo', '脾');
      expect(f.locusAll, isEmpty);
    });

    test('effect category and specific phrases are mutually exclusive within a category', () {
      final f = HerbFilter();
      f.toggleEffectCat('清热', effects);
      expect(f.effectCats, {'清热'});
      expect(f.isEffectCatActive('清热', effects), isTrue);
      // Drilling down to one phrase drops the whole-category shortcut.
      f.toggleEffectCode('e2', '清热');
      expect(f.effectCats, isEmpty);
      expect(f.effectCodes, {'e2'});
      expect(f.isEffectCatActive('清热', effects), isTrue);
      // Clicking the category again selects the whole category and clears phrase picks in it.
      f.toggleEffectCat('清热', effects);
      expect(f.effectCats, {'清热'});
      expect(f.effectCodes, isEmpty);
      // A category in another dimension is independent.
      f.toggleEffectCat('补虚', effects);
      expect(f.effectCats, {'清热', '补虚'});
    });

    test('tag groups use category namespaces; guide aspects toggle independently', () {
      final f = HerbFilter();
      f.toggleTag('qi', 'qi_wen');
      f.toggleTag('qi', 'qi_re');
      f.toggleTag('zaorun', 'zaorun_zao');
      expect(f.tags['qi'], {'qi_wen', 'qi_re'});
      expect(f.tags['zaorun'], {'zaorun_zao'});
      f.toggleGuideRole('yinjing');
      f.toggleGuideTarget('肺');
      f.toggleGuideDir('up');
      f.toggleBingji('bj_008');
      expect(f.guideRoles, {'yinjing'});
      expect(f.guideTargets, {'肺'});
      expect(f.guideDirs, {'up'});
      expect(f.bingjiCodes, {'bj_008'});
    });

    test('copy is deep and clear resets every group', () {
      final f = HerbFilter(query: '黄芩', sortKey: 'weight', guideRoles: {'shiyao'}, bingjiCodes: {'bj_001'});
      f.toggleLocus('jingluo', '肺');
      f.toggleTag('qi', 'qi_han');
      f.toggleEffectCat('清热', effects);
      f.includeDirectionalGuides = false;
      final c = f.copy();
      c.loci['jingluo']!.add('脾');
      c.tags['qi']!.add('qi_re');
      c.effectCats.add('补虚');
      c.bingjiCodes.add('bj_002');
      expect(f.loci['jingluo'], {'肺'});
      expect(f.tags['qi'], {'qi_han'});
      expect(f.effectCats, {'清热'});
      expect(f.bingjiCodes, {'bj_001'});
      c.clear();
      expect(c.hasAnyCondition, isFalse);
      expect(c.sortKey, 'smart');
      expect(c.includeDirectionalGuides, isTrue);
      expect(c.loci, isEmpty);
    });
  });

  group('hand-off model invariants', () {
    test('dictionary enums keep the agreed coordinates and 14 tag categories', () {
      expect(kTagCategoryOrder.length, 14);
      expect(kLocusCodes['jingluo']!.length, 12);
      expect(kLocusCodes['sanjiao'], ['上焦', '中焦', '下焦']);
      expect(kLocusCodes['weiqiyingxue'], ['卫', '气', '营', '血']);
      expect(kLocusCodes['qixue'], ['气分', '血分']);
      expect(kLocusCodes['biaoli'], ['表', '里']);
      expect(kMeridianByOrgan['三焦经'], '手少阳三焦经');
      expect(kRelLabels.keys, containsAll(['xiangxu', 'xiangshi', 'xiangwei', 'xiangsha', 'xiangwu', 'fan', 'jiuwei']));
    });

    test('a herb keeps only the highest-level evidence per effect and still reports its guide', () {
      final h = HerbData(
        id: 1,
        nameCn: '示例药',
        effects: const [
          EffectLink(id: 1, herbId: 1, code: 'e1', label: '清热泻火', cat: '清热', lv: 1, refId: 1, refTitle: '甲'),
          EffectLink(id: 2, herbId: 1, code: 'e1', label: '清热泻火', cat: '清热', lv: 3, refId: 2, refTitle: '乙'),
          EffectLink(id: 3, herbId: 1, code: 'e2', label: '清热燥湿', cat: '清热', lv: 2, refId: 2, refTitle: '乙'),
        ],
        guides: const [GuidingLink(id: 1, herbId: 1, role: 'yinjing', kind: 'fangwei', dir: 'up', quote: '载药上行')],
        tags: const [
          TagLink(id: 1, herbId: 1, code: 'qi_wen', cat: 'qi', label: '温'),
          TagLink(id: 2, herbId: 1, code: 'qi_wen', cat: 'qi', label: '温', refTitle: '另一出处'),
          TagLink(id: 3, herbId: 1, code: 'qi_re', cat: 'qi', label: '热'),
        ],
      );
      expect(h.distinctEffects.first.lv, 3);
      expect(h.qiLabels, ['温', '热']);
      expect(h.hasGuide, isTrue);
      expect(h.guides.first.destination, '上行');
      expect(h.refsUsed.map((r) => r.title), unorderedEquals(['甲', '乙']));
    });
  });
}
