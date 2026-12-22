"""First-class processed products and region/species variants.

A processed slice or a different regional/zoological source is often a
different medicine clinically, not merely a footnote on the raw herb.  The
previous seed only carried 26 labels in ``herb_proc`` and mixed their
occasional evidence back into the base herb, so the picker could not offer
"炙甘草" or "川牛膝" separately.

This module promotes those variants to ordinary ``herb`` rows, linked by
``variant_kind`` / ``parent_id`` (``parent_id`` means "same comparison group"
and may itself point to a grouped item such as 干姜 → 生姜, 炮姜 → 干姜).

Sources for the facts below:
* 《中国药典》2020 年版一部（通过博普智库在线药典读取，2026-12-22 复核）.
  Separate monographs (e.g. 炙甘草、炙黄芪、炮姜、清半夏、姜半夏、法半夏、
  制天南星、胆南星、制何首乌、煅石膏、焦栀子、大蓟炭、荆芥炭、焦槟榔、
  制川乌、川牛膝、南沙参、川木香、关黄柏、南五味子) carry their own
  性味归经、功能主治.  A few processed forms are described inside the
  parent's 【功能与主治】/【炮制】 text (e.g. 蜜麻黄、酒大黄、熟大黄、大黄炭、
  盐黄柏、酒当归、酒续断、盐续断、炒麦芽、焦麦芽、焦山楂、蜜百部、炒白扁豆、
  煅牡蛎、醋艾炭、麸炒白术、麸炒枳壳).  For forms where the Pharmacopoeia
  only lists the processing method (麸炒白术、麸炒枳壳), the parent's
  功能主治 is inherited and the note says so explicitly.
* 传统经验性"偏于…"的短注只作为 variant_note 显示，并标明是经验表述，
  不当作药典新增功效。
"""
from __future__ import annotations

# Labels whose category is not already present in the merged base herbs.
NEW_EFFECT_CATS = {
    "补脾和胃": "补虚",
    "益气复脉": "补虚",
    "益气补中": "补虚",
    "清上焦血分热毒": "清热",
    "温中化痰": "化痰止咳",
    "消食导滞": "消食",
}


def V(name, parent, kind, note, *, qi, wei, meridian, effects, raw, indications,
      du="无毒", aliases=(), tags=(), source_id=None, **extra):
    return {
        "name": name, "parent": parent, "kind": kind, "note": note,
        "qi": qi, "wei": list(wei), "du": du, "meridian": list(meridian),
        "effects": effects if effects == "inherit" else list(effects),
        "raw": raw, "indications": indications,
        "aliases": list(aliases), "tags": list(tags), "source_id": source_id,
        **extra,
    }


