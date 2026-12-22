import 'package:bencao_jingwei/data/compat_logic.dart';
import 'package:bencao_jingwei/data/database.dart';
import 'package:bencao_jingwei/data/herb_classes.dart';
import 'package:bencao_jingwei/data/herb_safety.dart';
import 'package:bencao_jingwei/data/models.dart';
import 'package:bencao_jingwei/data/repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late AppRepository repo;

  setUp(() async {
    db = AppDatabase(injectedExecutor: NativeDatabase.memory());
    repo = AppRepository(db);
    await db.open();
  });

  tearDown(() async {
    await db.close();
  });

  Future<HerbData> herbNamed(String name) async {
    final hits = await repo.search(HerbFilter(query: name));
    return hits.firstWhere((h) => h.nameCn == name);
  }

  Map<String, Set<String>> warmDryCodes(List<DictEntry> tags) {
    final out = <String, Set<String>>{};
    for (final entry in {'qi': {'温', '热'}, 'zaorun': {'燥'}}.entries) {
      out[entry.key] = {
        for (final t in tags)
          if (t.cat == entry.key && entry.value.contains(t.label)) t.code,
      };
    }
    return out;
  }

  test('扩充药库：萆薢已收录，茯苓归经保留、三焦不预置', () async {
    final h = await herbNamed('萆薢');
    expect(h.qiLabels, ['平']);
    expect(h.weiLabels, ['苦']);
    expect(h.organs.toSet(), {'肾', '胃'});
    expect(h.distinctEffects.map((e) => e.label), containsAll(['利湿去浊', '祛风除痹']));
    expect(h.sanjiao, isEmpty);
    expect(h.latin, contains('Dioscorea'));

    final fuling = await herbNamed('茯苓');
    expect(fuling.organs.toSet(), {'心', '肺', '脾', '肾'});
    expect(fuling.sanjiao, isEmpty);
    expect(fuling.distinctEffects.map((e) => e.label), containsAll(['利水渗湿', '健脾', '宁心']));

    expect(await repo.search(HerbFilter(loci: {'sanjiao': {'中焦'}})), isEmpty);
    final stats = await repo.stats();
    expect(stats.herbs, 447);
  });

  test('别名合并、缺功效补录与展开数据抽查', () async {
    expect((await herbNamed('紫苏叶')).aliases, contains('紫苏'));
    expect((await herbNamed('广藿香')).aliases, contains('藿香'));
    expect((await herbNamed('芥子')).aliases, contains('白芥子'));
    final huomaren = await herbNamed('火麻仁');
    expect(huomaren.distinctEffects.map((e) => e.label), contains('润肠通便'));
    expect(huomaren.distinctEffects.single.lv, 0); // 新补录功效不冒充已分级
    expect((await repo.effectDict()).length, 583);
    expect((await repo.search(HerbFilter(query: '萆薢'))).single.nameCn, '萆薢');
  });

  test('辨证路径不再依赖三焦标签：中焦脾胃 + 湿阻中焦仍得 11 味', () async {
    final bingji = await repo.bingjiDict();
    final damp = bingji.firstWhere((b) => b.label == '湿阻中焦').code;
    final hits = await repo.search(HerbFilter(
      loci: {'jingluo': {'脾', '胃'}},
      bingjiCodes: {damp},
    ));
    expect(hits.length, 11);
    expect(hits.map((h) => h.nameCn), containsAll(['苍术', '砂仁', '广藿香', '厚朴']));
    expect(hits.every((h) => h.sanjiao.isEmpty), isTrue);
    // 肝郁气滞 changed from 8 (old sanjiao-narrowed demo) to 9 after the
    // organ-only guided path is used.
    final ganyu = bingji.firstWhere((b) => b.label == '肝郁气滞').code;
    final liver = await repo.search(HerbFilter(
      loci: {'jingluo': {'肝', '胆'}},
      bingjiCodes: {ganyu},
    ));
    expect(liver.length, 9);
  });

  test('自动反佐方向：寒主药取温燥（不足放温热），热主药取寒凉，平性不硬推', () async {
    final hq = autoCompatSuggestion(await herbNamed('黄芩'));
    expect(hq.kind, CompatAutoKind.coldMain);
    expect(hq.primaryPresetKey, 'warm_dry');
    expect(hq.tryPresetKeys, ['warm_dry', 'warm']);
    expect(hq.oppositeInferred, isTrue);

    final fz = autoCompatSuggestion(await herbNamed('附子'));
    expect(fz.kind, CompatAutoKind.warmMain);
    expect(fz.primaryPresetKey, 'cold');
    expect(fz.oppositeInferred, isTrue);

    final fl = autoCompatSuggestion(await herbNamed('茯苓'));
    expect(fl.kind, CompatAutoKind.neutral);
    expect(fl.oppositeInferred, isFalse);
    expect(fl.tryPresetKeys, ['warm_dry']);
  });

  test('反佐候选按共同归经数 → 功效权重排序，前三名可被系统直接给出', () async {
    final tags = await repo.tagDict();
    final codes = warmDryCodes(tags);
    final hq = await herbNamed('黄芩');
    final matches = await repo.compatCandidates(principal: hq, tagCodes: codes);
    expect(matches.items.length, 8);
    expect(matches.items.first.nameCn, '厚朴'); // 与黄芩同归脾、肺、大肠 3 经
    expect(matches.items.take(3).map((h) => h.nameCn), containsAll(['厚朴', '干姜', '半夏']));
    // The old manual filter set still matches exactly after the data expansion;
    // only new automatic 燥 tags were not invented for 300+ new herbs.
    expect(matches.items.map((h) => h.nameCn).toSet(), {'干姜', '吴茱萸', '陈皮', '厚朴', '苍术', '半夏', '天南星', '芥子'});
  });

  test('读方：118 首内置方（经典常用方 + 现代研制方），含左金丸反佐示例', () async {
    final list = await repo.listFormulas();
    expect(list.length, 118);
    expect(list.every((f) => f.isBuiltin), isTrue);
    expect(list.map((f) => f.name), containsAll([
      '六君子汤', '大青龙汤', '丹栀逍遥散', '补阳还五汤', '天麻钩藤饮',
      '金花清感方', '连花清瘟方', '清肺排毒汤', '化湿败毒方', '宣肺败毒方',
      '芪苈强心方', '通心络方', '血必净方', '麝香保心丸',
    ]));
    final mahuang = list.firstWhere((f) => f.name == '麻黄汤');
    expect(mahuang.items.map((e) => e.herbName), ['麻黄', '桂枝', '苦杏仁', '炙甘草']);
    expect(mahuang.items.map((e) => e.role), ['jun', 'chen', 'zuo', 'shi']);
    expect(mahuang.analysisText, contains('麻黄为君'));
    final zuojin = list.firstWhere((f) => f.name == '左金丸');
    expect(zuojin.analysisText, contains('反佐'));
    expect(zuojin.items.map((e) => e.herbName), ['黄连', '吴茱萸']);
    final baihu = list.firstWhere((f) => f.name == '白虎汤');
    final jingmi = baihu.items.firstWhere((e) => e.herbName == '粳米');
    expect(jingmi.herbId, isNull);
    final h = await herbNamed('炙甘草');
    expect(mahuang.items.last.herbId, h.id);
  });

  test('我的方：新建、改、重名保护、删除，以及恢复示例库', () async {
    final list = await repo.listFormulas();
    final base = list.firstWhere((f) => f.name == '左金丸');
    final input = FormulaInput(
      name: '左金丸测试加减',
      alias: '底方：左金丸',
      source: base.source,
      category: base.category,
      items: [
        for (var i = 0; i < base.items.length; i++)
          FormulaItemInput(
            herbId: base.items[i].herbId,
            herbName: base.items[i].herbName,
            role: base.items[i].role,
            doseText: base.items[i].doseText,
            sortOrder: i,
            note: base.items[i].note,
          ),
      ],
    );
    final id = await repo.createFormula(input);
    var all = await repo.listFormulas();
    expect(all.length, 119);
    expect(all.first.name, '左金丸测试加减'); // 我的方排在内置方之前
    await expectLater(repo.createFormula(input), throwsA(isA<RepositoryException>()));

    final updated = FormulaInput(
      name: '左金丸测试加减（改）',
      alias: '底方：左金丸',
      items: [input.items.first],
    );
    await repo.updateFormula(id, updated);
    final one = await repo.getFormula(id);
    expect(one!.name, '左金丸测试加减（改）');
    expect(one.items.length, 1);
    expect(one.isBuiltin, isFalse);

    final builtin = all.firstWhere((f) => f.isBuiltin);
    await expectLater(repo.updateFormula(builtin.id, updated), throwsA(isA<RepositoryException>()));
    await expectLater(repo.deleteFormula(builtin.id), throwsA(isA<RepositoryException>()));

    await repo.resetDemoData();
    all = await repo.listFormulas();
    expect(all.length, 118);
    expect(all.any((f) => f.name == '左金丸测试加减（改）'), isFalse);
    expect((await repo.stats()).herbs, 447);
  });

  test('药类索引：补气药 20 条（含太子参、红参与炮制分列，不含茯苓/苍术/陈皮）', () async {
    final qiTonic = kHerbSections.entries.where((e) => e.value == '补气药').map((e) => e.key).toSet();
    expect(qiTonic, {
      '人参', '西洋参', '党参', '太子参', '黄芪', '白术', '山药', '白扁豆', '甘草', '大枣', '刺五加', '红景天', '沙棘', '饴糖', '蜂蜜',
      // v4: 炮制品作为独立条目也继承原药材的药类，可被“按药类找”筛到.
      '炙甘草', '炙黄芪', '红参', '麸炒白术', '炒白扁豆',
    });
    expect(qiTonic, isNot(contains('茯苓')));
    expect(qiTonic, isNot(contains('苍术')));
    expect(kHerbSections['陈皮'], isNot('补气药'));
    expect(kHerbChapters['麻黄'], '解表药');
    expect(kHerbChapters['茯苓'], '利水渗湿药');
    final taizishen = await herbNamed('太子参');
    expect(taizishen.qiLabels, ['平']);
    expect(taizishen.organs.toSet(), {'脾', '肺'});
    expect(taizishen.distinctEffects.map((e) => e.label), containsAll(['益气健脾', '生津润肺']));
  });

  test('引经可读：白芷为引经报使，引向胃（足阳明胃经）', () async {
    final baizhi = await herbNamed('白芷');
    expect(baizhi.hasGuide, isTrue);
    expect(baizhi.isGuide, 1);
    final guide = baizhi.guides.single;
    expect(guide.roleLabel, '引经报使');
    expect(guide.kind, 'jingluo');
    expect(guide.target, '胃');
    expect(guide.quote, contains('白芷引阳明'));
    expect(baizhi.guides.map((g) => g.destination), contains('胃'));
  });

  test('何首乌与制何首乌分列：各自药典功效；不列毒性，但肝损伤提示随同组保留', () async {
    final h = await herbNamed('何首乌');
    final z = await herbNamed('制何首乌');
    expect(h.duLabels, ['无毒']);
    expect(h.qiLabels, ['温']);
    expect(h.weiLabels.toSet(), {'苦', '甘', '涩'});
    expect(h.organs.toSet(), {'肝', '心', '肾'});
    expect(h.effectRaw, '解毒，消痈，截疟，润肠通便');
    expect(h.indicationRaw, contains('疮痈'));
    expect(h.indicationRaw, isNot(contains('制何首乌')));
    expect(h.procs, isEmpty);
    expect(z.isProcessedVariant, isTrue);
    expect(z.parentName, '何首乌');
    expect(z.effectRaw, contains('补肝肾'));
    expect(z.indicationRaw, contains('血虚萎黄'));
    expect(safetyNoteForHerb(z.nameCn, z.parentName), contains('肝损伤'));
    expect(safetyNoteForHerb('何首乌'), same(kHerbSafetyNotes['何首乌']));
    expect(kHerbSafetyNotes['何首乌'], contains('肝损伤'));
    expect(kHerbSafetyNotes['何首乌'], contains('制何首乌'));
    expect(kHerbSafetyNotes['何首乌'], contains('药典'));
    expect(kHerbSafetyNotes['何首乌'], contains('国家药监局'));
    expect((await repo.search(HerbFilter(query: '何首乌'))).map((e) => e.nameCn), contains('何首乌'));
  });
}
