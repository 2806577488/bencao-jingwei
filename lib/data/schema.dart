/// SQLite schema for 本草经纬.
///
/// The logical model follows the hand-off conversation:
///   14 herbology tables + 1 FTS5 virtual table + 1 view (v1)
///   2 formula tables (v2: 读方 / 配药台)
/// Three small triggers keep the FTS index in sync with `herb`.
/// Every statement is executed on each new connection after `PRAGMA foreign_keys = ON`.
/// v3 adds no DDL: it marks the 药典 2020 seed refresh.  A pristine v2 demo
/// database (same 403 herbs, no custom herb / saved formula) is re-seeded once
/// in AppDatabase.beforeOpen so the corrected Pharmacopoeia facts replace the
/// previous textbook facts.  Databases with custom herbs or formulas are left
/// untouched and can opt in through 文献与字典 → 恢复示例库.
///
/// v4 promotes processed products and region/species variants to first-class
/// `herb` rows.  `parent_id` groups related entries, `variant_kind` is one of
/// base / processed / origin and `variant_note` explains the difference.  The
/// legacy `herb_proc` table is kept for compatibility, but built-in data no
/// longer stores per-proc attributes there.
const int kSchemaVersion = 4;

const List<String> schemaV1Statements = [
  '''
CREATE TABLE ref (
  id     INTEGER PRIMARY KEY,
  title  TEXT NOT NULL,
  author TEXT,
  era    TEXT,
  note   TEXT
)''',
  '''
CREATE TABLE herb (
  id             INTEGER PRIMARY KEY,
  name_cn        TEXT NOT NULL UNIQUE,
  latin          TEXT,
  family         TEXT,
  part           TEXT,
  is_guide       INTEGER CHECK (is_guide IN (0, 1)),
  effect_raw     TEXT,
  indication_raw TEXT
)''',
  '''
CREATE TABLE herb_alias (
  herb_id INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  alias   TEXT NOT NULL,
  PRIMARY KEY (herb_id, alias)
)''',
  '''
CREATE TABLE herb_proc (
  id        INTEGER PRIMARY KEY,
  herb_id   INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  proc_name TEXT NOT NULL,
  note      TEXT,
  UNIQUE (herb_id, proc_name)
)''',
  '''
CREATE TABLE tag_dict (
  code   TEXT PRIMARY KEY,
  cat    TEXT NOT NULL,
  label  TEXT NOT NULL,
  kind   TEXT NOT NULL,
  ref_id INTEGER REFERENCES ref(id)
)''',
  '''
CREATE TABLE herb_tag (
  id      INTEGER PRIMARY KEY,
  herb_id INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  proc_id INTEGER REFERENCES herb_proc(id) ON DELETE CASCADE,
  code    TEXT NOT NULL REFERENCES tag_dict(code),
  lv      INTEGER CHECK (lv BETWEEN 0 AND 3),
  ref_id  INTEGER REFERENCES ref(id),
  quote   TEXT,
  conf    TEXT CHECK (conf IN ('high','mid','low'))
)''',
  '''
CREATE TABLE herb_locus (
  id      INTEGER PRIMARY KEY,
  herb_id INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  proc_id INTEGER REFERENCES herb_proc(id) ON DELETE CASCADE,
  sys     TEXT NOT NULL,
  code    TEXT NOT NULL,
  ref_id  INTEGER REFERENCES ref(id),
  quote   TEXT
)''',
  '''
CREATE TABLE effect_dict (
  code   TEXT PRIMARY KEY,
  label  TEXT NOT NULL,
  cat    TEXT NOT NULL,
  ref_id INTEGER REFERENCES ref(id)
)''',
  '''
CREATE TABLE herb_effect (
  id      INTEGER PRIMARY KEY,
  herb_id INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  proc_id INTEGER REFERENCES herb_proc(id) ON DELETE CASCADE,
  code    TEXT NOT NULL REFERENCES effect_dict(code),
  lv      INTEGER DEFAULT 0 CHECK (lv BETWEEN 0 AND 3),
  ref_id  INTEGER REFERENCES ref(id),
  quote   TEXT,
  conf    TEXT CHECK (conf IN ('high','mid','low'))
)''',
  '''
CREATE TABLE guiding (
  id         INTEGER PRIMARY KEY,
  herb_id    INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  proc_id    INTEGER REFERENCES herb_proc(id) ON DELETE CASCADE,
  role       TEXT NOT NULL CHECK (role IN ('yinjing','shiyao','yaoyin')),
  kind       TEXT CHECK (kind IN ('jingluo','fangwei')),
  target     TEXT,
  target_sys TEXT,
  dir        TEXT,
  ref_id     INTEGER REFERENCES ref(id),
  quote      TEXT
)''',
  '''
CREATE TABLE herb_rel (
  id     INTEGER PRIMARY KEY,
  a_id   INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  b_id   INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  rel    TEXT NOT NULL CHECK (rel IN ('xiangxu','xiangshi','xiangwei','xiangsha','xiangwu','fan','jiuwei')),
  ref_id INTEGER REFERENCES ref(id),
  quote  TEXT,
  UNIQUE (a_id, b_id, rel),
  CHECK (a_id <> b_id)
)''',
  '''
CREATE TABLE bingji_dict (
  code   TEXT PRIMARY KEY,
  label  TEXT NOT NULL,
  cat    TEXT NOT NULL,
  ref_id INTEGER REFERENCES ref(id)
)''',
  '''
CREATE TABLE herb_bingji (
  herb_id INTEGER NOT NULL REFERENCES herb(id) ON DELETE CASCADE,
  code    TEXT NOT NULL REFERENCES bingji_dict(code),
  lv      INTEGER DEFAULT 0 CHECK (lv BETWEEN 0 AND 3),
  quote   TEXT,
  PRIMARY KEY (herb_id, code)
)''',
  '''
CREATE TABLE meridian_map (
  zangfu   TEXT PRIMARY KEY,
  meridian TEXT NOT NULL
)''',
  '''
CREATE VIRTUAL TABLE herb_fts USING fts5(
  herb_id UNINDEXED,
  name_cn,
  effect_text,
  indication,
  tokenize='trigram'
)''',
  '''
CREATE UNIQUE INDEX ux_tag ON herb_tag(
  herb_id, IFNULL(proc_id,-1), code, IFNULL(ref_id,-1)
)''',
  'CREATE INDEX ix_tag_herb ON herb_tag(herb_id)',
  'CREATE INDEX ix_tag_code ON herb_tag(code)',
  '''
CREATE UNIQUE INDEX ux_locus ON herb_locus(
  herb_id, IFNULL(proc_id,-1), sys, code, IFNULL(ref_id,-1)
)''',
  'CREATE INDEX ix_locus_herb ON herb_locus(herb_id)',
  'CREATE INDEX ix_locus_sys ON herb_locus(sys, code)',
  '''
CREATE UNIQUE INDEX ux_effect ON herb_effect(
  herb_id, IFNULL(proc_id,-1), code, IFNULL(ref_id,-1)
)''',
  'CREATE INDEX ix_effect_herb ON herb_effect(herb_id)',
  'CREATE INDEX ix_effect_code ON herb_effect(code)',
  '''
CREATE UNIQUE INDEX ux_guide ON guiding(
  herb_id, IFNULL(proc_id,-1), role, IFNULL(target,'')
)''',
  'CREATE INDEX ix_guiding_herb ON guiding(herb_id)',
  'CREATE INDEX ix_rel_a ON herb_rel(a_id)',
  'CREATE INDEX ix_rel_b ON herb_rel(b_id)',
  'CREATE INDEX ix_bingji ON herb_bingji(code)',
  'CREATE INDEX ix_proc_herb ON herb_proc(herb_id)',
  'CREATE INDEX ix_alias_alias ON herb_alias(alias)',
  '''
CREATE VIEW v_meridian AS
SELECT l.herb_id, m.meridian
FROM herb_locus l
JOIN meridian_map m ON m.zangfu = l.code
WHERE l.sys = 'jingluo'
''',
  '''
CREATE TRIGGER trg_herb_fts_ai AFTER INSERT ON herb BEGIN
  INSERT INTO herb_fts(herb_id, name_cn, effect_text, indication)
  VALUES (new.id, new.name_cn, COALESCE(new.effect_raw, ''), COALESCE(new.indication_raw, ''));
END''',
  '''
CREATE TRIGGER trg_herb_fts_au AFTER UPDATE OF name_cn, effect_raw, indication_raw ON herb BEGIN
  DELETE FROM herb_fts WHERE herb_id = old.id;
  INSERT INTO herb_fts(herb_id, name_cn, effect_text, indication)
  VALUES (new.id, new.name_cn, COALESCE(new.effect_raw, ''), COALESCE(new.indication_raw, ''));
END''',
  '''
CREATE TRIGGER trg_herb_fts_ad AFTER DELETE ON herb BEGIN
  DELETE FROM herb_fts WHERE herb_id = old.id;
END''',
];