PROCESSED_AND_ORIGIN_VARIANTS = [
    # ---- 药典单列的炮制品 -------------------------------------------------
    V("炙甘草", "甘草", "processed",
      "蜜炙甘草，药典单列。功能主治与生甘草不同：偏于补脾和胃、益气复脉。",
      qi="平", wei=["甘"], meridian=["心", "肺", "脾", "胃"],
      effects=["补脾和胃", "益气复脉"], raw="补脾和胃，益气复脉",
      indications="用于脾胃虚弱，倦怠乏力，心动悸，脉结代", source_id=57178),
    V("炙黄芪", "黄芪", "processed",
      "蜜炙黄芪，药典单列，功能主治与黄芪不同：益气补中。",
      qi="温", wei=["甘"], meridian=["肺", "脾"],
      effects=["益气补中"], raw="益气补中",
      indications="用于气虚乏力，食少便溏", aliases=["蜜黄芪"], source_id=57531),
    V("蜜麻黄", "麻黄", "processed",
      "蜜炙麻黄，药典炮制项名蜜麻黄，习称炙麻黄。药典称其润肺止咳，多用于表证已解、气喘咳嗽；与麻黄发汗散寒、宣肺平喘的侧重不同。",
      qi="温", wei=["辛", "苦"], meridian=["肺", "膀胱"],
      effects=["润肺止咳"], raw="润肺止咳",
      indications="多用于表证已解，气喘咳嗽", aliases=["炙麻黄"]),
    V("酒大黄", "大黄", "processed",
      "酒炙大黄。药典称其善清上焦血分热毒，用于目赤咽肿、齿龈肿痛；与生大黄泻下攻积的侧重不同。",
      qi="寒", wei=["苦"], meridian=["脾", "胃", "大肠", "肝", "心包"],
      effects=["清上焦血分热毒"], raw="善清上焦血分热毒",
      indications="用于目赤咽肿，齿龈肿痛"),
    V("熟大黄", "大黄", "processed",
      "酒炖或酒蒸大黄。药典称其泻下力缓、泻火解毒，用于火毒疮疡；与生大黄峻下攻积不同。",
      qi="寒", wei=["苦"], meridian=["脾", "胃", "大肠", "肝", "心包"],
      effects=["泻火解毒"], raw="泻下力缓，泻火解毒",
      indications="用于火毒疮疡"),
    V("大黄炭", "大黄", "processed",
      "炒炭大黄。药典称其凉血化瘀止血，用于血热有瘀出血症；与生大黄泻下攻积不同。",
      qi="寒", wei=["苦"], meridian=["脾", "胃", "大肠", "肝", "心包"],
      effects=["凉血止血", "化瘀止血"], raw="凉血化瘀止血",
      indications="用于血热有瘀出血症"),
    V("清半夏", "半夏", "processed",
      "白矾炮制半夏，药典单列。药典功能主治为燥湿化痰，用于湿痰咳嗽、胃脘痞满、痰涎凝聚、咯吐不出。",
      qi="温", wei=["辛"], meridian=["脾", "胃", "肺"],
      effects=["燥湿化痰"], raw="燥湿化痰",
      indications="用于湿痰咳嗽，胃脘痞满，痰涎凝聚，咯吐不出",
      source_id=57233),
    V("姜半夏", "半夏", "processed",
      "生姜、白矾共制半夏，药典单列。药典功能主治为温中化痰、降逆止呕，长于痰饮呕吐。",
      qi="温", wei=["辛"], meridian=["脾", "胃", "肺"],
      effects=["温中化痰", "降逆止呕"], raw="温中化痰，降逆止呕",
      indications="用于痰饮呕吐，胃脘痞满", source_id=57232),
    V("法半夏", "半夏", "processed",
      "甘草、生石灰炮制半夏，药典单列。药典功能主治为燥湿化痰，用于痰多咳喘、痰饮眩悸、风痰眩晕、痰厥头痛。",
      qi="温", wei=["辛"], meridian=["脾", "胃", "肺"],
      effects=["燥湿化痰"], raw="燥湿化痰",
      indications="用于痰多咳喘，痰饮眩悸，风痰眩晕，痰厥头痛",
      source_id=57231),
    V("炮姜", "干姜", "processed",
      "砂烫干姜，药典单列。药典功能主治为温经止血、温中止痛；与干姜温中散寒、回阳通脉、温肺化饮不同。走守“守而不走”为旧示例整理。",
      qi="热", wei=["辛"], meridian=["脾", "胃", "肾"],
      effects=["温经止血", "温中止痛"], raw="温经止血，温中止痛",
      indications="用于阳虚失血，吐衄崩漏，脾胃虚寒，腹痛吐泻",
      tags=[("zoushou", "守而不走")], source_id=57068),
    V("制天南星", "天南星", "processed",
      "药典单列的制天南星（有毒）。生天南星只外用散结消肿；制天南星可内服，药典功能主治为燥湿化痰、祛风止痉、散结消肿。孕妇慎用。",
      qi="温", wei=["苦", "辛"], du="有毒", meridian=["肺", "肝", "脾"],
      effects=["燥湿化痰", "祛风止痉", "散结消肿"],
      raw="燥湿化痰，祛风止痉，散结消肿",
      indications="用于顽痰咳嗽，风痰眩晕，中风痰壅，口眼㖞斜，半身不遂，癫痫，惊风，破伤风；外用治痈肿，蛇虫咬伤",
      aliases=["制南星"], source_id=57133),
    V("胆南星", "天南星", "processed",
      "药典单列，为胆汁制南星。与制天南星的辛温燥烈不同，胆南星性凉，功能主治为清热化痰、息风定惊。",
      qi="凉", wei=["苦", "辛"], meridian=["肺", "肝", "脾"],
      effects=["清热化痰", "息风定惊"], raw="清热化痰，息风定惊",
      indications="用于痰热咳嗽，咯痰黄稠，中风痰迷，癫狂惊痫",
      source_id=57462),
    V("制何首乌", "何首乌", "processed",
      "黑豆汁拌蒸或炖制，药典单列。功能主治与生何首乌（解毒、消痈、截疟、润肠通便）不同：补肝肾、益精血、乌须发、强筋骨、化浊降脂。肝损伤风险另见独立安全提示。",
      qi="温", wei=["苦", "甘", "涩"], meridian=["肝", "心", "肾"],
      effects=["补肝肾", "益精血", "乌须发", "强筋骨", "化浊降脂"],
      raw="补肝肾，益精血，乌须发，强筋骨，化浊降脂",
      indications="用于血虚萎黄，眩晕耳鸣，须发早白，腰膝酸软，肢体麻木，崩漏带下，高脂血症",
      aliases=["制首乌"], source_id=57323),
    V("煅石膏", "石膏", "processed",
      "明煅石膏，药典单列。药典功能主治为收湿、生肌、敛疮、止血，多外用；与生石膏清热泻火、除烦止渴不同。",
      qi="寒", wei=["甘", "辛", "涩"], meridian=["肺", "胃"],
      effects=["收湿敛疮", "生肌敛疮", "止血"], raw="收湿，生肌，敛疮，止血",
      indications="外治溃疡不敛，湿疹瘙痒，水火烫伤，外伤出血", source_id=57189),
    V("焦栀子", "栀子", "processed",
      "清炒至焦褐色或焦黑色的栀子，药典单列。药典功能主治为凉血止血，用于血热吐血、衄血、尿血、崩漏；与栀子泻火除烦、清热利湿、凉血解毒不同。",
      qi="寒", wei=["苦"], meridian=["心", "肺", "三焦经"],
      effects=["凉血止血"], raw="凉血止血",
      indications="用于血热吐血，衄血，尿血，崩漏", source_id=57440),
    V("大蓟炭", "大蓟", "processed",
      "大蓟炭，药典单列。药典功能主治为凉血止血，用于衄血、吐血、尿血、便血、崩漏。",
      qi="凉", wei=["苦", "涩"], meridian=["心", "肝"],
      effects=["凉血止血"], raw="凉血止血",
      indications="用于衄血，吐血，尿血，便血，崩漏", source_id=57085),
    V("荆芥炭", "荆芥", "processed",
      "荆芥炭，药典单列。荆芥解表散风、透疹消疮；荆芥炭药典功能主治为收敛止血，用于便血、崩漏、产后血晕。",
      qi="温", wei=["辛", "涩"], meridian=["肺", "肝"],
      effects=["收敛止血"], raw="收敛止血",
      indications="用于便血，崩漏，产后血晕", source_id=57413),
    V("焦槟榔", "槟榔", "processed",
      "焦槟榔，药典单列。槟榔杀虫消积、行气利水、截疟；焦槟榔药典功能主治为消食导滞，用于食积不消、泻痢后重。",
      qi="温", wei=["苦", "辛"], meridian=["胃", "大肠"],
      effects=["消食导滞"], raw="消食导滞",
      indications="用于食积不消，泻痢后重", source_id=57633),
    V("制川乌", "川乌", "processed",
      "药典单列，有毒。生川乌有大毒、一般炮制后用；制川乌药典功能主治为祛风除湿、温经止痛（生川乌亦同）。须先煎、久煎，孕妇慎用。",
      qi="热", wei=["辛", "苦"], du="有毒", meridian=["心", "肝", "肾", "脾"],
      effects=["祛风除湿", "温经止痛"], raw="祛风除湿，温经止痛",
      indications="用于风寒湿痹，关节疼痛，心腹冷痛，寒疝作痛及麻醉止痛",
      source_id=57106),
    V("麸炒白术", "白术", "processed",
      "药典炮制项收载麸炒白术，功能主治同白术条。传统经验认为麸炒后缓和燥性、增强健脾（经验表述，不是药典单列功效）。",
      qi="温", wei=["苦", "甘"], meridian=["脾", "胃"],
      effects="inherit", raw="inherit", indications="inherit",
      aliases=["炒白术"]),
    V("麸炒枳壳", "枳壳", "processed",
      "药典炮制项收载麸炒枳壳，功能主治同枳壳条。传统经验认为麸炒后缓和燥性、偏于理气消胀（经验表述，不是药典单列功效）。",
      qi="寒", wei=["苦", "辛", "酸"], meridian=["脾", "胃"],
      effects="inherit", raw="inherit", indications="inherit",
      aliases=["炒枳壳"]),
    # ---- 药典在母药【功能与主治】中单列的炮制规格 -------------------------
    V("酒当归", "当归", "processed",
      "酒炙当归。药典称酒当归活血通经，用于经闭痛经、风湿痹痛、跌扑损伤；与当归补血活血、调经止痛、润肠通便的侧重不同。",
      qi="温", wei=["甘", "辛"], meridian=["肝", "心", "脾"],
      effects=["活血通经"], raw="酒当归活血通经",
      indications="用于经闭痛经，风湿痹痛，跌扑损伤"),
    V("酒续断", "续断", "processed",
      "酒炙续断。药典称酒续断多用于风湿痹痛、跌扑损伤、筋伤骨折；与续断补肝肾、强筋骨、续折伤、止崩漏各有侧重。",
      qi="温", wei=["苦", "辛"], meridian=["肝", "肾"],
      effects="inherit", raw="inherit", indications="酒续断多用于风湿痹痛，跌扑损伤，筋伤骨折"),
    V("盐续断", "续断", "processed",
      "盐炙续断。药典称盐续断多用于腰膝酸软；与续断补肝肾、强筋骨、续折伤、止崩漏各有侧重。",
      qi="温", wei=["苦", "辛"], meridian=["肝", "肾"],
      effects="inherit", raw="inherit", indications="盐续断多用于腰膝酸软"),
    V("盐黄柏", "黄柏", "processed",
      "盐炙黄柏。药典称盐黄柏滋阴降火，用于阴虚火旺、盗汗骨蒸；与黄柏清热燥湿、泻火除蒸、解毒疗疮的侧重不同。",
      qi="寒", wei=["苦"], meridian=["肾", "膀胱"],
      effects=["滋阴降火"], raw="盐黄柏滋阴降火",
      indications="用于阴虚火旺，盗汗骨蒸"),
    V("炒麦芽", "麦芽", "processed",
      "炒麦芽。药典称其行气消食、回乳，用于食积不消、妇女断乳；与生麦芽健脾和胃、疏肝行气的侧重不同。",
      qi="平", wei=["甘"], meridian=["脾", "胃"],
      effects=["行气消食", "回乳消胀"], raw="炒麦芽行气消食回乳",
      indications="用于食积不消，妇女断乳"),
    V("焦麦芽", "麦芽", "processed",
      "焦麦芽。药典称其消食化滞，用于食积不消、脘腹胀痛；与生麦芽、炒麦芽的侧重不同。",
      qi="平", wei=["甘"], meridian=["脾", "胃"],
      effects=["消积化滞"], raw="焦麦芽消食化滞",
      indications="用于食积不消，脘腹胀痛"),
    V("焦山楂", "山楂", "processed",
      "焦山楂。药典称焦山楂消食导滞作用增强，用于肉食积滞、泻痢不爽；与山楂消食健胃、行气散瘀、化浊降脂的侧重不同。",
      qi="温", wei=["酸", "甘"], meridian=["脾", "胃", "肝"],
      effects=["消食健胃", "行气散瘀", "化浊降脂", "消食导滞"],
      raw="山楂消食健胃，行气散瘀，化浊降脂；焦山楂消食导滞作用增强",
      indications="用于肉食积滞，泻痢不爽"),
    V("蜜百部", "百部", "processed",
      "蜜炙百部。药典称蜜百部润肺止咳，用于阴虚劳嗽；与百部润肺下气止咳、杀虫灭虱的侧重不同。",
      qi="温", wei=["甘", "苦"], meridian=["肺"],
      effects=["润肺止咳"], raw="蜜百部润肺止咳",
      indications="用于阴虚劳嗽"),
    V("炒白扁豆", "白扁豆", "processed",
      "炒白扁豆。药典称炒白扁豆健脾化湿，用于脾虚泄泻、白带过多；与白扁豆健脾化湿、和中消暑的侧重不同。",
      qi="温", wei=["甘"], meridian=["脾", "胃"],
      effects=["健脾化湿"], raw="炒白扁豆健脾化湿",
      indications="用于脾虚泄泻，白带过多"),
    V("煅牡蛎", "牡蛎", "processed",
      "煅牡蛎。药典称煅牡蛎收敛固涩、制酸止痛，用于自汗盗汗、遗精滑精、崩漏带下、胃痛吞酸；与牡蛎重镇安神、潜阳补阴、软坚散结不同。",
      qi="寒", wei=["咸"], meridian=["肝", "胆", "肾"],
      effects=["收敛固涩", "制酸止痛"], raw="煅牡蛎收敛固涩，制酸止痛",
      indications="用于自汗盗汗，遗精滑精，崩漏带下，胃痛吞酸"),
    V("醋艾炭", "艾叶", "processed",
      "醋炙艾炭。药典称醋艾炭温经止血，用于虚寒性出血；与艾叶温经止血、散寒止痛、外用祛湿止痒不同。",
      qi="温", wei=["辛", "苦"], du="小毒", meridian=["肝", "脾", "肾"],
      effects=["温经止血"], raw="醋艾炭温经止血",
      indications="用于虚寒性出血"),
    V("盐关黄柏", "关黄柏", "processed",
      "盐炙关黄柏。药典称盐关黄柏滋阴降火，用于阴虚火旺、盗汗骨蒸；与关黄柏清热燥湿、泻火除蒸、解毒疗疮的侧重不同。",
      qi="寒", wei=["苦"], meridian=["肾", "膀胱"],
      effects=["滋阴降火"], raw="盐关黄柏滋阴降火",
      indications="用于阴虚火旺，盗汗骨蒸"),
    # ---- 不同地域/品种来源、功效侧重不同者单列 -----------------------------
    V("川牛膝", "牛膝", "origin",
      "与怀牛膝（药典牛膝，苋科牛膝）为不同品种：牛膝补肝肾、强筋骨，兼利尿通淋、引血下行；川牛膝（苋科川牛膝）逐瘀通经、通利关节、利尿通淋。孕妇慎用。",
      qi="平", wei=["甘", "苦"], meridian=["肝", "肾"],
      effects=["逐瘀通经", "通利关节", "利尿通淋"],
      raw="逐瘀通经，通利关节，利尿通淋",
      indications="用于经闭癥瘕，胞衣不下，跌扑损伤，风湿痹痛，足痿筋挛，尿血血淋",
      source_id=57104),
    V("南沙参", "北沙参", "origin",
      "与北沙参为不同品种（南沙参为桔梗科沙参属，北沙参为伞形科珊瑚菜）。南沙参兼能化痰、益气；北沙参长于养阴清肺、益胃生津。不宜与藜芦同用。",
      qi="寒", wei=["甘"], meridian=["肺", "胃"],
      effects=["养阴清肺", "益胃生津", "化痰", "益气"],
      raw="养阴清肺，益胃生津，化痰，益气",
      indications="用于肺热燥咳，阴虚劳嗽，干咳痰黏，胃阴不足，食少呕吐，气阴不足，烦热口干",
      source_id=57433),
    V("川木香", "木香", "origin",
      "与木香为不同品种：木香行气止痛、健脾消食；川木香行气止痛，用于胸胁、脘腹胀痛、肠鸣腹泻、里急后重。",
      qi="温", wei=["辛", "苦"], meridian=["脾", "胃", "大肠", "胆"],
      effects=["行气止痛"], raw="行气止痛",
      indications="用于胸胁、脘腹胀痛，肠鸣腹泻，里急后重", source_id=57101),
    V("关黄柏", "黄柏", "origin",
      "与黄柏（川黄柏）为不同基原品种，药典单列关黄柏；清热燥湿、泻火除蒸、解毒疗疮的功效表述与黄柏相近。",
      qi="寒", wei=["苦"], meridian=["肾", "膀胱"],
      effects=["清热燥湿", "泻火除蒸", "解毒疗疮"],
      raw="清热燥湿，泻火除蒸，解毒疗疮",
      indications="用于湿热泻痢，黄疸尿赤，带下阴痒，热淋涩痛，脚气痿躄，骨蒸劳热，盗汗，遗精，疮疡肿毒，湿疹湿疮",
      source_id=57276),
    V("南五味子", "五味子", "origin",
      "与五味子（北五味子）为不同品种，药典单列南五味子；收敛固涩、益气生津、补肾宁心的功效表述相近。",
      qi="温", wei=["酸", "甘"], meridian=["肺", "心", "肾"],
      effects=["收敛固涩", "益气生津", "补肾宁心"],
      raw="收敛固涩，益气生津，补肾宁心",
      indications="用于久嗽虚喘，梦遗滑精，遗尿尿频，久泻不止，自汗盗汗，津伤口渴，内热消渴，心悸失眠",
      source_id=57432),
]


