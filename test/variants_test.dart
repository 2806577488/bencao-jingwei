import 'package:bencao_jingwei/data/database.dart';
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

  Future<Set<String>> effectLabels(String name) async =>
      (await herbNamed(name)).distinctEffects.map((e) => e.label).toSet();

  Future<String> effectCode(String label) async =>
      (await repo.effectDict()).firstWhere((e) => e.label == label).code;

  test('炮制品独立成条：同组不共享 id，各自功效不同，可按药名/习名单独检索', () async {
    final gancao = await herbNamed('甘草');
    final zhigancao = await herbNamed('炙甘草');
    expect(zhigancao.id, isNot(gancao.id));
    expect(zhigancao.isProcessedVariant, isTrue);
    expect(zhigancao.parentName, '甘草');
    expect(await effectLabels('甘草'), contains('清热解毒'));
    expect(await effectLabels('炙甘草'), containsAll(['补脾和胃', '益气复脉']));
    expect(await effectLabels('炙甘草'), isNot(contains('清热解毒')));
    expect((await repo.search(HerbFilter(query: '炙甘草'))).map((h) => h.nameCn), contains('炙甘草'));

    final mahuang = await herbNamed('麻黄');
    final mimahuang = await herbNamed('蜜麻黄');
    expect(mimahuang.id, isNot(mahuang.id));
    expect(mimahuang.aliases, contains('炙麻黄'));
    expect(mimahuang.parentName, '麻黄');
    expect(await effectLabels('蜜麻黄'), {'润肺止咳'});
    expect(await effectLabels('麻黄'), isNot(contains('润肺止咳')));
    // 搜索习名“炙麻黄”也能找到独立条目 蜜麻黄，而不是并回麻黄。
    expect((await repo.search(HerbFilter(query: '炙麻黄'))).map((h) => h.nameCn), contains('蜜麻黄'));

    // 同一基原的三个以上炮制品各有自己的 id 与功效侧重。
    final dh = await herbNamed('大黄');
    final jdh = await herbNamed('酒大黄');
    final sdh = await herbNamed('熟大黄');
    final dhc = await herbNamed('大黄炭');
    expect({dh.id, jdh.id, sdh.id, dhc.id}.length, 4);
    expect(await effectLabels('酒大黄'), contains('清上焦血分热毒'));
    expect(await effectLabels('熟大黄'), contains('泻火解毒'));
    expect(await effectLabels('大黄炭'), containsAll(['凉血止血', '化瘀止血']));
    expect(await effectLabels('大黄'), isNot(contains('泻火解毒')));

    // 半夏的炮制规格各不相同，生半夏不是可互换的同一味。
    expect(await effectLabels('清半夏'), {'燥湿化痰'});
    expect(await effectLabels('姜半夏'), {'温中化痰', '降逆止呕'});
    expect(await effectLabels('法半夏'), {'燥湿化痰'});
    final qing = await herbNamed('清半夏');
    final jiang = await herbNamed('姜半夏');
    final fa = await herbNamed('法半夏');
    expect({qing.id, jiang.id, fa.id}.length, 3);
    expect(qing.indicationRaw, isNot(jiang.indicationRaw));
    expect(await effectLabels('制天南星'), containsAll(['燥湿化痰', '祛风止痉', '散结消肿']));
    expect(await effectLabels('胆南星'), containsAll(['清热化痰', '息风定惊']));
    expect((await herbNamed('天南星')).effectRaw, '散结消肿');
    expect((await herbNamed('炮姜')).effectRaw, contains('温经止血'));
    expect(await effectLabels('干姜'), isNot(contains('温经止血')));
  });

  test('地域/基原品种分列：怀牛膝（牛膝）与川牛膝不同条、不同功效', () async {
    final huai = await herbNamed('牛膝');
    final chuan = await herbNamed('川牛膝');
    expect(huai.aliases, contains('怀牛膝'));
    expect(chuan.id, isNot(huai.id));
    expect(chuan.variantKind, 'origin');
    expect(chuan.parentName, '牛膝');
    expect(chuan.latin, contains('Cyathula officinalis'));
    expect(huai.latin, contains('Achyranthes bidentata'));
    expect(await effectLabels('川牛膝'), containsAll(['逐瘀通经', '通利关节', '利尿通淋']));
    expect(await effectLabels('川牛膝'), isNot(contains('补肝肾')));
    expect(await effectLabels('牛膝'), containsAll(['补肝肾', '强筋骨', '引血下行']));
    expect(await effectLabels('牛膝'), isNot(contains('通利关节')));

    // 其他容易混作一味的近缘/地域品种也已拆开。
    expect((await herbNamed('川木香')).parentName, '木香');
    expect((await herbNamed('木香')).aliases, isNot(contains('川木香')));
    expect((await herbNamed('南沙参')).parentName, '北沙参');
    expect((await herbNamed('南沙参')).family, '桔梗科');
    expect(await effectLabels('南沙参'), containsAll(['化痰', '益气']));
    expect(await effectLabels('北沙参'), isNot(contains('化痰')));
    expect((await herbNamed('关黄柏')).parentName, '黄柏');
    expect((await herbNamed('南五味子')).parentName, '五味子');
    // 同组父名的子串搜索能找出所有分列条目。
    final tiannanxingHits = (await repo.search(HerbFilter(query: '天南星'))).map((h) => h.nameCn).toSet();
    expect(tiannanxingHits, containsAll(['天南星', '制天南星', '胆南星']));
  });

  test('同组药材可在档案中互相跳转；支持多层（生姜 → 干姜 → 炮姜）', () async {
    final gancao = await herbNamed('甘草');
    final zhign = await herbNamed('炙甘草');
    final gancaoFamily = (await repo.familyOf(gancao.id)).map((h) => h.nameCn).toSet();
    final zhignFamily = (await repo.familyOf(zhign.id)).map((h) => h.nameCn).toSet();
    expect(gancaoFamily, {'甘草', '炙甘草'});
    expect(zhignFamily, gancaoFamily);

    final shengjiang = await herbNamed('生姜');
    final ganjiang = await herbNamed('干姜');
    final paojiang = await herbNamed('炮姜');
    final family = (await repo.familyOf(paojiang.id)).map((h) => h.nameCn).toSet();
    expect(family, {'生姜', '干姜', '炮姜'});
    expect(ganjiang.parentName, '生姜');
    expect(paojiang.parentName, '干姜');
    expect((await repo.familyOf(shengjiang.id)).map((h) => h.nameCn).toSet(), family);
    expect((await repo.familyOf(gancao.id)).map((h) => h.nameCn), isNot(contains('生姜')));
  });

  test('筛选与排序使用分列条目自身的功效/药性，不被同组本品污染', () async {
    final yiqiFumai = await effectCode('益气复脉');
    final hit = await repo.search(HerbFilter(effectCodes: {yiqiFumai}));
    expect(hit.map((h) => h.nameCn), ['炙甘草']);

    final tongli = await effectCode('通利关节');
    final hit2 = await repo.search(HerbFilter(effectCodes: {tongli}));
    expect(hit2.map((h) => h.nameCn), contains('川牛膝'));
    expect(hit2.map((h) => h.nameCn), isNot(contains('牛膝')));

    final shou = await repo.search(HerbFilter(tags: {'zoushou': {'zoushou_shou_buzou'}}));
    expect(shou.map((h) => h.nameCn), contains('炮姜'));
    expect(shou.map((h) => h.nameCn), isNot(contains('干姜')));

    // 十八反随同组保留到炮制规格：法半夏仍反附子。
    final fuzi = await herbNamed('附子');
    final fabanxia = await herbNamed('法半夏');
    expect(fabanxia.relations.any((r) => r.isContraindicated && r.otherId(fabanxia.id) == fuzi.id), isTrue);
    // 药类筛选继承原药材，但各自仍是独立候选。
    expect((await repo.search(HerbFilter(loci: {'jingluo': {'肝', '肾'}}, effectCodes: {await effectCode('逐瘀通经')})))
        .map((h) => h.nameCn), containsAll(['牛膝', '川牛膝']));
  });

  test('保存的方剂可以分别选入并记住炮制品/地域条目', () async {
    final gancao = await herbNamed('甘草');
    final zhigancao = await herbNamed('炙甘草');
    final chuanNiuXi = await herbNamed('川牛膝');
    final id = await repo.createFormula(FormulaInput(
      name: '分列条目测试方',
      items: [
        FormulaItemInput(herbId: zhigancao.id, herbName: zhigancao.nameCn, role: 'jun', doseText: '6g', sortOrder: 0),
        FormulaItemInput(herbId: chuanNiuXi.id, herbName: chuanNiuXi.nameCn, role: 'chen', doseText: '9g', sortOrder: 1),
      ],
    ));
    final saved = await repo.getFormula(id);
    expect(saved!.items.map((e) => e.herbId), [zhigancao.id, chuanNiuXi.id]);
    expect(saved.items.map((e) => e.herbId), isNot(contains(gancao.id)));
    expect((await repo.getHerb(saved.items.first.herbId!))!.nameCn, '炙甘草');
    expect((await repo.getHerb(saved.items.last.herbId!))!.nameCn, '川牛膝');
    // 同一方可同时选入同组的“甘草 + 炙甘草”，而不是按 herb 名去重。
    final bothId = await repo.createFormula(FormulaInput(
      name: '同组两味测试方',
      items: [
        FormulaItemInput(herbId: gancao.id, herbName: gancao.nameCn, role: 'jun', doseText: '3g', sortOrder: 0),
        FormulaItemInput(herbId: zhigancao.id, herbName: zhigancao.nameCn, role: 'chen', doseText: '6g', sortOrder: 1),
      ],
    ));
    final both = await repo.getFormula(bothId);
    expect(both!.items.map((e) => e.herbId).toSet(), {gancao.id, zhigancao.id});
  });

  test('用户可新增独立分列条目并归属同组，可改回独立药材', () async {
    final parent = await herbNamed('甘草');
    final id = await repo.createHerb(HerbBasicInput(
      nameCn: '测试炮制甘草',
      effectRaw: '测试功效',
      variantKind: 'processed',
      parentId: parent.id,
      variantNote: '测试用独立条目',
    ));
    var created = (await repo.getHerb(id))!;
    expect(created.isProcessedVariant, isTrue);
    expect(created.parentName, '甘草');
    expect(created.variantNote, '测试用独立条目');
    expect((await repo.familyOf(parent.id)).map((h) => h.nameCn), contains('测试炮制甘草'));
    await repo.updateHerb(id, const HerbBasicInput(
      nameCn: '测试独立药材',
      variantKind: 'base',
    ));
    created = (await repo.getHerb(id))!;
    expect(created.variantKind, 'base');
    expect(created.parentId, isNull);
    expect((await repo.familyOf(parent.id)).map((h) => h.nameCn), isNot(contains('测试独立药材')));
    await repo.deleteHerb(id);
    expect(await repo.getHerb(id), isNull);
  });
}