/// v2: 方剂库与配药草稿的持久化结构。
const List<String> schemaV2Statements = [
  '''
CREATE TABLE formula (
  id                INTEGER PRIMARY KEY,
  name              TEXT NOT NULL UNIQUE,
  alias             TEXT,
  source            TEXT,
  category          TEXT,
  function_text     TEXT,
  indication_text   TEXT,
  usage_text        TEXT,
  analysis_text     TEXT,
  modification_text TEXT,
  caution_text      TEXT,
  mnemonic          TEXT,
  is_builtin        INTEGER NOT NULL DEFAULT 0 CHECK (is_builtin IN (0, 1)),
  created_at        TEXT,
  updated_at        TEXT
)''',
  '''
CREATE TABLE formula_item (
  id         INTEGER PRIMARY KEY,
  formula_id INTEGER NOT NULL REFERENCES formula(id) ON DELETE CASCADE,
  herb_id    INTEGER REFERENCES herb(id) ON DELETE SET NULL,
  herb_name  TEXT NOT NULL,
  role       TEXT NOT NULL DEFAULT 'add' CHECK (role IN ('jun', 'chen', 'zuo', 'shi', 'add')),
  dose_text  TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  note       TEXT
)''',
  'CREATE INDEX ix_formula_item_formula ON formula_item(formula_id)',
  'CREATE INDEX ix_formula_item_herb ON formula_item(herb_id)',
];

/// v3: no schema change, data refresh marker only.
const List<String> schemaV3Statements = <String>[];

/// v4: first-class processed products and region/species variants.
/// These ALTERs also run for a fresh database right after v1/v2 are created
/// (the v1 herb table above is kept byte-for-byte compatible with old DBs).
const List<String> schemaV4Statements = [
  'ALTER TABLE herb ADD COLUMN parent_id INTEGER REFERENCES herb(id) ON DELETE SET NULL',
  "ALTER TABLE herb ADD COLUMN variant_kind TEXT NOT NULL DEFAULT 'base'",
  'ALTER TABLE herb ADD COLUMN variant_note TEXT',
  'CREATE INDEX IF NOT EXISTS ix_herb_parent ON herb(parent_id)',
  'CREATE INDEX IF NOT EXISTS ix_herb_variant_kind ON herb(variant_kind)',
];