# Raw synonyms that are the same medicine as the parent, not separately
# selectable processed specifications.
RAW_ALIASES = {
    "麻黄": ["生麻黄"],
    "附子": ["制附子", "附片"],
    "黄芪": ["生黄芪"],
    "白术": ["生白术"],
    "天南星": ["生天南星"],
    "半夏": ["生半夏"],
    "何首乌": ["生何首乌"],
    "麦芽": ["生麦芽"],
    "山楂": ["生山楂"],
}

# Aliases that previously hid a distinct medicine under its relative.  Remove
# them from the parent when the separately selectable variant is added.
ALIASES_TO_REMOVE_FROM_PARENT = {
    "木香": ["川木香"],
    "北沙参": ["沙参"],
}

# The dried rhizome and the wine-steamed root are pharmacopoeia-listed
# products that were already separate herb rows.  Link them into the family
# without changing their existing ids / formulas.
RELINK_EXISTING = {
    "干姜": ("生姜", "processed", "干姜为生姜的干燥根茎，药典单列；与生姜、炮姜功效侧重不同。"),
    "熟地黄": ("生地黄", "processed", "熟地黄为生地黄的炮制加工品，药典单列；与生地黄清热凉血、养阴生津不同。"),
}

SAFETY_RELATIONS = {"相反", "十九畏"}

