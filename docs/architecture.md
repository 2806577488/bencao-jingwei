# 本草经纬 · 架构与数据字典

本文记录从对话交接（14 张表 / 1 个视图 / 15 类枚举 / 未确证写 NULL / 炮制品维度 / 组内 OR 组间 AND）到可运行程序的落地方式，以及 v1.1 新增的**自动反佐、药库扩充、三焦清理、读方/配药台**。v1.4 的炮制品/地域品种分列见 [variant-split.md](variant-split.md)：它们在 v4 中成为独立 `herb` 行（`parent_id` / `variant_kind` / `variant_note`），旧 `proc_id` 仅兼容旧库；**v1.5 修正炮制规格误作别名的问题（制附子/黑顺片/白附片/炮附片/淡附片、红参独立成条；玄参↔元参才是真别名）**。v1.5 的方剂库扩充与派生识别见 [formula-expansion.md](formula-expansion.md)：**118 首内置方（含 9 首现代研制方）、51 条显式派生边、纯 Dart 组成识别引擎**。建表原文见 [schema.sql](schema.sql)，示例数据见 [seed.sql](seed.sql)，数据核查见 [audit-report.md](audit-report.md)。

## 1. 分层

```text
UI (material_ui + 纸墨主题)
   │  只持有筛选状态（HerbFilter）与表单状态
   ▼
AppRepository                       AppDatabase (drift QueryExecutor)
   │  _hydrate：一次按 herb_id 批量取全部子表      │
   │  search：动态构建 WHERE，每组独立 EXISTS      ├─ Web：drift_flutter WasmDatabase
   │  compatCandidates：药性 AND 归经交集 AND 安全过滤 └─ 原生：drift_flutter NativeDatabase（文件持久化）
   ▼                                                 └─ 测试：NativeDatabase.memory()
SQLite: v1 的 14 表 + herb_fts + v_meridian + 3 triggers；v2 新增 formula / formula_item；v4 给 herb 增列 parent_id / variant_kind / variant_note（不新增表）；v5 新增 formula_derivation，并给 herb 增列 usage_text / caution_text / du_listed（药典用法、注意、是否明列毒性）
```

没有代码生成的表类：`AppDatabase` 直接使用 drift 的事务队列/执行器，所有业务 SQL 都集中在 `lib/data/repository.dart`，方便对照交接 DDL 审计。`AppDatabase.beforeOpen` 负责每次连接 `PRAGMA foreign_keys = ON`、按 `PRAGMA user_version` 分段建表（`schemaV1Statements` → `schemaV2Statements` → `schemaV4Statements` → `schemaV5Statements`）、空库时载入 `assets/seed/seed.json`。旧 v1 库升级到 v2 只新增方剂表并从 seed 补入内置方，保留用户药材与编辑。v3 不改 DDL。v4 的 ALTER 前会查 `PRAGMA table_info(herb)`，可幂等重跑。v5 的 herb 三列也先查 `table_info` 再 ALTER，并新建 `formula_derivation`（IF NOT EXISTS）；`previousVersion<5` 时对非 pristine 旧库执行 `assets/seed/v5_additions.json`：按名称幂等追加新 herb 规格（制附子/黑顺片/白附片/炮附片/淡附片/红参）、修正旧别名、填充 361 味药典用法/85 味注意与毒性明列标记、追加 90 首新方剂、818 条组成和 51 条派生边；**不清空用户自拟方/编辑**。未改动的旧示例库（403 或 441 条内置药、无自定义药、无自拟方）直接重载新种子。旧库残留的 `proc_id` 不再参与 search/筛选/药性聚合（repository 的 `proc_id IS NULL` 与 `HerbData.own*` 过滤），只在档案的兼容卡片显示。

## 2. 表与字段

### 2.1 主表（4）

| 表 | 字段 | 说明 |
|---|---|---|
| `ref` | `id`, `title`, `author`, `era`, `note` | 文献出处；前 4 条为旧“示例整理”，第 5 条为第三方教材知识库来源，第 6 条为《中国药典》2020 年版一部在线摘录核对 |
| `herb` | `id`, `name_cn UNIQUE`, `latin`, `family`, `part`, `is_guide`, `effect_raw`, `indication_raw`, `parent_id`, `variant_kind`, `variant_note` | `is_guide`：NULL 未确证 / 0 否 / 1 有记载；`*_raw` 保留整句供 FTS 兜底；v4 的 `parent_id` 指向同组药材（可多层），`variant_kind` ∈ base/processed/origin，`variant_note` 是功效差异说明 |
| `herb_alias` | `herb_id`, `alias`, PK(`herb_id`,`alias`) | SQLite 无数组类型，别名拆表 |
| `herb_proc` | `id`, `herb_id`, `proc_name`, `note`, UNIQUE(`herb_id`,`proc_name`) | 旧版炮制品维度，仅保留兼容旧库；新种子 0 行，炮制品/地域品种在 v4 是独立 `herb` 行 |

