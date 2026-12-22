/// Curated safety overlays that are not visible from the short 药性 text alone.
///
/// Authority note: the 2020 Pharmacopoeia monographs for 何首乌 and 制何首乌
/// list "苦、甘、涩，微温。归肝、心、肾经" and neither "有毒" nor "小毒";
/// the toxicity field therefore follows the Pharmacopoeia and is NOT overridden.
/// This text is a separate post-market safety alert from NMPA's 2014 No.61
/// adverse-reaction notice, not a Pharmacopoeia toxicity classification:
/// https://www.nmpa.gov.cn/xxgk/yjjsh/ypblfytb/20140716151101983.html
/// It is not a substitute for the drug label or a physician.
const Map<String, String> kHerbSafetyNotes = {
  '何首乌':
      '《中国药典》2020 年版中，何首乌与制何首乌的性味与归经均为“苦、甘、涩，微温。归肝、心、肾经”，正文未列“小毒 / 有毒”。另据国家药监局 2014 年第 61 期药品不良反应信息通报：口服何首乌及其成方制剂可能导致肝损伤，制何首乌的风险低于生何首乌。不要把“药典未标毒”当成可以随意服用：不宜长期、大量服用，须规范炮制并遵医嘱；肝功能异常者慎用或禁用。',
  '黄药子':
      '黄药子苦寒有毒（部分地方标准另列“小毒”），不宜多服、久服；有肝脏疾病者慎服，出现肝损伤症状应立即停用并就医。本库药性是中药学学习整理，不替代医生处方或药品说明书。',
};

/// Safety overlays follow the herb family: 制何首乌 and other variants must
/// keep the 何首乌 hepatotoxicity warning even though the key is the base name.
String? safetyNoteForHerb(String name, [String? parentName]) {
  return kHerbSafetyNotes[name] ??
      (parentName == null ? null : kHerbSafetyNotes[parentName]);
}