# Region/species variants are different source plants, so they must not inherit
# the parent's botanical name / family.  (Processed forms use the same source
# plant as their parent and correctly inherit latin / family / part.)
ORIGIN_BASIC = {
    "川牛膝": {"latin": "Cyathula officinalis Kuan", "family": "苋科", "part": "根"},
    "南沙参": {
        "latin": "Adenophora stricta Miq. / Adenophora tetraphylla (Thunb.) Fisch.",
        "family": "桔梗科", "part": "根",
    },
    "川木香": {"latin": "Dolomiaea souliei (Franch.) Shih", "family": "菊科", "part": "根"},
    "关黄柏": {"latin": "Phellodendron amurense Rupr.", "family": "芸香科", "part": "树皮"},
    "南五味子": {"latin": "Schisandra sphenanthera Rehd. et Wils.", "family": "木兰科", "part": "成熟果实"},
}


def _root(name, parent_of):
    seen = set()
    while parent_of.get(name) and name not in seen:
        seen.add(name)
        name = parent_of[name]
    return name


def apply_variants(herbs: list[dict]) -> list[dict]:
    by_name = {h["name"]: h for h in herbs}
    if len(by_name) != len(herbs):
        raise ValueError("duplicate herb names before adding variants")

    # ---- 1. retire the old proc_id dimension in favour of real variant rows
    for h in herbs:
        procs = h.get("procs") or {}
        own_names = {h["name"], f"生{h['name']}"}
        new_tags = []
        for t in h.get("tags", []):
            if len(t) > 2 and t[2] is not None:
                proc_name = t[2]
                if proc_name in own_names:
                    new_tags.append((t[0], t[1]))
                # a variant's own tags are curated in VARIANT_DEFS below
            else:
                new_tags.append(t)
        h["tags"] = new_tags
        new_effects = []
        for e in h.get("effects", []):
            if len(e) > 3 and e[3] is not None:
                if e[3] in own_names:
                    new_effects.append((e[0], e[1], e[2]))
                # proc-specific effects become those of the separate variant
            else:
                new_effects.append(e)
        h["effects"] = new_effects
        h["procs"] = {}
        # Drop any stale placeholder that pointed at the old proc dimension.
        h.pop("proc_effects", None)

    # ---- 2. base aliases and family links ---------------------------------
    for base_name, aliases in RAW_ALIASES.items():
        h = by_name.get(base_name)
        if h is None:
            continue
        for alias in aliases:
            if alias != h["name"] and alias not in h["aliases"]:
                h["aliases"].append(alias)
    for base_name, bad in ALIASES_TO_REMOVE_FROM_PARENT.items():
        h = by_name.get(base_name)
        if h is None:
            continue
        h["aliases"] = [a for a in h["aliases"] if a not in bad]

    for name, (parent_name, kind, note) in RELINK_EXISTING.items():
        h = by_name.get(name)
        if h is None:
            continue
        if parent_name not in by_name:
            raise ValueError(f"{name}: missing family parent {parent_name}")
        h["_variant_parent"] = parent_name
        h["_variant_kind"] = kind
        h["_variant_note"] = note
        h["_variant_source_id"] = None

    # ---- 3. effect category lookup for new variants -----------------------
    label_cat: dict[str, str] = {}
    for h in herbs:
        for e in h["effects"]:
            old = label_cat.get(e[1])
            if old is not None and old != e[0]:
                raise ValueError(f"effect {e[1]!r} has conflicting categories {old}/{e[0]}")
            label_cat[e[1]] = e[0]
    label_cat.update(NEW_EFFECT_CATS)

    # bopu_apply used to fold two processed forms into the base card so the
    # old app would not lose them (天南星内服取制天南星; 何首乌合并生/制).
    # Now that 制天南星 / 制何首乌 are separate rows, restore the base herbs
    # to the raw monographs' own 功能与主治.
    for name, raw, indications, labels in [
        ("何首乌", "解毒，消痈，截疟，润肠通便",
         "用于疮痈，瘰疬，风疹瘙痒，久疟体虚，肠燥便秘",
         ["解毒", "消痈", "截疟", "润肠通便"]),
        ("天南星", "散结消肿", "外用治痈肿，蛇虫咬伤", ["散结消肿"]),
    ]:
        h = by_name.get(name)
        if h is None:
            continue
        h["raw"] = raw
        h["indications"] = indications
        h["effects"] = [(label_cat[label], label, 0) for label in labels]

    # ---- 4. materialise variants in dependency order ----------------------
    pending = list(PROCESSED_AND_ORIGIN_VARIANTS)
    remaining = list(pending)
    while remaining:
        progress = False
        next_remaining = []
        for d in remaining:
            if d["name"] in by_name:
                raise ValueError(f"variant name clashes with base herb: {d['name']}")
            parent = by_name.get(d["parent"])
            if parent is None:
                next_remaining.append(d)
                continue
            progress = True
            effects = d["effects"]
            raw = d["raw"]
            indications = d["indications"]
            if effects == "inherit":
                effects = [e[1] for e in parent["effects"] if len(e) <= 3 or e[3] is None]
            if raw == "inherit":
                raw = parent["raw"]
            if indications == "inherit":
                indications = parent["indications"]
            resolved_effects = []
            for label in effects:
                if label not in label_cat:
                    raise ValueError(f"{d['name']}: no category for effect {label!r}")
                resolved_effects.append((label_cat[label], label, 0))
            basic = ORIGIN_BASIC.get(d["name"], {})
            h = {
                "name": d["name"], "latin": basic.get("latin", parent.get("latin")),
                "family": basic.get("family", parent.get("family")),
                "part": basic.get("part", parent.get("part")), "aliases": list(d["aliases"]),
                "_qi": d["qi"], "_wei": list(d["wei"]), "_du": d["du"],
                "meridian": list(d["meridian"]), "sanjiao": [], "loci": [],
                "effects": resolved_effects, "tags": list(d["tags"]), "bingji": [],
                "raw": raw, "indications": indications, "procs": {},
                "guiding": [], "rels": [],
                "_ref_id": 6, "_conf": "mid", "_source": "bopu2020_variant",
                "_bopu_title": d["name"], "_audit_status": "bopu2020-variant",
                "_chapter": parent.get("_chapter"), "_section": parent.get("_section"),
                "_variant_parent": d["parent"], "_variant_kind": d["kind"],
                "_variant_note": d["note"], "_variant_source_id": d.get("source_id"),
            }
            herbs.append(h)
            by_name[h["name"]] = h
        if not progress:
            missing = [(d["name"], d["parent"]) for d in next_remaining]
            raise ValueError(f"variant parents missing: {missing}")
        remaining = next_remaining

    # ---- 5. carry contraindications into variants -------------------------
    # 十八反/十九畏 apply to the herb group, not only to the raw row.  Only
    # safety relations are propagated; e.g. 生姜杀半夏毒 is not blindly
    # attributed to 干姜 or 炮姜.
    parent_of = {h["name"]: h.get("_variant_parent") for h in herbs if h.get("_variant_parent")}
    groups: dict[str, list[str]] = {}
    for h in herbs:
        groups.setdefault(_root(h["name"], parent_of), []).append(h["name"])
    base_rels = []
    for h in herbs:
        for other, rel, quote in h.get("rels", []):
            if rel in SAFETY_RELATIONS:
                base_rels.append((h["name"], other, rel, quote))
    for a, b, rel, quote in base_rels:
        ga = groups.get(_root(a, parent_of), [a])
        gb = groups.get(_root(b, parent_of), [b])
        for va in ga:
            for vb in gb:
                if va == vb or va == a and vb == b:
                    continue
                # canonical direction: put the edge on the first endpoint; the
                # repository hydrates it symmetrically for both herbs.
                by_name[va]["rels"].append((vb, rel, quote))
    # dedupe rels within each herb
    for h in herbs:
        seen = set()
        deduped = []
        for r in h.get("rels", []):
            key = (r[0], r[1], r[2])
            if key in seen:
                continue
            seen.add(key)
            deduped.append(r)
        h["rels"] = deduped

    # ---- 6. validate invariants -------------------------------------------
    for h in herbs:
        kind = h.get("_variant_kind", "base")
        if kind not in ("base", "processed", "origin"):
            raise ValueError(f"{h['name']}: bad variant kind {kind!r}")
        if h.get("_variant_parent"):
            if h["_variant_parent"] not in by_name:
                raise ValueError(f"{h['name']}: missing parent {h['_variant_parent']}")
            if not h.get("_chapter"):
                h["_chapter"] = by_name[h["_variant_parent"]].get("_chapter")
            if not h.get("_section"):
                h["_section"] = by_name[h["_variant_parent"]].get("_section")
        if not h.get("_chapter"):
            raise ValueError(f"herb class missing after variants: {h['name']}")
    return herbs
