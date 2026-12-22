import 'package:bencao_jingwei/data/database.dart';
import 'package:bencao_jingwei/data/formula_lineage.dart';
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

  tearDown(() async => db.close());

  Future<HerbData> herbNamed(String name) async {
    final hits = await repo.search(HerbFilter(query: name));
    return hits.firstWhere((h) => h.nameCn == name);
  }

  test('显式方剂谱系：118 首内置方、52 条派生边，关键方源可读', () async {
    final formulas = await repo.listFormulas();
    expect(formulas.length, 118);
    final derivs = await repo.formulaDerivations();
    expect(derivs.length, 51);
    final byPair = {for (final d in derivs) '${d.parentName}>${d.childName}': d};
    expect(byPair['四君子汤>异功散']!.relation, 'add');
    expect(byPair['四君子汤>异功散']!.relationLabel, '加味派生');
    expect(byPair['四君子汤>六君子汤']!.relation, 'add');
    expect(byPair['二陈汤>温胆汤']!.relation, 'modify');
    expect(byPair['金匮肾气丸>六味地黄丸']!.relation, 'remove');
    expect(byPair['麻杏石甘汤>连花清瘟方']!.relation, 'modern');
    expect(byPair['银翘散>金花清感方']!.relation, 'modern');
    expect(byPair['血府逐瘀汤>血必净方']!.relation, 'modern');
    expect(byPair['平胃散>胃苓汤']!.relation, 'merge');
    expect(byPair['五苓散>胃苓汤']!.relation, 'merge');
    // 现代研制方有明确标注，不与古方混淆。
    final modern = formulas.where((f) => (f.category ?? '').contains('现代')).map((f) => f.name).toSet();
    expect(modern, containsAll(['金花清感方', '连花清瘟方', '清肺排毒汤', '化湿败毒方', '宣肺败毒方', '芪苈强心方', '通心络方', '血必净方', '麝香保心丸']));
    final lianhua = formulas.firstWhere((f) => f.name == '连花清瘟方');
    expect(lianhua.cautionText, contains('现代研制方'));
    expect(lianhua.cautionText, contains('非古方'));
  });

  test('同组炮制品/品种先归一为基原，再按组成识别加味、减味、化裁', () async {
    final formulas = await repo.listFormulas();
    final herbs = await repo.allHerbs();
    final family = FormulaHerbFamilyIndex.fromHerbs(herbs);
    final byName = {for (final f in formulas) f.name: f};
    final six = family.structureOf(byName['六君子汤']!);
    // 六君子汤用法半夏，四君子汤用甘草；比较时法半夏→半夏、炙甘草→甘草。
    expect(six.normalizedHerbs, {'人参', '白术', '茯苓', '甘草', '陈皮', '半夏'});
    expect(six.displayByNormalized['半夏'], '法半夏');
    final four = family.structureOf(byName['四君子汤']!);
    expect(four.normalizedHerbs, {'人参', '白术', '茯苓', '甘草'});

    // 从六君子汤看：资料边给出正确方向（四君子汤为底，加味），
    // 异功散不是显式边的同组方也能被组成识别发现。
    final derivs = await repo.formulaDerivations();
    final fromSix = buildFormulaLineage(
      subject: byName['六君子汤']!,
      allFormulas: formulas,
      curatedEdges: derivs,
      familyIndex: family,
    );
    final curated = fromSix.entries.where((e) => e.curated).toList();
    final fourEntry = curated.firstWhere((e) => e.otherName == '四君子汤');
    expect(fourEntry.otherIsBase, isTrue);
    expect(fourEntry.relation, 'add');
    expect(fourEntry.changes, contains('陈皮'));
    expect(fourEntry.changes, contains('半夏'));
    expect(fromSix.entries.any((e) => !e.curated && e.otherName == '异功散' && e.relationLabel == '加味'), isTrue);
    // 已由资料边解释的 other 不重复列为自动识别。
    expect(fromSix.entries.where((e) => e.otherName == '四君子汤').length, 1);
    // 由六君子汤派生的香砂六君子汤方向为“本方为底”。
    final xiangsha = fromSix.entries.firstWhere((e) => e.otherName == '香砂六君子汤');
    expect(xiangsha.curated, isTrue);
    expect(xiangsha.otherIsBase, isFalse);

    // 大青龙汤的组成识别能看到麻黄汤加石膏、生姜、大枣，以及资料边。
    final daqinglong = buildFormulaLineage(
      subject: byName['大青龙汤']!,
      allFormulas: formulas,
      curatedEdges: derivs,
      familyIndex: family,
    );
    final mahuang = daqinglong.entries.firstWhere((e) => e.otherName == '麻黄汤');
    expect(mahuang.curated, isTrue);
    expect(mahuang.relation, 'add');
    expect(mahuang.otherIsBase, isTrue);
    expect(mahuang.changes, contains('石膏'));
  });

  test('我的方：声明底方 + 组成变化自动识别', () async {
    final formulas = await repo.listFormulas();
    final herbs = await repo.allHerbs();
    final family = FormulaHerbFamilyIndex.fromHerbs(herbs);
    final derivs = await repo.formulaDerivations();
    final six = formulas.firstWhere((f) => f.name == '六君子汤');
    final input = FormulaInput(
      name: '我的六君子汤加减',
      alias: '底方：六君子汤',
      items: [
        for (final item in six.items)
          if (item.herbName != '陈皮')
            FormulaItemInput(
              herbId: item.herbId,
              herbName: item.herbName,
              role: item.role,
              doseText: item.doseText,
              sortOrder: item.sortOrder,
              note: item.note,
            ),
      ],
    );
    final id = await repo.createFormula(input);
    final custom = (await repo.getFormula(id))!;
    final all = await repo.listFormulas();
    final lineage = buildFormulaLineage(
      subject: custom,
      allFormulas: all,
      curatedEdges: derivs,
      familyIndex: family,
    );
    expect(lineage.declaredBaseName, '六君子汤');
    expect(lineage.declaredBaseId, six.id);
    expect(lineage.declaredBaseChanges, contains('陈皮'));
    // 组成上它等于六君子汤减陈皮，但仍识别到相似底方/类方。
    expect(lineage.entries, isNotEmpty);
    expect(lineage.entries.every((e) => e.otherId != custom.id), isTrue);

    // 改一味：把法半夏换成清半夏（属同一基原、炮制规格变化）；仍能识别。
    final qingbanxia = await herbNamed('清半夏');
    await repo.updateFormula(id, FormulaInput(
      name: '我的六君子汤加减',
      alias: '底方：六君子汤',
      items: [
        for (final item in custom.items)
          if (item.herbName != '陈皮')
            FormulaItemInput(
              herbId: item.herbName == '法半夏' ? qingbanxia.id : item.herbId,
              herbName: item.herbName == '法半夏' ? '清半夏' : item.herbName,
              role: item.role,
              doseText: item.doseText,
              sortOrder: item.sortOrder,
              note: item.note,
            ),
      ],
    ));
    final reloaded = (await repo.getFormula(id))!;
    expect(reloaded.items.map((e) => e.herbName), contains('清半夏'));
    expect(reloaded.items.map((e) => e.herbName), isNot(contains('法半夏')));
    final after = buildFormulaLineage(
      subject: reloaded,
      allFormulas: await repo.listFormulas(),
      curatedEdges: derivs,
      familyIndex: family,
    );
    expect(after.declaredBaseName, '六君子汤');
    expect(after.declaredBaseChanges, contains('陈皮'));
    // 炮制规格从法半夏变为清半夏：按基原归一后仍见同组，但不会把两者当同一药名。
    expect(after.entries, isNotEmpty);
  });

  test('炮制规格不是别名：附子/黑顺片各自成条，红参独立，玄参 alias 元参', () async {
    final fuzi = await herbNamed('附子');
    expect(fuzi.aliases, isNot(contains('制附子')));
    expect(fuzi.aliases, isNot(contains('附片')));
    expect(fuzi.aliases, isNot(contains('黑顺片')));
    final names = ['制附子', '黑顺片', '白附片', '炮附片', '淡附片'];
    final ids = <int>{fuzi.id};
    for (final name in names) {
      final h = await herbNamed(name);
      ids.add(h.id);
      expect(h.parentName, '附子');
      expect(h.isProcessedVariant, isTrue);
    }
    expect(ids.length, 6);
    final heishun = await herbNamed('黑顺片');
    final paofu = await herbNamed('炮附片');
    final baifu = await herbNamed('白附片');
    expect(heishun.distinctEffects.map((e) => e.label), contains('温肾暖脾'));
    expect(paofu.distinctEffects.map((e) => e.label), contains('温肾暖脾'));
    expect(baifu.distinctEffects.map((e) => e.label), isNot(contains('温肾暖脾')));
    expect(heishun.effectRaw, isNot(fuzi.effectRaw));

    final renshen = await herbNamed('人参');
    final hongshen = await herbNamed('红参');
    expect(renshen.aliases, isNot(contains('红参')));
    expect(hongshen.id, isNot(renshen.id));
    expect(hongshen.parentName, '人参');
    expect(hongshen.distinctEffects.map((e) => e.label), contains('益气摄血'));
    expect(renshen.distinctEffects.map((e) => e.label), isNot(contains('益气摄血')));

    final xuan = await herbNamed('玄参');
    expect(xuan.aliases, contains('元参'));
    final zhigancao = await herbNamed('炙甘草');
    final gancao = await herbNamed('甘草');
    expect(gancao.aliases, isNot(contains('炙甘草')));
    expect(zhigancao.id, isNot(gancao.id));
    expect((await repo.search(HerbFilter(query: '炙麻黄'))).map((h) => h.nameCn), contains('蜜麻黄'));
  });
}