### 2.2 药性（3）与作用定位（1）

| 表 | 字段 | 说明 |
|---|---|---|
| `tag_dict` | `code PK`, `cat`, `label`, `kind`, `ref_id` | 14 类药性枚举（见 §4）；`kind` 内置统一为 `enum` |
| `herb_tag` | `id`, `herb_id`, `proc_id`, `code`, `lv`, `ref_id`, `quote`, `conf` | 多值 + 出处 + 置信度；`conf ∈ high/mid/low`，`lv` 可空或 0–3 |
| `herb_locus` | `id`, `herb_id`, `proc_id`, `sys`, `code`, `ref_id`, `quote` | 一个表容纳 5 套独立坐标；归经只存脏腑名 |
| `meridian_map` | `zangfu PK`, `meridian` | 12 条脏腑 → 经脉全称映射；`v_meridian` 供按经脉查 |

### 2.3 功效（2）

| 表 | 字段 | 说明 |
|---|---|---|
| `effect_dict` | `code PK`, `label`, `cat`, `ref_id` | `label` 是规范功效短语（如“清热燥湿”）；`cat` 是大类（如“清热”） |
| `herb_effect` | `id`, `herb_id`, `proc_id`, `code`, `lv DEFAULT 0`, `ref_id`, `quote`, `conf` | `lv`：3 主用 / 2 常用 / 1 兼用 / 0 未分级 |

“清肺热”不由字段直接存储，而由 `effect_dict.cat = 清热` + `herb_locus(jingluo=肺)` 组合得出；医生仍需看原文主治判断是否“长于清肺热”。

### 2.4 关系（5）

| 表 | 字段 | 说明 |
|---|---|---|
| `guiding` | `id`, `herb_id`, `proc_id`, `role`, `kind`, `target`, `target_sys`, `dir`, `ref_id`, `quote` | `role ∈ yinjing/shiyao/yaoyin`；`kind ∈ jingluo/fangwei/NULL`；`dir ∈ up/down/direct/carrier`；归经靶向填 `target` 与 `target_sys='jingluo'`，方向型 `target=NULL`，只读 `dir` |
| `herb_rel` | `id`, `a_id`, `b_id`, `rel`, `ref_id`, `quote`, UNIQUE(`a_id`,`b_id`,`rel`), CHECK(`a_id<>b_id`) | `rel ∈ xiangxu/xiangshi/xiangwei/xiangsha/xiangwu/fan/jiuwei`，方向语义：`a → b` |
| `bingji_dict` | `code PK`, `label`, `cat`, `ref_id` | 病机是病理状态，不是定位或功效；初始骨架 7 类，可新增类别 |
| `herb_bingji` | `herb_id`, `code`, `lv`, `quote`, PK(`herb_id`,`code`) | 病机与药材关联；同一病机重复保存为更新权重/摘录 |
| `herb_fts` | `herb_id UNINDEXED`, `name_cn`, `effect_text`, `indication`, `tokenize='trigram'` | 虚拟 FTS5 表，不参与外键；由 3 个触发器与 `herb` 同步 |

### 2.5 方剂表（v2 新增）

