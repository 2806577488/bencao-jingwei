import 'dart:io';

import 'package:bencao_jingwei/data/database.dart';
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

  tearDown(() async => db.close());

  Future<HerbData> herbNamed(String name) async {
    final hits = await repo.search(HerbFilter(query: name));
    return hits.firstWhere((h) => h.nameCn == name);
  }

  test('药典 2020 为准：第 6 条来源用于 361 味；未收载的保留旧来源', () async {
    final refs = await repo.refs();
    expect(refs.length, 6);
    expect(refs.last.title, contains('中国药典'));
    expect(refs.last.note, contains('361'));
    final huangqin = await herbNamed('黄芩');
    expect(huangqin.tags.where((t) => t.cat == 'qi').single.refId, 6);
    expect(huangqin.loci.where((l) => l.sys == 'jingluo').every((l) => l.refId == 6), isTrue);
    expect(huangqin.effects.every((e) => e.refId == 6), isTrue);
    // 42 味药典目录未匹配：继续保留教材知识库/旧示例来源，不冒充药典。
    final huxiang = await herbNamed('胡荽');
    expect(huxiang.tags.where((t) => t.cat == 'qi').single.refId, isNot(6));
    expect((await repo.search(HerbFilter(query: '胡荽'))).single.nameCn, '胡荽');
  });

  test('药典更正：性味归经、毒性与功能主治逐项采用 2020 版', () async {
    final mahuang = await herbNamed('麻黄');
    expect(mahuang.effectRaw, '发汗散寒，宣肺平喘，利水消肿');
    expect(mahuang.indicationRaw, startsWith('用于风寒感冒'));
    expect(mahuang.distinctEffects.map((e) => e.label), contains('发汗散寒'));

    final fuling = await herbNamed('茯苓');
    expect(fuling.organs.toSet(), {'心', '肺', '脾', '肾'});
    expect(fuling.distinctEffects.map((e) => e.label), containsAll(['利水渗湿', '健脾', '宁心']));
    expect(fuling.distinctEffects.firstWhere((e) => e.label == '宁心').cat, '安神');

    final bingpian = await herbNamed('冰片');
    expect(bingpian.qiLabels, ['寒']);
    expect(bingpian.organs.toSet(), {'心', '脾', '肺'});
    expect(bingpian.effectRaw, '开窍醒神，清热止痛');

    final shengdihuang = await herbNamed('生地黄');
    expect(shengdihuang.weiLabels, ['甘']);
    expect(shengdihuang.effectRaw, '清热凉血，养阴生津');
    expect(shengdihuang.indicationRaw, contains('热入营血'));

    // v4: 天南星生品只外用散结消肿；内服功效归到独立的制天南星条。
    final tiannanxing = await herbNamed('天南星');
    expect(tiannanxing.effectRaw, '散结消肿');
    expect(tiannanxing.indicationRaw, contains('蛇虫咬伤'));
    final zhinanxing = await herbNamed('制天南星');
    expect(zhinanxing.effectRaw, '燥湿化痰，祛风止痉，散结消肿');
    expect(zhinanxing.indicationRaw, contains('顽痰咳嗽'));

    // Some high-impact corrections from the textbook-derived data:
    final sangshen = await herbNamed('桑椹');
    expect(sangshen.effectRaw, contains('滋阴补血'));
    final suoyang = await herbNamed('锁阳');
    expect(suoyang.effectRaw, '补肾阳，益精血，润肠通便');

    expect((await herbNamed('黄柏')).organs.toSet(), {'肾', '膀胱'});
    expect((await herbNamed('百合')).organs.toSet(), {'心', '肺'});
  });

  test('药典毒性更正：桃仁不列毒，香加皮/仙茅有毒，丁公藤小毒；何首乌仍需独立警示', () async {
    expect((await herbNamed('桃仁')).duLabels, ['无毒']);
    expect((await herbNamed('香加皮')).duLabels, contains('有毒'));
    expect((await herbNamed('仙茅')).duLabels, contains('有毒'));
    expect((await herbNamed('丁公藤')).duLabels, contains('小毒'));
    // 何首乌药典不列小毒；NMPA 肝损伤提示继续作为独立提示。
    final heshouwu = await herbNamed('何首乌');
    expect(heshouwu.duLabels, ['无毒']);
    expect(kHerbSafetyNotes['何首乌'], contains('肝损伤'));
    // v4: 生何首乌（何首乌条）与制何首乌是两条独立药材，不再拼在一段文字里。
    expect(heshouwu.effectRaw, '解毒，消痈，截疟，润肠通便');
    final zhi = await herbNamed('制何首乌');
    expect(zhi.effectRaw, contains('补肝肾'));
    expect(safetyNoteForHerb(zhi.nameCn, zhi.parentName), contains('肝损伤'));
  });

  test('v2→v3：未改动的示例库自动刷新为药典数据；有自拟方时保留旧数据不自动清空', () async {
    final dir = await Directory.systemTemp.createTemp('bencao_v3_migration_');
    try {
      final pristine = File('${dir.path}/pristine.sqlite');
      var fileDb = AppDatabase(injectedExecutor: NativeDatabase(pristine));
      await fileDb.open();
      var fileRepo = AppRepository(fileDb);
      expect((await fileRepo.search(HerbFilter(query: '麻黄'))).first.effectRaw,
          '发汗散寒，宣肺平喘，利水消肿');
      // Simulate a v1.2 database: remove v4 variant rows, restore the two
      // relinked rows, use old textbook text and user_version 2.
      await fileDb.executor.runCustom('DELETE FROM herb WHERE id > 403');
      await fileDb.executor.runCustom(
          "UPDATE herb SET variant_kind='base', parent_id=NULL, variant_note=NULL WHERE name_cn IN ('干姜','熟地黄')");
      await fileDb.executor.runCustom("UPDATE herb SET effect_raw = '旧版种子摘要' WHERE name_cn = '麻黄'");
      await fileDb.executor.runCustom('PRAGMA user_version = 2');
      await fileDb.close();

      fileDb = AppDatabase(injectedExecutor: NativeDatabase(pristine));
      await fileDb.open();
      fileRepo = AppRepository(fileDb);
      final refreshed = (await fileRepo.search(HerbFilter(query: '麻黄'))).first;
      expect(refreshed.effectRaw, '发汗散寒，宣肺平喘，利水消肿');
      expect((await fileRepo.stats()).herbs, 447);
      expect((await fileRepo.stats()).variants, 46);
      expect((await fileRepo.listFormulas()).length, 118);
      expect((await fileRepo.formulaDerivations()).length, 51);
      await fileDb.close();

      final custom = File('${dir.path}/custom.sqlite');
      fileDb = AppDatabase(injectedExecutor: NativeDatabase(custom));
      await fileDb.open();
      await fileDb.executor.runCustom(
          "INSERT INTO formula (name, is_builtin, created_at, updated_at) VALUES ('我的自拟方', 0, '2026-12-20', '2026-12-20')");
      await fileDb.executor.runCustom('DELETE FROM herb WHERE id > 403');
      await fileDb.executor.runCustom(
          "UPDATE herb SET variant_kind='base', parent_id=NULL, variant_note=NULL WHERE name_cn IN ('干姜','熟地黄')");
      await fileDb.executor.runCustom("UPDATE herb SET effect_raw = '旧版种子摘要' WHERE name_cn = '麻黄'");
      await fileDb.executor.runCustom('PRAGMA user_version = 3');
      await fileDb.close();

      fileDb = AppDatabase(injectedExecutor: NativeDatabase(custom));
      await fileDb.open();
      fileRepo = AppRepository(fileDb);
      // Custom content is preserved; variants are added by name without
      // wiping the user's saved formula or overwriting the user's herb text.
      expect((await fileRepo.search(HerbFilter(query: '麻黄'))).first.effectRaw, '旧版种子摘要');
      expect((await fileRepo.listFormulas()).map((f) => f.name), contains('我的自拟方'));
      expect((await fileRepo.stats()).herbs, 447);
      expect((await fileRepo.listFormulas()).length, 119); // 118 built-in + custom
      expect((await fileRepo.formulaDerivations()).length, 51);
      expect((await fileRepo.listFormulas()).any((f) => f.name == '我的自拟方'), isTrue);
      expect((await fileRepo.search(HerbFilter(query: '炙甘草'))).map((h) => h.nameCn), contains('炙甘草'));
      final gj = (await fileRepo.search(HerbFilter(query: '干姜'))).firstWhere((h) => h.nameCn == '干姜');
      expect(gj.parentName, '生姜');
      // 旧 v3/v4 库里把制附子/附片当作附子别名的记录必须清掉，并补齐独立炮制品。
      final fzAliases = (await fileRepo.search(HerbFilter(query: '附子'))).firstWhere((h) => h.nameCn == '附子').aliases;
      expect(fzAliases, isNot(contains('制附子')));
      expect(fzAliases, isNot(contains('附片')));
      expect((await fileRepo.search(HerbFilter(query: '黑顺片'))).map((h) => h.nameCn), contains('黑顺片'));
      expect((await fileRepo.search(HerbFilter(query: '元参'))).map((h) => h.nameCn), contains('玄参'));
      await fileDb.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
