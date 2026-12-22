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

  test('schema opens with the complete, labelled demo dataset', () async {
    final stats = await repo.stats();
    expect(stats.herbs, 447);
    // v4: 38 new rows + 干姜/熟地黄 relinked; v1.5: 5 附子 specs + 红参.
    expect(stats.variants, 46);
    expect(stats.effectTerms, 583);
    expect(stats.effectLinks, 1201);
    expect(stats.propertyLinks, 1624);
    expect(stats.bingjiTerms, 25);
    expect(stats.references, 6);
    expect(stats.guides, 8);
    final tables = await db.select("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'herb_fts_%'");
    expect(tables.length, 18); // 14 herb tables + herb_fts + formula/formula_item + formula_derivation
    final views = await db.select("SELECT name FROM sqlite_master WHERE type='view'");
    expect(views.single['name'], 'v_meridian');
    expect(await db.select('PRAGMA foreign_key_check'), isEmpty);
    expect((await repo.search(HerbFilter())).length, 447);
    final refs = await repo.refs();
    expect(refs.map((r) => r.title).join(), contains('示例整理'));
  });

  test('组合检索：清热 + 归肺经 = 56，且同一维度组内取并集', () async {
    final both = await repo.search(HerbFilter(effectCats: {'清热'}, loci: {'jingluo': {'肺'}}));
    expect(both.length, 56);
    final names = both.map((h) => h.nameCn).toSet();
    expect(names, containsAll(['黄芩', '鱼腥草', '地骨皮', '桑叶', '知母']));
    expect(names, isNot(contains('人参')));
    expect(both.every((h) => h.organs.contains('肺')), isTrue);
    expect(both.every((h) => h.distinctEffects.any((e) => e.cat == '清热')), isTrue);
    final effectOnly = await repo.search(HerbFilter(effectCats: {'清热'}));
    expect(effectOnly.length, 143);
    // Same group: 肺 OR 脾; different group (功效): AND.
    final anyOrgan = await repo.search(HerbFilter(loci: {'jingluo': {'肺', '脾'}}));
    final allOrgans = await repo.search(HerbFilter(loci: {'jingluo': {'肺', '脾'}}, locusAll: {'jingluo'}));
    expect(allOrgans.length, lessThan(anyOrgan.length));
    expect(allOrgans.every((h) => h.organs.contains('肺') && h.organs.contains('脾')), isTrue);
    expect(anyOrgan.any((h) => h.organs.contains('肺') && !h.organs.contains('脾')), isTrue);
  });

  test('功效短语、药性、炮制品维度与关键词检索', () async {
    final effects = await repo.effectDict();
    final dampHeat = effects.firstWhere((e) => e.label == '清热燥湿');
    final byPhrase = await repo.search(HerbFilter(effectCodes: {dampHeat.code}));
    final names = byPhrase.map((h) => h.nameCn).toSet();
    expect(names, containsAll(['黄芩', '黄连', '黄柏', '龙胆']));
    expect(names, isNot(contains('石膏')));
    expect(byPhrase.length, lessThan(10));

    // 药性选择命中的是大黄本品自己的标签（v4：炮制品已独立成条，不再挂在 proc_id 下）。
    final zoushou = await repo.search(HerbFilter(tags: {'zoushou': {'zoushou_zou_bushou'}}));
    expect(zoushou.map((h) => h.nameCn), contains('大黄'));
    final dahuang = await herbNamed('大黄');
    expect(dahuang.tags.any((t) => t.label == '走而不守' && t.procId == null), isTrue);

    // 2 chars use LIKE; 3+ chars also go through FTS trigram; wildcard input is escaped.
    expect((await repo.search(HerbFilter(query: '黄芩'))).map((h) => h.nameCn), contains('黄芩'));
    expect((await repo.search(HerbFilter(query: '枯芩'))).map((h) => h.nameCn), contains('黄芩')); // alias
    expect((await repo.search(HerbFilter(query: 'Scutellaria'))).map((h) => h.nameCn), contains('黄芩'));
    expect((await repo.search(HerbFilter(query: '肺热咳'))).map((h) => h.nameCn), contains('黄芩'));
    expect((await repo.search(HerbFilter(query: '%'))), isEmpty);
    expect((await repo.search(HerbFilter(query: '不存在的关键词'))), isEmpty);
    final bingji = await repo.bingjiDict();
    final ganyu = bingji.firstWhere((b) => b.label == '肝郁气滞');
    final byBingji = await repo.search(HerbFilter(bingjiCodes: {ganyu.code}));
    expect(byBingji.map((h) => h.nameCn), containsAll(['柴胡', '香附', '郁金', '青皮']));
  });

  test('引导关系独立检索：引到肺含方向型上行，下行方向型需显式计入', () async {
    final byTarget = await repo.search(HerbFilter(guideRoles: {'yinjing'}, guideTargets: {'肺'}));
    expect(byTarget.map((h) => h.nameCn), ['桔梗']);
    final byDir = await repo.search(HerbFilter(guideRoles: {'yinjing'}, guideDirs: {'up'}));
    expect(byDir.map((h) => h.nameCn), contains('桔梗'));
    final kidneyDir = await repo.search(HerbFilter(guideRoles: {'yinjing'}, guideTargets: {'肾'}));
    expect(kidneyDir.map((h) => h.nameCn), contains('牛膝')); // 引药下行 as directional guide
    final kidneyStrict = await repo.search(HerbFilter(guideRoles: {'yinjing'}, guideTargets: {'肾'}, includeDirectionalGuides: false));
    expect(kidneyStrict.map((h) => h.nameCn), isNot(contains('牛膝')));
    final jieGeng = await herbNamed('桔梗');
    expect(jieGeng.guides.length, 2);
    expect(jieGeng.guides.map((g) => '${g.role}/${g.kind}/${g.target}/${g.dir}'),
        containsAll(['yinjing/jingluo/肺/null', 'yinjing/fangwei/null/up']));
    // 归经 ≠ 引经：黄芩没有 guiding 记录，也不能通过走守推导。
    final huangqin = await herbNamed('黄芩');
    expect(huangqin.guides, isEmpty);
    expect(huangqin.isGuide, isNull);
  });

  test('反佐候选：药性模板 AND 共同归经，排除相反/十九畏并显示炮制标签', () async {
    final tags = await repo.tagDict();
    final codes = warmDryCodes(tags);
    final huangqin = await herbNamed('黄芩');
    final matches = await repo.compatCandidates(principal: huangqin, tagCodes: codes);
    expect(matches.items.map((h) => h.nameCn).toSet(), {'干姜', '吴茱萸', '陈皮', '厚朴', '苍术', '半夏', '天南星', '芥子'});
    expect(matches.excludedByContraindication, isEmpty);
    final fuzi = await herbNamed('附子');
    final fuziMatches = await repo.compatCandidates(principal: fuzi, tagCodes: codes);
    expect(fuziMatches.items.map((h) => h.nameCn), isNot(contains('半夏')));
    expect(fuziMatches.items.length, 6);
    expect(fuziMatches.excludedByContraindication, ['半夏']);
    // 十八反也随分列条目保留：法半夏、清半夏、姜半夏都与附子相反，
    // 即使它们没有历史“温燥”标签而没进入这个候选集合。
    for (final variantName in ['清半夏', '姜半夏', '法半夏']) {
      final variant = await herbNamed(variantName);
      expect(
        variant.relations.any((r) => r.isContraindicated && r.otherId(variant.id) == fuzi.id),
        isTrue,
        reason: '$variantName 应保留附子相反关系',
      );
    }
    // v4：干姜与炮姜是两条独立 herb，各自有自己的标签与功效。
    final ganjiang = await herbNamed('干姜');
    final paojiang = await herbNamed('炮姜');
    expect(ganjiang.isProcessedVariant, isTrue);
    expect(ganjiang.parentName, '生姜');
    expect(paojiang.isProcessedVariant, isTrue);
    expect(paojiang.parentName, '干姜');
    expect(paojiang.id, isNot(ganjiang.id));
    expect(ganjiang.procs, isEmpty);
    expect(ganjiang.tags.any((t) => t.label == '能走能守' && t.procId == null), isTrue);
    expect(ganjiang.effects.any((e) => e.label == '温经止血'), isFalse);
    expect(paojiang.tags.any((t) => t.label == '守而不走' && t.procId == null), isTrue);
    expect(paojiang.effects.any((e) => e.label == '温经止血'), isTrue);
  });

  test('CRUD：药材、证据、分项级联、唯一约束、别名与关系', () async {
    final effects = await repo.effectDict();
    final e1 = effects.firstWhere((e) => e.label == '补血活血').code;
    final e2 = effects.firstWhere((e) => e.label == '补气升阳').code;
    final id = await repo.createHerb(const HerbBasicInput(
      nameCn: '测试药材',
      latin: 'Testus herba',
      family: '测试科',
      part: '根',
      aliases: ['测一', '测二'],
      effectRaw: '补血，补气升阳。',
      indicationRaw: '测试用途。',
    ));
    expect(id, greaterThan(403));
    await expectLater(repo.createHerb(const HerbBasicInput(nameCn: '测试药材')), throwsA(isA<RepositoryException>()));
    await repo.addProc(id, '制测试', '分项测试');
    final procId = (await repo.getHerb(id))!.procs.single.id;
    await repo.addTag(herbId: id, code: 'qi_wen', procId: procId, refId: 1, quote: '温', conf: 'low');
    await expectLater(repo.addTag(herbId: id, code: 'qi_wen', procId: procId, refId: 1), throwsA(isA<RepositoryException>()));
    await repo.addLocus(herbId: id, sys: 'jingluo', code: '肺');
    await expectLater(repo.addLocus(herbId: id, sys: 'jingluo', code: '肺'), throwsA(isA<RepositoryException>()));
    await repo.addEffect(herbId: id, code: e1, lv: 3, refId: 1, conf: 'high');
    await expectLater(repo.addEffect(herbId: id, code: e1, lv: 2, refId: 1), throwsA(isA<RepositoryException>()));
    await repo.addEffect(herbId: id, code: e2, lv: 2, procId: procId);
    await repo.addGuiding(herbId: id, role: 'yinjing', kind: 'jingluo', target: '肺', refId: 3, quote: '测试引经');
    await repo.upsertHerbBingji(herbId: id, code: 'bj_001', lv: 2, quote: '初录');
    await repo.upsertHerbBingji(herbId: id, code: 'bj_001', lv: 3, quote: '更新');

    final other = await herbNamed('黄芩');
    await repo.addRelation(aId: id, bId: other.id, rel: 'xiangwu', refId: 4, quote: '测试');
    await expectLater(repo.addRelation(aId: id, bId: other.id, rel: 'xiangwu'), throwsA(isA<RepositoryException>()));
    await expectLater(repo.addRelation(aId: id, bId: id, rel: 'xiangwu'), throwsA(isA<RepositoryException>()));

    await repo.updateHerb(id, const HerbBasicInput(
      nameCn: '测试药材', aliases: ['改名别名'], isGuide: 1, effectRaw: '补血，补气升阳。', indicationRaw: '更新用途。',
    ));
    var h = (await repo.getHerb(id))!;
    expect(h.aliases, ['改名别名']);
    expect(h.isGuide, 1);
    expect(h.effects.any((e) => e.label == '补气升阳' && e.procName == '制测试'), isTrue);
    expect(h.bingji.single.lv, 3);
    expect((await repo.search(HerbFilter(query: '改名别名'))).map((e) => e.nameCn), ['测试药材']);
    expect((await repo.getHerb(other.id))!.relations.any((r) => r.otherId(other.id) == id), isTrue);

    // Deleting a processed product removes only its scoped evidence.
    await repo.deleteProc(procId);
    h = (await repo.getHerb(id))!;
    expect(h.effects.any((e) => e.label == '补气升阳'), isFalse);
    expect(h.effects.any((e) => e.label == '补血活血'), isTrue);
    expect(h.tags, isEmpty);

    await repo.deleteHerb(id);
    expect(await repo.getHerb(id), isNull);
    expect((await repo.search(HerbFilter(query: '测试药材'))), isEmpty);
    expect((await repo.getHerb(other.id))!.relations.any((r) => r.otherId(other.id) == id), isFalse);
    expect((await repo.stats()).herbs, 447);
  });

  test('字典与文献 CRUD、被引用保护与恢复示例库', () async {
    final tagCode = await repo.addTagDict(cat: 'qi', label: '微温');
    await expectLater(repo.addTagDict(cat: 'qi', label: '微温'), throwsA(isA<RepositoryException>()));
    var tags = await repo.tagDict();
    expect(tags.where((t) => t.code == tagCode).single.label, '微温');
    await repo.updateTagDict(tagCode, cat: 'qi', label: '微温（改）');
    tags = await repo.tagDict();
    expect(tags.where((t) => t.code == tagCode).single.label, '微温（改）');
    await expectLater(repo.deleteTagDict('qi_han'), throwsA(isA<RepositoryException>()));
    await repo.deleteTagDict(tagCode);

    final effCode = await repo.addEffectDict(cat: '测试类', label: '测试功效');
    await expectLater(repo.addEffectDict(cat: '测试类', label: '测试功效'), throwsA(isA<RepositoryException>()));
    await repo.updateEffectDict(effCode, cat: '测试类2', label: '测试功效2');
    expect((await repo.effectDict()).where((e) => e.code == effCode).single.label, '测试功效2');
    await expectLater(repo.deleteEffectDict((await repo.effectDict()).firstWhere((e) => e.label == '清热燥湿').code), throwsA(isA<RepositoryException>()));
    await repo.deleteEffectDict(effCode);

    final bjCode = await repo.addBingjiDict(cat: '郁', label: '测试病机');
    await repo.updateBingjiDict(bjCode, cat: '郁', label: '测试病机2');
    expect((await repo.bingjiDict()).where((e) => e.code == bjCode).single.label, '测试病机2');
    await expectLater(repo.deleteBingjiDict('bj_001'), throwsA(isA<RepositoryException>()));
    await repo.deleteBingjiDict(bjCode);

    final refId = await repo.addRef(title: '测试文献', author: '测试作者', era: '2026', note: '仅测试');
    await repo.updateRef(refId, title: '测试文献（改）', author: '作者', era: '2026', note: null);
    expect((await repo.refs()).firstWhere((r) => r.id == refId).title, '测试文献（改）');
    await expectLater(repo.deleteRef(1), throwsA(isA<RepositoryException>()));
    await repo.deleteRef(refId);

    await repo.createHerb(const HerbBasicInput(nameCn: '会被恢复清除的药材'));
    expect((await repo.stats()).herbs, 448);
    await repo.resetDemoData();
    expect((await repo.stats()).herbs, 447);
    expect(await repo.search(HerbFilter(query: '会被恢复清除的药材')), isEmpty);
    expect((await repo.tagDict()).any((t) => t.label == '微温（改）'), isFalse);
  });
}