| 表 | 字段 | 说明 |
|---|---|---|
| `formula` | `id`, `name UNIQUE`, `alias`, `source`, `category`, `function_text`, `indication_text`, `usage_text`, `analysis_text`, `modification_text`, `caution_text`, `mnemonic`, `is_builtin`, `created_at`, `updated_at` | 内置 118 首 `is_builtin=1`，只读；用户「我的方」`is_builtin=0`，可增改删；`alias` 以 `底方：某方` 记录自拟方来源底方 |
| `formula_item` | `id`, `formula_id → formula ON DELETE CASCADE`, `herb_id → herb ON DELETE SET NULL`, `herb_name`, `role CHECK(jun/chen/zuo/shi/add)`, `dose_text`, `sort_order`, `note` | 每味药的君臣佐使/加减角色、参考量与备注；`herb_name` 在删除药材后仍保留。索引 `ix_formula_item_formula`、`ix_formula_item_herb` |
| `formula_derivation`（v5） | `id`, `parent_id → formula ON DELETE CASCADE`, `child_id → formula ON DELETE CASCADE`, `relation CHECK(add/remove/modify/merge/derive/modern/same)`, `note`, `source`, UNIQUE(parent_id, child_id, relation), CHECK(parent_id<>child_id) | 内置方之间的显式派生/渊源边（51 条）；`parent_id` 是底方，`child_id` 为派生方；只保存有来源的显式关系。仅凭组成算出的相似关系在 Dart 中实时计算，不写库（自拟方也可识别）。 |

配药台未保存的草稿只存在 `AppState.formulaDraft`（内存），切页不丢；「存为我的方」才写库。内置方不可直接修改或删除（Repository 强制拒绝），只能复制进配药台另存。恢复示例库会同时清空 `formula_derivation` / `formula_item` / `formula` 并重新灌入 118 首内置方、818 条组成与 51 条派生边。组成识别与显式谱系合成见 `lib/data/formula_derivation.dart` / `formula_lineage.dart`；读方页 `FormulaLineageSection` 区分「资料所载」与「组成自动识别」。

### 2.6 索引、视图、触发器

与交接基本一致：

- `ux_tag(herb_id, IFNULL(proc_id,-1), code, IFNULL(ref_id,-1))`、`ux_locus(... sys, code ...)`、`ux_effect(... code ...)`：避免 SQLite 把 NULL 当作彼此不等导致重复。
- `ux_guide(herb_id, IFNULL(proc_id,-1), role, IFNULL(target,''))`。
- `ix_tag_herb`, `ix_tag_code`, `ix_locus_herb`, `ix_locus_sys`, `ix_effect_herb`, `ix_effect_code`, `ix_rel_a`, `ix_bingji` 同交接。
- 额外为界面删除/查询加的非功能性索引：`ix_rel_b`, `ix_guiding_herb`, `ix_proc_herb`, `ix_alias_alias`。
- `v_meridian`：`herb_locus(sys='jingluo') JOIN meridian_map`。
- 额外 3 个触发器：`trg_herb_fts_ai` / `trg_herb_fts_au` / `trg_herb_fts_ad`，保持 FTS 与 `herb` 的新增、修改、删除一致（含改名、原文更新）。
- 外键增加 `ON DELETE CASCADE`：删药材时可干净清理子表并触发 FTS 删除；删炮制品只删挂在它名下的分项证据；`herb_rel` 两端删除都会级联清理。未引用字典/文献仍受外键阻止删除。

### 2.7 每连接 / 打开设置

- `PRAGMA foreign_keys = ON`：在 `_AppDatabaseUser.beforeOpen` 每个连接执行一次。
- `PRAGMA user_version`：当前为 5。`version<1` 建 v1、`version<2` 建 v2、`version<4` 时补 v4 的 herb 列/索引（列已存在则跳过）、`version<5` 执行 v5 的 `CREATE TABLE IF NOT EXISTS formula_derivation` 及索引；空 `herb` 表加载完整 seed；`previousVersion<5` 时，未改动的 403/441 条示例库自动重载新 seed（447 条、118 方）；有自定义数据时不重置：`previousVersion<4` 先跑 v4 additions，随后跑 `v5_additions.json`（含草药规格/别名修正、新方剂、组成、派生边）。旧 `herb_proc` 分项保留在兼容卡片。完整说明见 [variant-split.md](variant-split.md) 与 [formula-expansion.md](formula-expansion.md)。
- `PRAGMA journal_mode = WAL` 未写死：Web 的 WASM 持久化层自选 VFS；原生若需要可在自己的连接层开启。
- 所有写入通过 drift 的串行事务队列；多步操作（新建/更新药材及别名、恢复示例库）在事务内完成。

## 3. 枚举与取值

### 3.1 `tag_dict.cat`（14 类，47 个种子标签）

