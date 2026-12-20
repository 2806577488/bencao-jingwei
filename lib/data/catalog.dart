/// Human-readable labels for values stored in SQLite.
///
/// These mirror the enum tables from the design conversation. The database is
/// still the source of truth for dictionary rows; these constants are used for
/// display and for coordinates that have no dictionary table (locus values).
const List<String> kTagCategoryOrder = [
  'qi', 'wei', 'du', 'zoushou', 'gangrou', 'dongjing', 'huanji', 'qingzhuo', 'houbo',
  'dingzoupo', 'li', 'zaorun', 'qingzhong', 'huanigan',
];

const Map<String, String> kTagCategoryLabels = {
  'qi': '四气',
  'wei': '五味',
  'du': '毒性',
  'zoushou': '走守',
  'gangrou': '刚柔',
  'dongjing': '动静',
  'huanji': '缓急',
  'qingzhuo': '清浊',
  'houbo': '厚薄',
  'dingzoupo': '定走破',
  'li': '力',
  'zaorun': '燥润',
  'qingzhong': '轻重',
  'huanigan': '滑腻干',
};

const List<String> kCoreTagCategories = ['qi', 'wei', 'du', 'zoushou', 'zaorun'];
const List<String> kMoreTagCategories = [
  'gangrou', 'dongjing', 'huanji', 'qingzhuo', 'houbo', 'dingzoupo', 'li', 'qingzhong', 'huanigan',
];

const List<String> kLocusSystemOrder = ['jingluo', 'sanjiao', 'weiqiyingxue', 'qixue', 'biaoli'];

const Map<String, String> kLocusSystemLabels = {
  'jingluo': '归经',
  'sanjiao': '三焦',
  'weiqiyingxue': '卫气营血',
  'qixue': '气血',
  'biaoli': '表里',
};

const Map<String, List<String>> kLocusCodes = {
  'jingluo': ['肺', '大肠', '胃', '脾', '心', '小肠', '膀胱', '肾', '心包', '胆', '肝', '三焦经'],
  'sanjiao': ['上焦', '中焦', '下焦'],
  'weiqiyingxue': ['卫', '气', '营', '血'],
  'qixue': ['气分', '血分'],
  'biaoli': ['表', '里'],
};

const Map<String, String> kMeridianByOrgan = {
  '肺': '手太阴肺经',
  '大肠': '手阳明大肠经',
  '胃': '足阳明胃经',
  '脾': '足太阴脾经',
  '心': '手少阴心经',
  '小肠': '手太阳小肠经',
  '膀胱': '足太阳膀胱经',
  '肾': '足少阴肾经',
  '心包': '手厥阴心包经',
  '胆': '足少阳胆经',
  '肝': '足厥阴肝经',
  '三焦经': '手少阳三焦经',
};

const Map<String, String> kGuideRoleLabels = {
  'yinjing': '引经报使',
  'shiyao': '使药',
  'yaoyin': '药引',
};

const Map<String, String> kGuideKindLabels = {
  'jingluo': '归经靶向',
  'fangwei': '方位趋向',
};

const Map<String, String> kGuideDirLabels = {
  'up': '上行',
  'down': '下行',
  'direct': '直达病所',
  'carrier': '载药',
};

const Map<String, String> kRelLabels = {
  'xiangxu': '相须',
  'xiangshi': '相使',
  'xiangwei': '相畏',
  'xiangsha': '相杀',
  'xiangwu': '相恶',
  'fan': '相反（十八反）',
  'jiuwei': '十九畏',
};

const Map<String, String> kRelShortLabels = {
  'xiangxu': '相须',
  'xiangshi': '相使',
  'xiangwei': '相畏',
  'xiangsha': '相杀',
  'xiangwu': '相恶',
  'fan': '相反',
  'jiuwei': '十九畏',
};

const Map<String, String> kConfLabels = {
  'high': '高',
  'mid': '中',
  'low': '低',
};

/// Organs that a directional "载药上行 / 引药下行" record can stand in for when
/// the user explicitly asks to include directional guides.
const Set<String> kUpperJiaoTargetOrgans = {'肺', '心', '心包'};
const Set<String> kLowerJiaoTargetOrgans = {'肾', '膀胱', '大肠', '小肠'};

String tagCategoryLabel(String cat) => kTagCategoryLabels[cat] ?? cat;

String locusCodeLabel(String sys, String code, {bool full = false}) {
  if (sys == 'jingluo') {
    return full ? (kMeridianByOrgan[code] ?? code) : code;
  }
  return code;
}

String guidingDirectionText(String? kind, String? target, String? dir) {
  final parts = <String>[];
  if (target != null && target.isNotEmpty) parts.add(target);
  if (dir != null && dir.isNotEmpty) parts.add(kGuideDirLabels[dir] ?? dir);
  return parts.isEmpty ? '未注明去向' : parts.join(' · ');
}

String isGuideLabel(int? value) {
  return switch (value) {
    null => '未确证',
    1 => '有引经 / 使药记载',
    0 => '否',
    _ => '未确证',
  };
}

String levelLabel(int? lv) {
  return switch (lv) {
    3 => '主用',
    2 => '常用',
    1 => '兼用',
    _ => '未分级',
  };
}

String levelDots(int? lv) {
  final n = (lv ?? 0).clamp(0, 3);
  return '●' * n + '○' * (3 - n);
}