| cat | 标签 |
|---|---|
| `qi` 四气 | 寒 / 热 / 温 / 凉 / 平 |
| `wei` 五味 | 酸 / 苦 / 甘 / 辛 / 咸 / 淡 / 涩 |
| `du` 毒性 | 无毒 / 小毒 / 有毒 / 大毒 |
| `zoushou` 走守 | 走而不守 / 守而不走 / 能走能守 / 守中有走 |
| `gangrou` 刚柔 | 刚 / 柔 |
| `dongjing` 动静 | 动 / 静 |
| `huanji` 缓急 | 缓 / 急 |
| `qingzhuo` 清浊 | 清 / 浊 |
| `houbo` 厚薄 | 厚 / 薄 |
| `dingzoupo` 定走破 | 定 / 走 / 破 |
| `li` 力 | 宣 / 通 / 补 / 泻 / 渗 / 敛 / 散 |
| `zaorun` 燥润 | 燥 / 润 |
| `qingzhong` 轻重 | 轻 / 重 |
| `huanigan` 滑腻干 | 滑 / 腻 / 干 |

种子库中实际有药材关联的扩展标签：走守（生姜走而不守；黄芩、黄连、白术守而不走；苍术走而不守；大黄分项生大黄走而不守；干姜能走能守、炮姜守而不走）、燥润、刚柔（苍术刚、熟地黄柔）、轻重（桔梗轻、龙骨重）；其余“药母八法”细目保留字典空位，筛选面板灰显，用户可在药材详情补录并附出处/置信度。

### 3.2 作用定位 `herb_locus.sys`

| sys | 取值 |
|---|---|
| `jingluo` | 肺 / 大肠 / 胃 / 脾 / 心 / 小肠 / 膀胱 / 肾 / 心包 / 胆 / 肝 / 三焦经（经脉全称由 `meridian_map` 映射，不重复存） |
| `sanjiao` | 上焦 / 中焦 / 下焦（字典保留供手动录入；**种子 0 条**，不可由归经反推；辨证取药按对应的脏腑归经 + 病机/功效筛选）。`guided_page.dart` 的下焦选项：肝肾；膀胱与肠道（膀胱、大肠、小肠）；胞宫（女子胞）。胞宫无独立归经，检索入口用肝、脾、肾关联归经 + 妇科常用功效/病机，并在说明中写明是近似入口，不声称专属归属。 |
| `weiqiyingxue` | 卫 / 气 / 营 / 血 |
| `qixue` | 气分 / 血分 |
| `biaoli` | 表 / 里 |

### 3.3 其他

- `guiding.role`：`yinjing` 引经报使 / `shiyao` 使药 / `yaoyin` 药引
- `guiding.kind`：`jingluo` 归经靶向 / `fangwei` 方位趋向 / NULL 未注明
- `guiding.dir`：`up` 上行 / `down` 下行 / `direct` 直达病所 / `carrier` 载药
- `herb_rel.rel`：`xiangxu` 相须 / `xiangshi` 相使 / `xiangwei` 相畏 / `xiangsha` 相杀 / `xiangwu` 相恶 / `fan` 相反（十八反） / `jiuwei` 十九畏
- `bingji_dict.cat` 初始：郁 / 滞 / 堵 / 湿 / 痰 / 瘀 / 积（可在界面新增其他类别）
- `conf`：`high` 高 / `mid` 中 / `low` 低
- `effect_dict.cat` v1.5 起为 583 个功效短语（v1.3 的 577 + v1.4 分列新增 6 个 + v1.5 新增“温肾暖脾”“益气摄血”），18 个大类：清热 / 解表 / 补虚 / 温里 / 祛湿 / 理气 / 活血 / 化痰止咳 / 安神 / 平肝息风 / 开窍 / 收涩 / 泻下 / 消食 / 祛风湿 / 止血 / 驱虫 / 其他（旧标签类别优先沿用；药典新词条按章节多数票归类，此外对“宁心、开窍、解痉、通淋”等语义明确词加了小范围人工类别覆盖，可由用户扩充词条与类别）

## 4. 查询语义（界面 = SQL）

`AppRepository.search(HerbFilter)` 动态拼 `WHERE`，每条条件都是一个独立 `EXISTS(...)` 以顶层 `AND` 连接；同一条件内部用 `IN (...)` 即 OR。

| 筛选组 | SQL 核心 | 界面行为 |
|---|---|---|
| 文本关键词 | `LIKE '%escaped%'`（`\` 转义 `% _`）覆盖药名 / 拉丁 / 科属 / 功效原文 / 主治 / 别名 / 功效词条 / 病机；字符数 ≥3 时并列 `herb_fts MATCH '"phrase"'` | 拼音/英文不转；2 字中文走 LIKE，3 字以上同时利用三元组全文索引 |
| 功效 | `EXISTS (herb_effect JOIN effect_dict WHERE code IN (...) OR cat IN (...))` | 大类与精确短语互斥切换；清热 + 归肺经 → 49 |
| 每个定位体系 `sys` | 默认 `EXISTS (herb_locus WHERE sys=? AND code IN (...))`；勾选“全部命中”时用 `COUNT(DISTINCT code) = n` 子查询 | 归经与三焦同时选 = AND；同体系多选 = OR；可切换全选交集 |
| 每个药性类别 `cat` | `EXISTS (herb_tag WHERE code IN (该类别所选 codes))` | 不限制 proc，因此分项“生大黄走而不守 / 炮姜守而不走”可被检索到；不同类别的药性为 AND（温/热组 AND 燥组 = 温燥） |
| 病机 | `EXISTS (herb_bingji WHERE code IN (...))` | 多选取任一；病机不与功效合并 |
| 引导关系 | `EXISTS (guiding WHERE role IN (...) AND (去向条件))`；去向 = `target IN (...)` 或 `dir IN (...)` | `target` 选上焦脏腑（肺/心/心包）且开启“计入方向型”时，`dir='up'` 也命中；选肾/膀胱/大肠/小肠时计入 `dir='down'`；可关闭，得 0/1 纯方向型精确匹配 |

排序：

- `smart` 综合相关度：命中功效按 `lv>0 ? lv*20+5 : 15`、命中病机按 `lv*14+4`，加 `rankingWeight×2` 与引导少量加分；
- `weight` 排序：药材去重功效的最大 lv 之和（`rankingWeight`：未分级按较低中性档 1 只参与排序，不显示成已分级；旧主用/常用仍可压过大量未分级新药）降序；
- `name` 药名 Unicode 升序（未引入拼音库）。

反佐 `compatCandidates`：

1. 将模板标签名映射为 `tag_dict.code`（如温/热 → `qi_wen`,`qi_re`；燥 → `zaorun_zao`）。
2. 用 `search` 查 `tags` 每组 AND（组内 OR）∧ `herb_locus.sys='jingluo'` 与主药 / 已勾选归经的 `IN` 交集。
3. 去掉主药本身。
4. 从主药双向关系中找到 `fan`（相反）/ `jiuwei`（十九畏）对象，将其从候选中剔除并在 `excludedByContraindication` 中列出药名。示例：附子温燥同经本含半夏，但十八反剔除后剩 6 味。
5. 结果按 `compatFitScore = 共同归经数×100 + rankingWeight` 排序（`lib/data/compat_logic.dart`）；这只是检索契合度，不是临床排名。

自动反佐（v1.1）在 `lib/data/compat_logic.dart`，纯函数可测试：

- `autoCompatSuggestion(principal)`：主药只含寒/凉 → `coldMain`，默认 `warm_dry`（温/热 + 燥），同经无结果时退到 `warm`（温/热，不要求燥）；只含温/热 → `warmMain`，取 `cold`（寒/凉）；平性/混合/未录 → `neutral`，**明确不硬推**，仅沿用温燥 + 同经作参考。
- 页面选择主药后自动执行；只有点击「手动调整条件」或改模板/归经/自定义标签才进入手动模式；结果区顶部的答案卡会显示方向、理由、同经范围与前三味；平性用信息卡说明“不代表寒热相反”。
- 主药选择从旧的下拉框改为 441 条可搜索弹窗（`HerbPickerDialog`），因为长下拉已不适合全量库；分列条目标有「炮制品 / 地域·品种」并可按同组母名搜到。

## 5. 示例数据集与出处边界

`tool/build_seed.py` 的数据依次经过三层：

- 旧 95 味结构化 `H(...)` 卡片（旧基线，三焦全部清空）；
- `tool/rag_expand.py`：读取 `tool/source_data/rag_herbs_410.json`（399 味入药 + 11 排除），只新增旧库没有的 306 味（原低置信、待核），并手工补入 2 味：枳壳、**太子参**（`conf=mid`）；合计新增 308 味；
- **`tool/bopu_apply.py` + `tool/source_data/bopu_2020_facts.json`**（v1.3）：361 味匹配药典 2020 的药材，基础四气/五味/毒性/归经与功能、主治改用第 6 条药典出处；功效词条按药典功能句重建（旧同级标签仍保留原分级，药典不提供分级）；42 味未匹配药保持前两层来源、不标药典已核。v1.4 的 `tool/variants.py` 在 bopu_apply / rag_expand 之后运行：把原先合并入母药的天南星、何首乌恢复为生品自己的药典功能主治，再追加独立的分列条目并传播十八反/十九畏。详见 `docs/audit-report.md` 与 `docs/variant-split.md`。

编译产物：

- `assets/seed/seed.json`：16 条多行 INSERT 语句（含全部外键与 28 首方 + 165 条组成），App 首次启动逐条执行；
- `docs/seed.sql`：同一份数据的可读 SQL（BEGIN/COMMIT 包裹）；
- `docs/schema.sql`：从 `lib/data/schema.dart` 提取的 DDL。
- `lib/data/herb_classes.dart`：`build_seed.py` 从来源 chapter/section 生成的教材药类索引（v1.4 为 441 条，分列条目继承母药药类；缺项夏枯草/钩藤/枳壳/太子参手工归类）。配药台「按药类找」用它，`补气药` 严格按小节筛出 19 条（含炙甘草、炙黄芪、麸炒白术、炒白扁豆），不会仅凭“健脾/益气”字样把茯苓、苍术、陈皮算进去。

药典匹配的 361 味基础四气/五味/毒性/归经/功效引用第 6 条《中国药典》2020 年版一部（在线摘录核对），`conf=mid`；药典未匹配的 42 味保留第 1 条旧示例或第 5 条第三方教材知识库来源（`low`）。扩展药性标签（走守、燥润等）、病机、引导、药对、炮制品等药典没有的字段继续沿用旧证据（ref 1–4）；没有编造逐字古籍原句作为证据。界面中的用药边界提示是产品的一部分，不应移除。

内置统计（v1.5）：**447 条药材（401 独立/本品 + 41 炮制品 + 5 地域/品种；含干姜/熟地黄归组，及 v1.5 新增的附子 5 个炮制规格与红参）/ 0 条旧 herb_proc / 1624 药性证据 / 1121 定位证据（三焦 0）/ 1201 功效证据（583 条词条）/ 167 病机关联（25 词条）/ 8 引导记录 / 111 药对关系（含向炮制品传播的十八反/十九畏）/ 233 别名 / 6 文献 / 118 方剂 + 818 组成 + 51 派生边 / 62 个 Flutter 测试（原 34 + 24 派生识别 + 4 方剂谱系）**。原 v1.3 的 403/26/1468/1000/1112/577/13/214 统计与 361/42 药典核对口径见 `docs/audit-report.md` 与 git 历史。别名严格区分：玄参↔元参是真别名，制附子/黑顺片/白附片/炮附片/淡附片、红参等是独立炮制品，不是别名。

## 6. 编辑操作与约束反馈

- 药材基本信息：新建、编辑（药名唯一），别名以顿号/逗号/分号拆分去重，`is_guide` 三态下拉；
- 炮制品：新增；删除二次确认并说明分项证据一并移除；
- 药性 / 定位：新增、管理弹层逐条查看出处/置信度并删除；
- 功效：新增时选大类 → 短语，权重 0–3，炮制品 / 文献 / 摘录 / 置信度；
- 引导：角色 → 指向类型（未注明 / 归经靶向 / 方位趋向）→ 目标脏腑或方向；
- 病机：下拉 25 病机、权重、摘录；同病机 upsert；
- 药对关系：另一味药、七情/禁忌类型、文献、依据；
- 字典与文献：新增、改名/改类别、仅未引用时可删除；被引用时界面禁用删除并解释，数据库外键作为最终保护；`恢复示例库` 清空全部业务表后重新导入 seed，二次确认。
- 所有 Repository 错误转为中文 `RepositoryException`（唯一约束、外键、CHECK、NOT NULL 等），在对话框内就地显示或用 Snackbar 提示。
- 方剂：`listFormulas`（我的方排前）、`getFormula`、`createFormula`、`updateFormula`（内置方不可改）、`deleteFormula`（内置方不可删）、`resetDemoData`（连方剂一起恢复）。方名唯一；方中至少 1 味药。所有组成保存均在一个 drift 事务中完成。

## 7. 配药台 / 读方（v1.1–v1.2）

- `lib/ui/pages/formula_reader_page.dart`：读方双栏（>=1180px）或独立阅读页（窄屏）。`FormulaDetailBody` 共享；组成 tile 可点开 `HerbDetailPage`；「以此底方配药」调用 `FormulaDraft.fromFormula(editing:false)` → `AppState.openComposerWithDraft`。
- `lib/ui/pages/composer_page.dart`：配药台。读入草稿，逐味显示药性；`HerbPickerDialog` 搜索加药（重复药禁用；与反佐页共用）并可按教材药类筛选：药类 chip 来自 `herb_classes.dart`（补气药、补血药、补阴药、补阳药、清热药、利湿药、化湿药、理气药、活血药、化痰止咳药、安神药、解表药、温里药、收涩药、消食药、止血药、平肝息风药、祛风湿药、开窍药）；搜索词也可匹配章节/小节，所以输入“补气”即可筛出补气药；每行移除/调整（君/臣/佐/使/加减、用量文本、备注）；右侧（窄屏下方）“这味药的药性”与“方义速览”。选中药性卡显示**引经 / 使药 / 药引**（角色、引向脏腑及经脉全称或上/下方向、炮制分项、原文/出处；无记录时写“未确证 / 未收录”）；药味行与加药列表对有引导记载的药材显示“引经 / 有引经记载”徽标；方义速览另列方中引经/使药/药引。方义速览只做**按药味数**的寒凉/温热/平计数、归经覆盖、角色计数、引经药、相反/十九畏提示，**不做整体寒热定性**。
- 草稿只存内存（`AppState.formulaDraft`，并带 `composerRevision` 使新底方能重建页面），保存才写库。自定义方用 `FormulaDraft.savedFormulaId` 区分新建/更新；内置底方保存后生成新 id，之后再保存就更新这首「我的方」。保存后 `readerFormulaId=id`、`appState.bumpData()`，读方自动选中刚保存的方。
- 自拟方只复制底方的 `source/category` 和别名“底方：X”；不冒用原方功用/主治/方解（这些对加减后的方不成立），读方会提示“自拟方未填写，原方请参读底方”。底方功能/主治在配药台右栏可读。
- 配药台不校验剂量/煎服法，不做妊娠/肝肾功能等临床决策；所有按钮文案和页头都明确“不生成处方”。
- 药典为准：何首乌／制何首乌的性味归经与功能按《中国药典》2020 版一部（苦、甘、涩，微温；归肝、心、肾；未列小毒/有毒），`du` 不写小毒；`lib/data/herb_safety.dart` 单独保存国家药监局 2014 年肝损伤警示（不是药典毒性分类），配药台药性卡、药味行、加药列表和药材档案显示“肝损伤风险”。何首乌的生/制功能分项与主治按药典联用条目拆开。

## 8. Web 持久化与可复现验证

- 构建：`flutter build web --release --no-web-resources-cdn --no-wasm-dry-run`，`web/sqlite3.wasm`（来自 drift 2.36 附带的构建产物）与 `web/drift_worker.js` 随应用一起发布，CanvasKit 也打进 `build/web/canvaskit`，不依赖 CDN。
- `driftDatabase(name: 'bencao_jingwei', web: DriftWebOptions(...))`：本机 Edge 测试中数据在刷新后保留；v1.1 验证「麻黄汤 → 加萆薢 → 去桂枝 → 调量 → 存为我的方 → 读方可见 → 删除后 28 首」，底层由 drift 自动选择 IndexedDB/OPFS VFS。
- `SemanticsBinding.instance.ensureSemantics()` 在 `main()` 中开启，便于读屏与 Playwright 真实点击验证；Flutter Web 的 CanvasKit 渲染下不等于 DOM 文本，请以本机实际运行和 `flutter test` 为准。
- 原生 / 测试路径共用同一 `schema.dart`、`AppRepository`；`AppDatabase(injectedExecutor: NativeDatabase.memory())` 用于 `test/repository_test.dart` 的真实 SQLite 内存集成测试。
- 数据层没有引入网络、账号或 AI 依赖。未实现 CSV/JSON 备份恢复（后续可基于 repository 的导出/事务导入扩展）。
- 字体由 `tool/subset_fonts.py --source-dir <全量字体目录>` 重新裁剪至 7551 字（覆盖 萆薢、萹蓄、㿠白等新增用字）；全量可变字体来自 Google Fonts（Noto Serif/Sans SC，OFL 1.1），未随项目分发全量文件。
