#!/usr/bin/env python3
"""Build the bundled demo seed for 本草经纬.

The seed is deliberately labelled as a non-authoritative teaching/demo dataset.
It is compiled into parameter-free SQLite INSERT statements so the Flutter app
only needs to execute JSON strings – it works the same on native and WASM.

Run from the project root:
    python tool/build_seed.py
"""
from __future__ import annotations

import json
import re
import sqlite3
import sys
from collections import OrderedDict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

REFS = [
    ("《中药学》通行功效与性味归经（示例整理）", "全国中医药行业高等教育规划教材通行内容", "现代",
     "本草经纬演示库整理。条目为常见表述的归并，非逐字原文，未对最新版教材逐条核校。"),
    ("《中国药典》2020年版一部（示例参照）", "国家药典委员会", "2020",
     "演示库部分品种的性味、归经与功效参照药典通行表述整理，未逐条核对原文，不具权威效力。"),
    ("张元素《医学启源》引经报使说（示例整理）", "张元素（金）", "金",
     "仅取柴胡引少阳、白芷引阳明、桔梗载药上行、牛膝引药下行等常见举例，为示例归并，非逐字引文。"),
    ("十八反、十九畏与七情配伍（示例整理）", "本草经纬示例整理", "2026",
     "只录入少量常见示例，并非完整禁忌清单。临床用药须核对权威资料与医嘱。"),
    ("教材《中药学》知识库结构化数据（第三方整理）", "chenhaodev/tcm-qwen3-8b-lora · rag/meta.json", "2026-12-20",
     "从公开数据集提取药性、功效短语与应用条目标题，用于 399 味常用中药的扩充；第三方教材整理，非官方药典，未逐条核对纸质原书，原始教材著作权归权利人。"),
    ("《中国药典》2020年版一部（药材和饮片；在线摘录核对）", "国家药典委员会 · 博普智库在线药典", "2020",
     "对药典收载的 361 味逐味核对性味归经、毒性、功能主治、用法用量与注意；通过公开在线药典（bopuyun.com）读取，未逐字对照纸质原书。药典未收载的 42 味保留旧来源并标为未核。"),
]

TAG_DICT = OrderedDict([
    ("qi", [("qi_han", "寒"), ("qi_re", "热"), ("qi_wen", "温"), ("qi_liang", "凉"), ("qi_ping", "平")]),
    ("wei", [("wei_suan", "酸"), ("wei_ku", "苦"), ("wei_gan", "甘"), ("wei_xin", "辛"),
             ("wei_xian", "咸"), ("wei_dan", "淡"), ("wei_se", "涩")]),
    ("du", [("du_wudu", "无毒"), ("du_xiaodu", "小毒"), ("du_youdu", "有毒"), ("du_dadu", "大毒")]),
    ("zoushou", [("zoushou_zou_bushou", "走而不守"), ("zoushou_shou_buzou", "守而不走"),
                 ("zoushou_neng_zou_neng_shou", "能走能守"), ("zoushou_shou_zhong_you_zou", "守中有走")]),
    ("gangrou", [("gangrou_gang", "刚"), ("gangrou_rou", "柔")]),
    ("dongjing", [("dongjing_dong", "动"), ("dongjing_jing", "静")]),
    ("huanji", [("huanji_huan", "缓"), ("huanji_ji", "急")]),
    ("qingzhuo", [("qingzhuo_qing", "清"), ("qingzhuo_zhuo", "浊")]),
    ("houbo", [("houbo_hou", "厚"), ("houbo_bo", "薄")]),
    ("dingzoupo", [("dingzoupo_ding", "定"), ("dingzoupo_zou", "走"), ("dingzoupo_po", "破")]),
    ("li", [("li_xuan", "宣"), ("li_tong", "通"), ("li_bu", "补"), ("li_xie", "泻"), ("li_shen", "渗"),
            ("li_lian", "敛"), ("li_san", "散")]),
    ("zaorun", [("zaorun_zao", "燥"), ("zaorun_run", "润")]),
    ("qingzhong", [("qingzhong_qing", "轻"), ("qingzhong_zhong", "重")]),
    ("huanigan", [("huanigan_hua", "滑"), ("huanigan_ni", "腻"), ("huanigan_gan", "干")]),
])

TAG_LOOKUP = {(cat, label): code for cat, items in TAG_DICT.items() for code, label in items}

MERIDIAN_MAP = OrderedDict([
    ("肺", "手太阴肺经"), ("大肠", "手阳明大肠经"), ("胃", "足阳明胃经"), ("脾", "足太阴脾经"),
    ("心", "手少阴心经"), ("小肠", "手太阳小肠经"), ("膀胱", "足太阳膀胱经"), ("肾", "足少阴肾经"),
    ("心包", "手厥阴心包经"), ("胆", "足少阳胆经"), ("肝", "足厥阴肝经"), ("三焦经", "手少阳三焦经"),
])

LOCUS_CODES = {
    "jingluo": list(MERIDIAN_MAP.keys()),
    "sanjiao": ["上焦", "中焦", "下焦"],
    "weiqiyingxue": ["卫", "气", "营", "血"],
    "qixue": ["气分", "血分"],
    "biaoli": ["表", "里"],
}
LOCUS_LABEL = {"jingluo": "归经（脏腑）", "sanjiao": "三焦", "weiqiyingxue": "卫气营血", "qixue": "气血", "biaoli": "表里"}

BINGJI = OrderedDict([
    ("肝郁气滞", ("bj_001", "郁")), ("肝郁化火", ("bj_002", "郁")),
    ("脾胃气滞", ("bj_003", "滞")), ("肺气壅滞", ("bj_004", "滞")), ("肠道气滞", ("bj_005", "滞")),
    ("中焦痞塞", ("bj_006", "堵")), ("腑气不通", ("bj_007", "堵")),
    ("湿阻中焦", ("bj_008", "湿")), ("寒湿困脾", ("bj_009", "湿")), ("湿热蕴结", ("bj_010", "湿")),
    ("肝胆湿热", ("bj_011", "湿")), ("下焦湿热", ("bj_012", "湿")), ("膀胱湿热", ("bj_013", "湿")),
    ("痰湿中阻", ("bj_014", "痰")), ("痰湿阻肺", ("bj_015", "痰")), ("痰热壅肺", ("bj_016", "痰")),
    ("痰蒙心窍", ("bj_017", "痰")), ("风痰上扰", ("bj_018", "痰")),
    ("气滞血瘀", ("bj_019", "瘀")), ("瘀血阻络", ("bj_020", "瘀")), ("心血瘀阻", ("bj_021", "瘀")),
    ("瘀热互结", ("bj_022", "瘀")), ("食积", ("bj_023", "积")), ("虫积", ("bj_024", "积")),
    ("癥瘕积聚", ("bj_025", "积")),
])
BINGJI_CODE = {label: code for label, (code, _) in BINGJI.items()}

REL_MAP = {"相须": "xiangxu", "相使": "xiangshi", "相畏": "xiangwei", "相杀": "xiangsha",
           "相恶": "xiangwu", "相反": "fan", "十九畏": "jiuwei"}


def H(name, *, latin=None, family=None, part=None, aliases=(), qi="平", wei=(), du="无毒", meridian=(), sanjiao=(),
      loci=(), effects=(), tags=(), bingji=(), raw=None, indications=None, procs=None,
      guiding=None, rels=()):
    """Compact herb record used by the seed compiler."""
    return {
        "name": name, "latin": latin, "family": family, "part": part, "aliases": list(aliases),
        "_qi": qi, "_wei": list(wei), "_du": du,
        "meridian": list(meridian), "sanjiao": list(sanjiao), "loci": list(loci),
        "effects": list(effects), "tags": list(tags), "bingji": list(bingji),
        "raw": raw, "indications": indications, "procs": procs or {},
        "guiding": guiding or [], "rels": list(rels),
    }


HERBS = []

# ==== HERBS ====
HERBS.extend([
    H("麻黄", latin="Ephedra sinica Stapf", family="麻黄科", part="草质茎", qi="温", wei=["辛", "苦"],
      meridian=["肺", "膀胱"], loci=[("biaoli", "表")],
      effects=[("解表", "发汗解表", 3), ("化痰止咳", "宣肺平喘", 3), ("祛湿", "利水消肿", 2)],
      bingji=[("肺气壅滞", 2)],
      procs={"生麻黄": "发汗解表力强。", "炙麻黄": "宣肺平喘力胜，发汗力缓。"},
      raw="发汗解表，宣肺平喘，利水消肿。", indications="风寒感冒，胸闷喘咳，风水浮肿。"),
    H("桂枝", latin="Cinnamomum cassia Presl", family="樟科", part="嫩枝", qi="温", wei=["辛", "甘"],
      meridian=["心", "肺", "膀胱"], loci=[("biaoli", "表")],
      effects=[("解表", "发汗解肌", 3), ("温里", "温通经脉", 2), ("温里", "助阳化气", 2)],
      raw="发汗解肌，温通经脉，助阳化气，平冲降逆。",
      indications="风寒感冒，脘腹冷痛，血寒经闭，关节痹痛，痰饮，水肿，心悸，奔豚。"),
    H("生姜", latin="Zingiber officinale Rosc.", family="姜科", part="根茎", aliases=["鲜姜"], qi="温", wei=["辛"],
      meridian=["肺", "脾", "胃"], loci=[("biaoli", "表")],
      effects=[("解表", "解表散寒", 3), ("温里", "温中止呕", 3), ("化痰止咳", "化痰止咳", 2)],
      tags=[("zoushou", "走而不守")],
      guiding=[{"role": "yaoyin", "quote": "生姜常作方后药引，亦可调和药性（示例整理）。", "ref": 1}],
      rels=[("半夏", "相杀", "生姜杀半夏毒（示例）。")],
      raw="解表散寒，温中止呕，化痰止咳，解鱼蟹毒。", indications="风寒感冒，胃寒呕吐，寒痰咳嗽，鱼蟹中毒。"),
    H("白芷", latin="Angelica dahurica (Fisch. ex Hoffm.) Benth. et Hook. f.", family="伞形科", part="根",
      aliases=["香白芷"], qi="温", wei=["辛"], meridian=["胃", "大肠", "肺"],
      loci=[("biaoli", "表")],
      effects=[("解表", "解表散寒", 3), ("解表", "通鼻窍", 2), ("祛风湿", "祛风止痛", 3),
               ("祛湿", "燥湿止带", 2), ("清热", "消肿排脓", 1)],
      guiding=[{"role": "yinjing", "kind": "jingluo", "target": "胃", "quote": "白芷引阳明。", "ref": 3}],
      raw="解表散寒，祛风止痛，宣通鼻窍，燥湿止带，消肿排脓。",
      indications="感冒头痛，眉棱骨痛，鼻塞流涕，鼻鼽，鼻渊，牙痛，带下，疮疡肿痛。"),
    H("薄荷", latin="Mentha haplocalyx Briq.", family="唇形科", part="地上部分", qi="凉", wei=["辛"],
      meridian=["肺", "肝"], loci=[("biaoli", "表")],
      effects=[("解表", "疏散风热", 3), ("解表", "清利头目", 2), ("解表", "利咽透疹", 2),
               ("理气", "疏肝行气", 1)],
      bingji=[("肝郁气滞", 1)],
      raw="疏散风热，清利头目，利咽，透疹，疏肝行气。",
      indications="风热感冒，风温初起，头痛，目赤，喉痹，口疮，风疹，麻疹，胸胁胀闷。"),
    H("桑叶", latin="Morus alba L.", family="桑科", part="叶", aliases=["霜桑叶"], qi="寒", wei=["甘", "苦"],
      meridian=["肺", "肝"], loci=[("biaoli", "表")],
      effects=[("解表", "疏散风热", 3), ("化痰止咳", "清肺润燥", 2), ("清热", "清肝明目", 2),
               ("平肝息风", "平抑肝阳", 1)],
      tags=[("zaorun", "润")],
      raw="疏散风热，清肺润燥，平抑肝阳，清肝明目。", indications="风热感冒，肺热燥咳，头晕头痛，目赤昏花。"),
    H("菊花", latin="Chrysanthemum morifolium Ramat.", family="菊科", part="头状花序", aliases=["甘菊", "杭菊"],
      qi="寒", wei=["甘", "苦"], meridian=["肺", "肝"], loci=[("biaoli", "表")],
      effects=[("解表", "疏散风热", 3), ("平肝息风", "平抑肝阳", 2), ("清热", "清肝明目", 2),
               ("清热", "清热解毒", 1)],
      raw="疏散风热，平抑肝阳，清肝明目，清热解毒。",
      indications="风热感冒，温病初起，肝阳眩晕，目赤肿痛，眼目昏花，疮痈肿毒。"),
    H("柴胡", latin="Bupleurum chinense DC.", family="伞形科", part="根", aliases=["北柴胡"], qi="寒", wei=["辛", "苦"],
      meridian=["肝", "胆", "肺"],
      effects=[("解表", "疏散退热", 3), ("理气", "疏肝解郁", 3), ("补虚", "升举阳气", 2)],
      bingji=[("肝郁气滞", 3), ("肝郁化火", 1)],
      guiding=[{"role": "yinjing", "kind": "jingluo", "target": "胆", "quote": "柴胡引少阳。", "ref": 3}],
      raw="疏散退热，疏肝解郁，升举阳气。",
      indications="感冒发热，寒热往来，胸胁胀痛，月经不调，子宫脱垂，脱肛。"),
    H("石膏", latin="Gypsum Fibrosum", family="硫酸盐类矿物硬石膏族", part="矿石（主含含水硫酸钙）",
      aliases=["大石膏"], qi="寒", wei=["甘", "辛"], meridian=["肺", "胃"],
      loci=[("biaoli", "里"), ("qixue", "气分"), ("weiqiyingxue", "气")],
      effects=[("清热", "清热泻火", 3), ("清热", "除烦止渴", 3)],
      rels=[("知母", "相须", "石膏配知母，清热泻火之力增强（示例）。")],
      raw="清热泻火，除烦止渴。煅石膏收湿，生肌，敛疮，止血。",
      indications="外感热病，高热烦渴，肺热喘咳，胃火亢盛，头痛，牙痛。"),
    H("知母", latin="Anemarrhena asphodeloides Bge.", family="百合科", part="根茎", qi="寒", wei=["苦", "甘"],
      meridian=["肺", "胃", "肾"],
      loci=[("biaoli", "里"), ("qixue", "气分"), ("weiqiyingxue", "气")],
      effects=[("清热", "清热泻火", 3), ("补虚", "滋阴润燥", 2)],
      tags=[("zaorun", "润")],
      raw="清热泻火，滋阴润燥。",
      indications="外感热病，高热烦渴，肺热燥咳，骨蒸潮热，内热消渴，肠燥便秘。"),
    H("栀子", latin="Gardenia jasminoides Ellis", family="茜草科", part="成熟果实", aliases=["山栀"], qi="寒", wei=["苦"],
      meridian=["心", "肺", "三焦经"],
      effects=[("清热", "泻火除烦", 3), ("祛湿", "清热利湿", 2), ("清热", "凉血解毒", 2)],
      bingji=[("肝胆湿热", 2), ("湿热蕴结", 2)],
      raw="泻火除烦，清热利湿，凉血解毒；外用消肿止痛。",
      indications="热病心烦，湿热黄疸，淋证涩痛，血热吐衄，目赤肿痛，火毒疮疡；外治扭挫伤痛。"),
    H("夏枯草", latin="Prunella vulgaris L.", family="唇形科", part="果穗", qi="寒", wei=["辛", "苦"],
      meridian=["肝", "胆"],
      effects=[("清热", "清肝泻火", 3), ("清热", "清肝明目", 2), ("清热", "散结消肿", 2)],
      bingji=[("肝郁化火", 3)],
      raw="清肝泻火，明目，散结消肿。",
      indications="目赤肿痛，目珠夜痛，头痛眩晕，瘰疬，瘿瘤，乳痈，乳癖，乳房胀痛。"),
    H("黄芩", latin="Scutellaria baicalensis Georgi", family="唇形科", part="根", aliases=["枯芩", "条芩"],
      qi="寒", wei=["苦"], meridian=["肺", "胆", "脾", "大肠", "小肠"],
      loci=[("biaoli", "里"), ("qixue", "气分")],
      effects=[("清热", "清热燥湿", 3), ("清热", "泻火解毒", 3), ("止血", "止血", 1), ("其他", "安胎", 1)],
      tags=[("zoushou", "守而不走")],
      bingji=[("湿热蕴结", 2), ("痰热壅肺", 2), ("中焦痞塞", 1)],
      raw="清热燥湿，泻火解毒，止血，安胎。",
      indications="湿温、暑湿，胸闷呕恶，湿热痞满，泻痢，黄疸，肺热咳嗽，高热烦渴，血热吐衄，痈肿疮毒，胎动不安。"),
    H("黄连", latin="Coptis chinensis Franch.", family="毛茛科", part="根茎", aliases=["川连", "味连"],
      qi="寒", wei=["苦"], meridian=["心", "脾", "胃", "肝", "胆", "大肠"],
      loci=[("biaoli", "里"), ("qixue", "气分")],
      effects=[("清热", "清热燥湿", 3), ("清热", "泻火解毒", 3)],
      tags=[("zoushou", "守而不走")],
      bingji=[("湿热蕴结", 3), ("中焦痞塞", 2), ("下焦湿热", 2), ("肝胆湿热", 1)],
      raw="清热燥湿，泻火解毒。",
      indications="湿热痞满，呕吐吞酸，泻痢，黄疸，高热神昏，心火亢盛，心烦不寐，血热吐衄，目赤，牙痛，痈肿疔疮；外治湿疹湿疮。"),
    H("黄柏", latin="Phellodendron chinense Schneid.", family="芸香科", part="树皮", aliases=["川黄柏"],
      qi="寒", wei=["苦"], meridian=["肾", "膀胱", "大肠"],
      effects=[("清热", "清热燥湿", 3), ("清热", "泻火除蒸", 2), ("清热", "解毒疗疮", 1)],
      bingji=[("下焦湿热", 3), ("湿热蕴结", 2), ("肝胆湿热", 1)],
      raw="清热燥湿，泻火除蒸，解毒疗疮。",
      indications="湿热泻痢，黄疸尿赤，带下阴痒，热淋涩痛，脚气痿蹙，骨蒸劳热，盗汗，遗精，疮疡肿毒，湿疹湿疮。"),
    H("龙胆", latin="Gentiana scabra Bge.", family="龙胆科", part="根及根茎", aliases=["龙胆草", "胆草"],
      qi="寒", wei=["苦"], meridian=["肝", "胆"],
      effects=[("清热", "清热燥湿", 3), ("清热", "泻肝胆火", 3)],
      bingji=[("肝胆湿热", 3), ("肝郁化火", 3), ("下焦湿热", 1)],
      raw="清热燥湿，泻肝胆火。",
      indications="湿热黄疸，阴肿阴痒，带下，湿疹瘙痒，肝火目赤，耳鸣耳聋，胁痛口苦，强中，惊风抽搐。"),
    H("金银花", latin="Lonicera japonica Thunb.", family="忍冬科", part="花蕾或带初开的花",
      aliases=["忍冬花", "双花", "银花"], qi="寒", wei=["甘"], meridian=["肺", "心", "胃"],
      loci=[("biaoli", "表")],
      effects=[("清热", "清热解毒", 3), ("解表", "疏散风热", 2)],
      raw="清热解毒，疏散风热。", indications="痈肿疔疮，喉痹，丹毒，热毒血痢，风热感冒，温病发热。"),
    H("连翘", latin="Forsythia suspensa (Thunb.) Vahl", family="木犀科", part="果实", qi="寒", wei=["苦"],
      meridian=["肺", "心", "小肠"],
      effects=[("清热", "清热解毒", 3), ("清热", "散结消肿", 2), ("解表", "疏散风热", 2)],
      raw="清热解毒，散结消肿，疏散风热。",
      indications="痈疽，瘰疬，乳痈，丹毒，风热感冒，温病初起，温热入营，高热烦渴，神昏发斑，热淋涩痛。"),
    H("鱼腥草", latin="Houttuynia cordata Thunb.", family="三白草科", part="地上部分", aliases=["蕺菜", "岑草"],
      qi="寒", wei=["辛"], meridian=["肺"],
      effects=[("清热", "清热解毒", 3), ("清热", "消痈排脓", 3), ("祛湿", "利尿通淋", 1)],
      bingji=[("痰热壅肺", 3), ("肺气壅滞", 1)],
      raw="清热解毒，消痈排脓，利尿通淋。",
      indications="肺痈吐脓，痰热喘咳，喉痹，热痢，痈肿疮毒，热淋。"),
    H("生地黄", latin="Rehmannia glutinosa Libosch.", family="玄参科", part="块根", aliases=["生地", "干地黄"],
      qi="寒", wei=["甘"], meridian=["心", "肝", "肾"],
      loci=[("weiqiyingxue", "血"), ("qixue", "血分"), ("biaoli", "里")],
      effects=[("清热", "清热凉血", 3), ("补虚", "养阴生津", 2)],
      tags=[("zaorun", "润")],
      raw="清热凉血，养阴生津。",
      indications="热入营血，温毒发斑，吐血衄血，热病伤阴，舌绛烦渴，津伤便秘，阴虚发热，骨蒸劳热，内热消渴。"),
])


HERBS.extend([
    H("牡丹皮", latin="Paeonia suffruticosa Andr.", family="毛茛科", part="根皮", aliases=["丹皮", "粉丹皮"],
      qi="寒", wei=["苦", "辛"], meridian=["心", "肝", "肾"],
      loci=[("weiqiyingxue", "血"), ("qixue", "血分"), ("biaoli", "里")],
      effects=[("清热", "清热凉血", 3), ("活血", "活血化瘀", 2)],
      bingji=[("瘀热互结", 3), ("肝郁化火", 1)],
      raw="清热凉血，活血化瘀。",
      indications="热入营血，温毒发斑，吐血衄血，夜热早凉，无汗骨蒸，经闭痛经，跌扑伤痛，痈肿疮毒。"),
    H("地骨皮", latin="Lycium chinense Mill.", family="茄科", part="根皮", aliases=["枸杞根皮", "地骨"],
      qi="寒", wei=["甘"], meridian=["肺", "肝", "肾"],
      effects=[("清热", "凉血除蒸", 3), ("清热", "清肺降火", 2)],
      raw="凉血除蒸，清肺降火。",
      indications="阴虚潮热，骨蒸盗汗，肺热咳嗽，咯血，衄血，内热消渴。"),
    H("附子", latin="Aconitum carmichaelii Debx.", family="毛茛科", part="子根的加工品", qi="热", wei=["辛", "甘"],
      du="有毒", meridian=["心", "肾", "脾"],
      effects=[("温里", "回阳救逆", 3), ("温里", "补火助阳", 3), ("温里", "散寒止痛", 2)],
      procs={"生附子": "有毒，一般不作内服，须经炮制。", "制附子": "炮制后降低毒性；入汤剂宜先煎。"},
      bingji=[("寒湿困脾", 2), ("心血瘀阻", 1), ("腑气不通", 1)],
      rels=[("半夏", "相反", "十八反：乌头反半夏；附子为乌头子根，通行视为不宜同用（示例）。"),
            ("瓜蒌", "相反", "十八反：乌头反瓜蒌；附子为乌头子根，通行视为不宜同用（示例）。"),
            ("川贝母", "相反", "十八反：乌头反贝母；附子为乌头子根，通行视为不宜同用（示例）。"),
            ("浙贝母", "相反", "十八反：乌头反贝母；附子为乌头子根，通行视为不宜同用（示例）。")],
      raw="回阳救逆，补火助阳，散寒止痛。",
      indications="亡阳虚脱，肢冷脉微，心阳不足，胸痹心痛，虚寒吐泻，脘腹冷痛，肾阳虚衰，阳痿宫冷，阴寒水肿，阳虚外感，寒湿痹痛。"),
    H("干姜", latin="Zingiber officinale Rosc.", family="姜科", part="干燥根茎", qi="热", wei=["辛"],
      meridian=["脾", "胃", "心", "肺", "肾"],
      effects=[("温里", "温中散寒", 3), ("温里", "回阳通脉", 2), ("化痰止咳", "温肺化饮", 2),
               ("止血", "温经止血", 3, "炮姜")],
      tags=[("zoushou", "能走能守", "干姜"), ("zoushou", "守而不走", "炮姜"), ("zaorun", "燥", "干姜")],
      procs={"干姜": "温中散寒，回阳通脉，能走能守。", "炮姜": "温经止血，温中止痛，守而不走。"},
      bingji=[("寒湿困脾", 2), ("痰湿阻肺", 2)],
      raw="温中散寒，回阳通脉，温肺化饮。",
      indications="脘腹冷痛，呕吐泄泻，肢冷脉微，寒饮喘咳。"),
    H("肉桂", latin="Cinnamomum cassia Presl", family="樟科", part="树皮", aliases=["桂皮", "玉桂", "官桂"],
      qi="热", wei=["辛", "甘"], meridian=["肾", "脾", "心", "肝"],
      effects=[("温里", "补火助阳", 3), ("温里", "引火归元", 2), ("温里", "散寒止痛", 2),
               ("温里", "温通经脉", 2)],
      bingji=[("寒湿困脾", 1), ("心血瘀阻", 1)],
      rels=[("赤石脂", "十九畏", "十九畏：官桂畏赤石脂（示例）。")],
      raw="补火助阳，引火归元，散寒止痛，温通经脉。",
      indications="阳痿宫冷，腰膝冷痛，肾虚作喘，虚阳上浮，眩晕目赤，心腹冷痛，虚寒吐泻，寒疝腹痛，痛经经闭，寒湿痹痛，胸痹心痛。"),
    H("吴茱萸", latin="Evodia rutaecarpa (Juss.) Benth.", family="芸香科", part="近成熟果实", aliases=["吴萸", "左力"],
      qi="热", wei=["辛", "苦"], du="小毒", meridian=["肝", "脾", "胃", "肾"],
      effects=[("温里", "散寒止痛", 3), ("理气", "降逆止呕", 2), ("温里", "助阳止泻", 2)],
      tags=[("zaorun", "燥")],
      bingji=[("寒湿困脾", 2), ("脾胃气滞", 2)],
      raw="散寒止痛，降逆止呕，助阳止泻。",
      indications="厥阴头痛，寒疝腹痛，寒湿脚气，经行腹痛，脘腹胀痛，呕吐吞酸，五更泄泻。"),
    H("丁香", latin="Syzygium aromaticum (L.) Merr. et L.M.Perry", family="桃金娘科", part="花蕾", aliases=["公丁香", "丁子香"],
      qi="温", wei=["辛"], meridian=["脾", "胃", "肾"],
      effects=[("温里", "温中降逆", 3), ("温里", "散寒止痛", 2), ("温里", "补肾助阳", 2)],
      bingji=[("寒湿困脾", 1), ("脾胃气滞", 1)],
      rels=[("郁金", "十九畏", "十九畏：丁香畏郁金（示例）。")],
      raw="温中降逆，补肾助阳。", indications="脾胃虚寒，呃逆呕吐，食少吐泻，心腹冷痛，肾虚阳痿。"),
    H("人参", latin="Panax ginseng C. A. Mey.", family="五加科", part="根", aliases=["红参", "白参", "生晒参"],
      qi="温", wei=["甘", "苦"], meridian=["脾", "肺", "心", "肾"],
      effects=[("补虚", "大补元气", 3), ("补虚", "补脾益肺", 3), ("补虚", "生津养血", 2), ("安神", "安神益智", 2)],
      rels=[("莱菔子", "相恶", "人参恶莱菔子（示例）。")],
      raw="大补元气，复脉固脱，补脾益肺，生津养血，安神益智。",
      indications="体虚欲脱，肢冷脉微，脾虚食少，肺虚喘咳，津伤口渴，内热消渴，气血亏虚，久病虚羸，惊悸失眠，阳痿宫冷。"),
    H("黄芪", latin="Astragalus membranaceus (Fisch.) Bge. var. mongholicus (Bge.) Hsiao", family="豆科", part="根",
      aliases=["绵芪", "北芪"], qi="温", wei=["甘"], meridian=["肺", "脾"],
      effects=[("补虚", "补气升阳", 3), ("收涩", "固表止汗", 2), ("祛湿", "利水消肿", 2),
               ("补虚", "生津养血", 2), ("补虚", "托毒生肌", 1)],
      procs={"生黄芪": "偏于固表、托毒、利水。", "炙黄芪": "偏于补中益气。"},
      rels=[("茯苓", "相使", "黄芪配茯苓，益气利水，茯苓为辅（示例）。")],
      raw="补气升阳，固表止汗，利水消肿，生津养血，行滞通痹，托毒排脓，敛疮生肌。",
      indications="气虚乏力，食少便溏，中气下陷，久泻脱肛，便血崩漏，表虚自汗，气虚水肿，内热消渴，血虚萎黄，痈疽难溃，久溃不敛。"),
    H("白术", latin="Atractylodes macrocephala Koidz.", family="菊科", part="根茎", aliases=["于术", "冬术"],
      qi="温", wei=["甘", "苦"], meridian=["脾", "胃"],
      effects=[("补虚", "健脾益气", 3), ("祛湿", "燥湿利水", 2), ("收涩", "固表止汗", 1), ("其他", "安胎", 1)],
      tags=[("zoushou", "守而不走")],
      procs={"生白术": "健脾益气，燥湿利水。", "麸炒白术": "缓和燥性，增强健脾益气。"},
      bingji=[("湿阻中焦", 2), ("痰湿中阻", 1)],
      raw="健脾益气，燥湿利水，止汗，安胎。",
      indications="脾虚食少，腹胀泄泻，痰饮眩悸，水肿，自汗，胎动不安。"),
    H("山药", latin="Dioscorea opposita Thunb.", family="薯蓣科", part="根茎", aliases=["怀山药", "淮山", "薯蓣"],
      qi="平", wei=["甘"], meridian=["脾", "肺", "肾"],
      effects=[("补虚", "补脾养胃", 3), ("补虚", "生津益肺", 2), ("补虚", "补肾涩精", 2)],
      raw="补脾养胃，生津益肺，补肾涩精。",
      indications="脾虚食少，久泻不止，肺虚喘咳，肾虚遗精，带下，尿频，虚热消渴。"),
    H("甘草", latin="Glycyrrhiza uralensis Fisch.", family="豆科", part="根及根茎", aliases=["国老", "甜草", "生甘草"],
      qi="平", wei=["甘"], meridian=["心", "肺", "脾", "胃"],
      effects=[("补虚", "补脾益气", 3), ("清热", "清热解毒", 2), ("化痰止咳", "祛痰止咳", 2),
               ("其他", "缓急止痛", 2), ("其他", "调和诸药", 2)],
      procs={"生甘草": "偏于清热解毒。", "炙甘草": "偏于补脾益气、缓急止痛。"},
      guiding=[{"role": "shiyao", "quote": "甘草调和诸药，常为使药（示例整理）。", "ref": 1}],
      rels=[("甘遂", "相反", "十八反：甘草反甘遂（示例）。")],
      raw="补脾益气，清热解毒，祛痰止咳，缓急止痛，调和诸药。",
      indications="脾胃虚弱，倦怠乏力，心悸气短，咳嗽痰多，脘腹、四肢挛急疼痛，痈肿疮毒，缓解药物毒性、烈性。"),
    H("大枣", latin="Ziziphus jujuba Mill.", family="鼠李科", part="成熟果实", aliases=["红枣", "干枣", "美枣"],
      qi="温", wei=["甘"], meridian=["脾", "胃", "心"],
      effects=[("补虚", "补中益气", 2), ("安神", "养血安神", 2), ("其他", "缓和药性", 1)],
      guiding=[{"role": "yaoyin", "quote": "大枣常作方后药引，调和脾胃与药性（示例整理）。", "ref": 1}],
      raw="补中益气，养血安神。", indications="脾虚食少，乏力便溏，妇人脏躁，失眠。"),
    H("杜仲", latin="Eucommia ulmoides Oliv.", family="杜仲科", part="树皮", aliases=["思仙", "木绵", "玉丝皮"],
      qi="温", wei=["甘"], meridian=["肝", "肾"],
      effects=[("补虚", "补肝肾", 3), ("补虚", "强筋骨", 3), ("其他", "安胎", 1)],
      raw="补肝肾，强筋骨，安胎。",
      indications="肝肾不足，腰膝酸痛，筋骨无力，头晕目眩，妊娠漏血，胎动不安。"),
    H("熟地黄", latin="Rehmannia glutinosa Libosch.", family="玄参科", part="块根（经蒸晒炮制）", aliases=["熟地", "大熟地"],
      qi="温", wei=["甘"], meridian=["肝", "肾"],
      effects=[("补虚", "补血滋阴", 3), ("补虚", "益精填髓", 2)],
      tags=[("zaorun", "润"), ("gangrou", "柔")],
      raw="补血滋阴，益精填髓。",
      indications="血虚萎黄，心悸怔忡，月经不调，崩漏下血，肝肾阴虚，腰膝酸软，骨蒸潮热，盗汗遗精，内热消渴，眩晕，耳鸣，须发早白。"),
    H("当归", latin="Angelica sinensis (Oliv.) Diels", family="伞形科", part="根", aliases=["秦归", "云归", "岷当归"],
      qi="温", wei=["甘", "辛"], meridian=["肝", "心", "脾"],
      effects=[("补虚", "补血", 3), ("活血", "活血", 2), ("活血", "调经止痛", 2), ("泻下", "润肠通便", 2)],
      tags=[("zaorun", "润")], bingji=[("瘀血阻络", 1)],
      raw="补血活血，调经止痛，润肠通便。",
      indications="血虚萎黄，眩晕心悸，月经不调，经闭痛经，虚寒腹痛，风湿痹痛，跌扑损伤，痈疽疮疡，肠燥便秘。"),
    H("白芍", latin="Paeonia lactiflora Pall.", family="毛茛科", part="根", aliases=["杭白芍", "亳白芍", "白芍药"],
      qi="寒", wei=["苦", "酸"], meridian=["肝", "脾"],
      effects=[("补虚", "养血调经", 3), ("收涩", "敛阴止汗", 2), ("理气", "柔肝止痛", 2),
               ("平肝息风", "平抑肝阳", 1)],
      bingji=[("肝郁气滞", 1), ("肝郁化火", 1)],
      raw="养血调经，敛阴止汗，柔肝止痛，平抑肝阳。",
      indications="血虚萎黄，月经不调，自汗，盗汗，胁痛，腹痛，四肢挛痛，头痛眩晕。"),
    H("麦冬", latin="Ophiopogon japonicus (Thunb.) Ker-Gawl.", family="百合科", part="块根", aliases=["麦门冬", "寸冬"],
      qi="寒", wei=["甘", "苦"], meridian=["心", "肺", "胃"],
      effects=[("补虚", "养阴润肺", 3), ("补虚", "益胃生津", 2), ("安神", "清心除烦", 2)],
      tags=[("zaorun", "润")],
      raw="养阴生津，润肺清心。",
      indications="肺燥干咳，阴虚劳嗽，喉痹咽痛，津伤口渴，内热消渴，心烦失眠，肠燥便秘。"),
    H("百合", latin="Lilium lancifolium Thunb.", family="百合科", part="肉质鳞叶", qi="寒", wei=["甘"],
      meridian=["心", "肺"],
      effects=[("补虚", "养阴润肺", 3), ("安神", "清心安神", 2)],
      tags=[("zaorun", "润")],
      raw="养阴润肺，清心安神。", indications="阴虚燥咳，劳嗽咳血，虚烦惊悸，失眠多梦，精神恍惚。"),
    H("枸杞子", latin="Lycium barbarum L.", family="茄科", part="成熟果实", aliases=["枸杞", "甘枸杞", "西枸杞"],
      qi="平", wei=["甘"], meridian=["肝", "肾"],
      effects=[("补虚", "滋补肝肾", 3), ("补虚", "益精明目", 2)],
      tags=[("zaorun", "润")],
      raw="滋补肝肾，益精明目。",
      indications="虚劳精亏，腰膝酸痛，眩晕耳鸣，阳痿遗精，内热消渴，血虚萎黄，目昏不明。"),
    H("北沙参", latin="Glehnia littoralis Fr. Schmidt ex Miq.", family="伞形科", part="根", aliases=["沙参", "莱阳沙参", "辽沙参"],
      qi="寒", wei=["甘", "苦"], meridian=["肺", "胃"],
      effects=[("补虚", "养阴清肺", 3), ("补虚", "益胃生津", 2)],
      tags=[("zaorun", "润")],
      raw="养阴清肺，益胃生津。", indications="肺热燥咳，劳嗽痰血，胃阴不足，热病津伤，咽干口渴。"),
])

HERBS.extend([
    H("酸枣仁", latin="Ziziphus jujuba Mill. var. spinosa (Bunge) Hu ex H. F. Chou", family="鼠李科", part="成熟种子",
      aliases=["枣仁", "酸枣核"], qi="平", wei=["甘", "酸"], meridian=["肝", "胆", "心"],
      effects=[("安神", "养心安神", 3), ("收涩", "敛汗生津", 2)],
      raw="养心补肝，宁心安神，敛汗，生津。", indications="虚烦不眠，惊悸多梦，体虚多汗，津伤口渴。"),
    H("柏子仁", latin="Platycladus orientalis (L.) Franco", family="柏科", part="成熟种仁", aliases=["柏实", "柏子仁"],
      qi="平", wei=["甘"], meridian=["心", "肾", "大肠"],
      effects=[("安神", "养心安神", 3), ("泻下", "润肠通便", 2)],
      tags=[("zaorun", "润")],
      raw="养心安神，润肠通便，止汗。", indications="阴血不足，虚烦失眠，心悸怔忡，肠燥便秘，阴虚盗汗。"),
    H("远志", latin="Polygala tenuifolia Willd.", family="远志科", part="根", aliases=["远志肉", "小草"],
      qi="温", wei=["苦", "辛"], meridian=["心", "肾", "肺"],
      effects=[("安神", "安神益智", 3), ("安神", "交通心肾", 2), ("化痰止咳", "祛痰开窍", 2)],
      bingji=[("痰蒙心窍", 2)],
      raw="安神益智，交通心肾，祛痰，消肿。",
      indications="心肾不交引起的失眠多梦、健忘惊悸、神志恍惚，咳痰不爽，疮疡肿毒，乳房肿痛。"),
    H("合欢皮", latin="Albizia julibrissin Durazz.", family="豆科", part="树皮", aliases=["合昏皮", "夜合皮"],
      qi="平", wei=["甘"], meridian=["心", "肝", "肺"],
      effects=[("安神", "解郁安神", 3), ("活血", "活血消肿", 2)],
      bingji=[("肝郁气滞", 2)],
      raw="解郁安神，活血消肿。", indications="心神不安，忧郁失眠，肺痈，疮肿，跌扑伤痛。"),
    H("龙骨", latin="Os Draconis", family="古代哺乳动物骨骼化石", part="化石", aliases=["五花龙骨", "白龙骨"],
      qi="平", wei=["甘", "涩"], meridian=["心", "肝", "肾"],
      effects=[("安神", "重镇安神", 3), ("平肝息风", "平肝潜阳", 2), ("收涩", "收敛固涩", 2)],
      tags=[("qingzhong", "重")],
      raw="镇惊安神，平肝潜阳，收敛固涩。",
      indications="心神不宁，心悸失眠，惊痫癫狂，肝阳眩晕，滑脱诸证，湿疮痒疹，疮疡久溃不敛。"),
    H("天麻", latin="Gastrodia elata Bl.", family="兰科", part="块茎", aliases=["明天麻", "赤箭", "定风草"],
      qi="平", wei=["甘"], meridian=["肝"],
      effects=[("平肝息风", "息风止痉", 3), ("平肝息风", "平抑肝阳", 3), ("祛风湿", "祛风通络", 2)],
      bingji=[("风痰上扰", 3), ("瘀血阻络", 1)],
      raw="息风止痉，平抑肝阳，祛风通络。",
      indications="小儿惊风，癫痫抽搐，破伤风，头痛眩晕，手足不遂，肢体麻木，风湿痹痛。"),
    H("钩藤", latin="Uncaria rhynchophylla (Miq.) Miq. ex Havil.", family="茜草科", part="带钩茎枝", aliases=["双钩藤", "钩丁"],
      qi="凉", wei=["甘"], meridian=["肝", "心包"],
      effects=[("平肝息风", "息风止痉", 3), ("平肝息风", "清热平肝", 3)],
      bingji=[("肝郁化火", 2)],
      raw="息风定惊，清热平肝。",
      indications="肝风内动，惊痫抽搐，高热惊厥，感冒夹惊，小儿惊啼，妊娠子痫，头痛眩晕。"),
    H("陈皮", latin="Citrus reticulata Blanco", family="芸香科", part="成熟果皮", aliases=["橘皮", "广陈皮", "新会皮"],
      qi="温", wei=["辛", "苦"], meridian=["肺", "脾"],
      effects=[("理气", "理气健脾", 3), ("化痰止咳", "燥湿化痰", 3)],
      tags=[("zaorun", "燥")],
      bingji=[("脾胃气滞", 3), ("痰湿中阻", 2), ("痰湿阻肺", 2), ("湿阻中焦", 1)],
      raw="理气健脾，燥湿化痰。", indications="脘腹胀满，食少吐泻，咳嗽痰多。"),
    H("青皮", latin="Citrus reticulata Blanco", family="芸香科", part="幼果或未成熟果实的果皮", aliases=["青橘皮", "四花青皮"],
      qi="温", wei=["苦", "辛"], meridian=["肝", "胆", "胃"],
      effects=[("理气", "疏肝破气", 3), ("消食", "消积化滞", 2)],
      bingji=[("肝郁气滞", 3), ("食积", 2), ("脾胃气滞", 2)],
      raw="疏肝破气，消积化滞。",
      indications="肝郁气滞，胸胁胀痛，疝气疼痛，乳癖，乳痈，食积气滞，脘腹胀痛。"),
    H("枳实", latin="Citrus aurantium L.", family="芸香科", part="幼果", aliases=["鹅眼枳实", "江枳实"],
      qi="寒", wei=["苦", "辛", "酸"], meridian=["脾", "胃"],
      effects=[("理气", "破气消积", 3), ("化痰止咳", "化痰散痞", 2)],
      bingji=[("食积", 3), ("脾胃气滞", 3), ("中焦痞塞", 3), ("痰湿中阻", 1)],
      raw="破气消积，化痰散痞。",
      indications="积滞内停，痞满胀痛，泻痢后重，大便不通，痰滞气阻，胸痹，结胸，脏器下垂。"),
    H("木香", latin="Aucklandia costus Falc.", family="菊科", part="根", aliases=["广木香", "云木香", "川木香"],
      qi="温", wei=["辛", "苦"], meridian=["脾", "胃", "大肠", "三焦经", "胆"],
      effects=[("理气", "行气止痛", 3), ("消食", "健脾消食", 2)],
      bingji=[("脾胃气滞", 3), ("肠道气滞", 2), ("食积", 2), ("中焦痞塞", 2)],
      raw="行气止痛，健脾消食。", indications="胸胁胀痛，脘腹冷痛，里急后重，食积不消，不思饮食。"),
    H("香附", latin="Cyperus rotundus L.", family="莎草科", part="根茎", aliases=["莎草根", "雷公头", "香附子"],
      qi="平", wei=["辛", "苦", "甘"], meridian=["肝", "脾", "三焦经"],
      effects=[("理气", "疏肝解郁", 3), ("理气", "理气宽中", 2), ("理气", "理气调经", 2)],
      bingji=[("肝郁气滞", 3), ("脾胃气滞", 2)],
      raw="疏肝解郁，理气宽中，调经止痛。",
      indications="肝郁气滞，胸胁胀痛，疝气疼痛，乳房胀痛，月经不调，经闭痛经，脘腹痞闷，纳呆食少。"),
    H("川楝子", latin="Melia toosendan Sieb. et Zucc.", family="楝科", part="成熟果实", aliases=["金铃子", "川楝实"],
      qi="寒", wei=["苦"], du="小毒", meridian=["肝", "小肠", "膀胱"],
      effects=[("理气", "疏肝泄热", 2), ("理气", "行气止痛", 3), ("其他", "杀虫疗癣", 1)],
      bingji=[("肝郁化火", 3), ("肝郁气滞", 3)],
      raw="疏肝泄热，行气止痛，杀虫。", indications="肝郁化火，胸胁、脘腹胀痛，疝气疼痛，虫积腹痛；外治头癣。"),
    H("厚朴", latin="Magnolia officinalis Rehd. et Wils.", family="木兰科", part="干皮、根皮及枝皮", aliases=["川朴", "紫油厚朴"],
      qi="温", wei=["苦", "辛"], meridian=["脾", "胃", "肺", "大肠"],
      effects=[("理气", "下气除满", 3), ("化痰止咳", "燥湿消痰", 3)],
      tags=[("zaorun", "燥")],
      bingji=[("湿阻中焦", 3), ("脾胃气滞", 3), ("中焦痞塞", 2), ("痰湿阻肺", 2), ("痰湿中阻", 2), ("食积", 1)],
      raw="燥湿消痰，下气除满。", indications="湿滞伤中，脘痞吐泻，食积气滞，腹胀便秘，痰饮喘咳。"),
])

HERBS.extend([
    H("苍术", latin="Atractylodes lancea (Thunb.) DC.", family="菊科", part="根茎", aliases=["茅苍术", "北苍术"],
      qi="温", wei=["辛", "苦"], meridian=["脾", "胃", "肝"],
      effects=[("祛湿", "燥湿健脾", 3), ("解表", "祛风散寒", 2), ("其他", "明目", 1)],
      tags=[("zoushou", "走而不守"), ("zaorun", "燥"), ("gangrou", "刚")],
      bingji=[("湿阻中焦", 3), ("寒湿困脾", 3), ("痰湿中阻", 1)],
      raw="燥湿健脾，祛风散寒，明目。",
      indications="湿阻中焦，脘腹胀满，泄泻，水肿，脚气痿蹙，风湿痹痛，风寒感冒，夜盲，眼目昏涩。"),
    H("茯苓", latin="Poria cocos (Schw.) Wolf", family="多孔菌科", part="菌核", aliases=["云苓", "白茯苓", "茯菟"],
      qi="平", wei=["甘", "淡"], meridian=["心", "肺", "脾", "肾"],
      effects=[("祛湿", "利水渗湿", 3), ("补虚", "健脾", 2), ("安神", "宁心安神", 3)],
      bingji=[("湿阻中焦", 2), ("痰湿中阻", 2)],
      raw="利水渗湿，健脾，宁心。",
      indications="水肿尿少，痰饮眩悸，脾虚食少，便溏泄泻，心神不安，惊悸失眠。"),
    H("薏苡仁", latin="Coix lacryma-jobi L. var. ma-yuen (Roman.) Stapf", family="禾本科", part="成熟种仁", aliases=["薏米", "苡仁", "米仁"],
      qi="凉", wei=["甘", "淡"], meridian=["脾", "胃", "肺"],
      effects=[("祛湿", "利水渗湿", 3), ("祛湿", "健脾止泻", 2), ("清热", "清热排脓", 2)],
      bingji=[("湿阻中焦", 2), ("痰热壅肺", 1)],
      raw="利水渗湿，健脾止泻，除痹，排脓，解毒散结。",
      indications="水肿，脚气，小便不利，脾虚泄泻，湿痹拘挛，肺痈，肠痈，赘疣，癌肿。"),
    H("泽泻", latin="Alisma orientalis (Sam.) Juzep.", family="泽泻科", part="块茎", aliases=["建泽泻", "福泽泻"],
      qi="寒", wei=["甘", "淡"], meridian=["肾", "膀胱"],
      effects=[("祛湿", "利水渗湿", 3), ("清热", "泄热", 2), ("祛湿", "化浊降脂", 1)],
      bingji=[("下焦湿热", 2), ("膀胱湿热", 2)],
      raw="利水渗湿，泄热，化浊降脂。",
      indications="小便不利，水肿胀满，泄泻尿少，痰饮眩晕，热淋涩痛，高脂血症。"),
    H("车前子", latin="Plantago asiatica L.", family="车前科", part="成熟种子", aliases=["车前实", "凤眼前仁"],
      qi="寒", wei=["甘"], meridian=["肝", "肾", "肺", "小肠"],
      effects=[("祛湿", "利尿通淋", 3), ("祛湿", "渗湿止泻", 2), ("清热", "清肝明目", 2), ("化痰止咳", "祛痰", 2)],
      bingji=[("下焦湿热", 3), ("膀胱湿热", 2)],
      raw="清热利尿通淋，渗湿止泻，明目，祛痰。",
      indications="热淋涩痛，水肿胀满，暑湿泄泻，目赤肿痛，痰热咳嗽。"),
    H("茵陈", latin="Artemisia scoparia Waldst. et Kit.", family="菊科", part="地上部分", aliases=["绵茵陈", "茵陈蒿"],
      qi="寒", wei=["苦", "辛"], meridian=["脾", "胃", "肝", "胆"],
      effects=[("祛湿", "清热利湿", 3), ("祛湿", "利胆退黄", 3)],
      bingji=[("肝胆湿热", 3), ("湿热蕴结", 2), ("湿阻中焦", 1)],
      raw="清利湿热，利胆退黄。", indications="黄疸尿少，湿温暑湿，湿疮瘙痒。"),
    H("砂仁", latin="Amomum villosum Lour.", family="姜科", part="成熟果实", aliases=["春砂仁", "阳春砂", "缩砂仁"],
      qi="温", wei=["辛"], meridian=["脾", "胃", "肾"],
      effects=[("祛湿", "化湿开胃", 3), ("温里", "温脾止泻", 2), ("理气", "理气安胎", 2)],
      bingji=[("湿阻中焦", 3), ("寒湿困脾", 2), ("脾胃气滞", 2), ("痰湿中阻", 1)],
      raw="化湿开胃，温脾止泻，理气安胎。",
      indications="湿浊中阻，脘痞不饥，脾胃虚寒，呕吐泄泻，妊娠恶阻，胎动不安。"),
    H("藿香", latin="Agastache rugosa (Fisch. et Mey.) O. Ktze.", family="唇形科", part="地上部分", aliases=["土藿香", "川藿香", "广藿香"],
      qi="温", wei=["辛"], meridian=["脾", "胃", "肺"],
      effects=[("祛湿", "芳香化湿", 3), ("理气", "和中止呕", 2)],
      bingji=[("湿阻中焦", 3), ("寒湿困脾", 2), ("脾胃气滞", 2)],
      raw="芳香化浊，和中止呕，发表解暑。",
      indications="湿浊中阻，脘痞呕吐，暑湿表证，湿温初起，发热倦怠，胸闷不舒，寒湿闭暑，腹痛吐泻，鼻渊头痛。"),
    H("半夏", latin="Pinellia ternata (Thunb.) Breit.", family="天南星科", part="块茎", aliases=["三叶半夏", "地文", "守田"],
      qi="温", wei=["辛"], du="有毒", meridian=["脾", "胃", "肺"],
      effects=[("化痰止咳", "燥湿化痰", 3), ("理气", "降逆止呕", 3), ("理气", "消痞散结", 2)],
      tags=[("zaorun", "燥")],
      procs={"生半夏": "有毒，内服须经炮制。", "清半夏": "降低毒性，长于化痰。",
             "姜半夏": "降低毒性，长于降逆止呕。", "法半夏": "降低毒性，长于燥湿化痰。"},
      bingji=[("痰湿阻肺", 3), ("痰湿中阻", 3), ("中焦痞塞", 3), ("脾胃气滞", 2), ("湿阻中焦", 2)],
      rels=[("生姜", "相畏", "半夏畏生姜（示例）。")],
      raw="燥湿化痰，降逆止呕，消痞散结。",
      indications="湿痰寒痰，咳喘痰多，痰饮眩悸，风痰眩晕，痰厥头痛，呕吐反胃，胸脘痞闷，梅核气；外治痈肿痰核。"),
    H("天南星", latin="Arisaema erubescens (Wall.) Schott", family="天南星科", part="块茎", aliases=["南星", "虎掌"],
      qi="温", wei=["苦", "辛"], du="有毒", meridian=["肺", "肝", "脾"],
      effects=[("化痰止咳", "燥湿化痰", 3), ("平肝息风", "祛风解痉", 2), ("其他", "消肿散结", 1)],
      tags=[("zaorun", "燥")],
      procs={"生天南星": "有毒，内服须经炮制。", "制天南星": "降低毒性，增强燥湿化痰。"},
      bingji=[("痰湿阻肺", 3), ("风痰上扰", 3), ("痰蒙心窍", 2), ("痰湿中阻", 2)],
      raw="燥湿化痰，祛风止痉，散结消肿。",
      indications="顽痰咳嗽，风痰眩晕，中风痰壅，口眼歪斜，半身不遂，癫痫，惊风，破伤风；外用治痈肿，蛇虫咬伤。"),
    H("白芥子", latin="Sinapis alba L.", family="十字花科", part="成熟种子", aliases=["芥子", "白芥"],
      qi="温", wei=["辛"], meridian=["肺"],
      effects=[("化痰止咳", "温肺豁痰", 3), ("化痰止咳", "利气散结", 2), ("祛风湿", "通络止痛", 1)],
      tags=[("zaorun", "燥")],
      bingji=[("痰湿阻肺", 3)],
      raw="温肺豁痰利气，散结通络止痛。",
      indications="寒痰喘咳，胸胁胀痛，痰滞经络，关节麻木、疼痛，痰湿流注，阴疽肿毒。"),
    H("桔梗", latin="Platycodon grandiflorus (Jacq.) A. DC.", family="桔梗科", part="根", aliases=["苦桔梗", "白桔梗", "铃铛花"],
      qi="平", wei=["苦", "辛"], meridian=["肺"],
      effects=[("化痰止咳", "宣肺利咽", 3), ("化痰止咳", "祛痰排脓", 2)],
      tags=[("qingzhong", "轻")],
      guiding=[{"role": "yinjing", "kind": "fangwei", "dir": "up", "quote": "桔梗载药上行（舟楫之剂）。", "ref": 3},
               {"role": "yinjing", "kind": "jingluo", "target": "肺", "quote": "桔梗为舟楫之剂，载药上行入肺（示例整理）。", "ref": 3}],
      bingji=[("肺气壅滞", 2), ("痰湿阻肺", 1), ("痰热壅肺", 1)],
      raw="宣肺，利咽，祛痰，排脓。", indications="咳嗽痰多，胸闷不畅，咽痛音哑，肺痈吐脓。"),
    H("川贝母", latin="Fritillaria cirrhosa D. Don", family="百合科", part="鳞茎", aliases=["松贝", "青贝", "炉贝"],
      qi="寒", wei=["苦", "甘"], meridian=["肺", "心"],
      effects=[("化痰止咳", "清热润肺", 3), ("化痰止咳", "化痰止咳", 2), ("清热", "散结消肿", 2)],
      tags=[("zaorun", "润")],
      bingji=[("痰热壅肺", 2)],
      raw="清热润肺，化痰止咳，散结消痈。",
      indications="肺热燥咳，干咳少痰，阴虚劳嗽，痰中带血，瘰疬，乳痈，肺痈。"),
    H("浙贝母", latin="Fritillaria thunbergii Miq.", family="百合科", part="鳞茎", aliases=["象贝", "大贝", "元宝贝"],
      qi="寒", wei=["苦"], meridian=["肺", "心"],
      effects=[("化痰止咳", "清热化痰", 3), ("清热", "散结消肿", 2)],
      bingji=[("痰热壅肺", 3), ("肺气壅滞", 1)],
      raw="清热化痰止咳，解毒散结消痈。",
      indications="风热咳嗽，痰火咳嗽，肺痈，乳痈，瘰疬，疮毒。"),
    H("瓜蒌", latin="Trichosanthes kirilowii Maxim.", family="葫芦科", part="成熟果实", aliases=["栝楼", "全瓜蒌", "药瓜"],
      qi="寒", wei=["甘", "苦"], meridian=["肺", "胃", "大肠"],
      effects=[("化痰止咳", "清热涤痰", 3), ("化痰止咳", "宽胸散结", 2), ("泻下", "润肠通便", 2)],
      tags=[("zaorun", "润")],
      bingji=[("痰热壅肺", 3), ("心血瘀阻", 1)],
      raw="清热涤痰，宽胸散结，润燥滑肠。",
      indications="肺热咳嗽，痰浊黄稠，胸痹心痛，结胸痞满，乳痈，肺痈，肠痈，大便秘结。"),
    H("苦杏仁", latin="Prunus armeniaca L.", family="蔷薇科", part="成熟种子", aliases=["杏仁", "北杏仁", "光杏仁"],
      qi="温", wei=["苦"], du="小毒", meridian=["肺", "大肠"],
      effects=[("化痰止咳", "降气止咳平喘", 3), ("泻下", "润肠通便", 2)],
      bingji=[("肺气壅滞", 3), ("痰湿阻肺", 2), ("痰热壅肺", 1)],
      raw="降气止咳平喘，润肠通便。", indications="咳嗽气喘，胸满痰多，肠燥便秘。"),
    H("紫苏子", latin="Perilla frutescens (L.) Britt.", family="唇形科", part="成熟果实", aliases=["苏子", "黑苏子", "野麻子"],
      qi="温", wei=["辛"], meridian=["肺", "大肠"],
      effects=[("化痰止咳", "降气化痰", 3), ("化痰止咳", "止咳平喘", 2), ("泻下", "润肠通便", 2)],
      bingji=[("痰湿阻肺", 3), ("肺气壅滞", 3)],
      raw="降气化痰，止咳平喘，润肠通便。", indications="痰壅气逆，咳嗽气喘，肠燥便秘。"),
    H("桑白皮", latin="Morus alba L.", family="桑科", part="根皮", aliases=["桑皮", "桑根白皮", "白桑皮"],
      qi="寒", wei=["甘"], meridian=["肺"],
      effects=[("化痰止咳", "泻肺平喘", 3), ("祛湿", "利水消肿", 2)],
      bingji=[("痰热壅肺", 3), ("肺气壅滞", 3)],
      raw="泻肺平喘，利水消肿。", indications="肺热喘咳，水肿胀满尿少，面目肌肤浮肿。"),
    H("葶苈子", latin="Descurainia sophia (L.) Webb ex Prantl", family="十字花科", part="成熟种子", aliases=["播娘蒿子", "甜葶苈"],
      qi="寒", wei=["苦", "辛"], meridian=["肺", "膀胱"],
      effects=[("化痰止咳", "泻肺平喘", 3), ("祛湿", "利水消肿", 2)],
      bingji=[("痰湿阻肺", 3), ("痰热壅肺", 2), ("肺气壅滞", 3)],
      raw="泻肺平喘，行水消肿。",
      indications="痰涎壅肺，喘咳痰多，胸胁胀满，不得平卧，胸腹水肿，小便不利。"),
    H("川芎", latin="Ligusticum chuanxiong Hort.", family="伞形科", part="根茎", aliases=["芎藭", "京芎", "西芎"],
      qi="温", wei=["辛"], meridian=["肝", "胆", "心包"],
      effects=[("活血", "活血行气", 3), ("祛风湿", "祛风止痛", 3)],
      bingji=[("肝郁气滞", 2), ("气滞血瘀", 3), ("瘀血阻络", 2), ("心血瘀阻", 2)],
      raw="活血行气，祛风止痛。",
      indications="胸痹心痛，胸胁刺痛，跌扑肿痛，月经不调，经闭痛经，癥瘕腹痛，头痛，风湿痹痛。"),
    H("丹参", latin="Salvia miltiorrhiza Bge.", family="唇形科", part="根及根茎", aliases=["赤参", "紫丹参", "红根"],
      qi="寒", wei=["苦"], meridian=["心", "肝"],
      effects=[("活血", "活血祛瘀", 3), ("活血", "通经止痛", 2), ("安神", "清心除烦", 2), ("清热", "凉血消痈", 1)],
      bingji=[("心血瘀阻", 3), ("气滞血瘀", 2), ("瘀血阻络", 2), ("瘀热互结", 1)],
      raw="活血祛瘀，通经止痛，清心除烦，凉血消痈。",
      indications="胸痹心痛，脘腹胁痛，癥瘕积聚，热痹疼痛，心烦不眠，月经不调，痛经经闭，疮疡肿痛。"),
    H("桃仁", latin="Prunus persica (L.) Batsch", family="蔷薇科", part="成熟种子", aliases=["毛桃仁", "桃核仁"],
      qi="平", wei=["苦", "甘"], du="小毒", meridian=["心", "肝", "大肠"],
      effects=[("活血", "活血化瘀", 3), ("泻下", "润肠通便", 2), ("化痰止咳", "止咳平喘", 1)],
      bingji=[("瘀血阻络", 2), ("心血瘀阻", 2), ("气滞血瘀", 2), ("腑气不通", 1)],
      raw="活血祛瘀，润肠通便，止咳平喘。",
      indications="经闭痛经，癥瘕痞块，肺痈肠痈，跌扑损伤，肠燥便秘，咳嗽气喘。"),
    H("红花", latin="Carthamus tinctorius L.", family="菊科", part="花", aliases=["草红花", "刺红花", "红蓝花"],
      qi="温", wei=["辛"], meridian=["心", "肝"],
      effects=[("活血", "活血通经", 3), ("活血", "散瘀止痛", 2)],
      bingji=[("瘀血阻络", 3), ("气滞血瘀", 3), ("心血瘀阻", 2)],
      raw="活血通经，散瘀止痛。",
      indications="经闭，痛经，恶露不行，癥瘕痞块，胸痹心痛，瘀滞腹痛，胸胁刺痛，跌扑损伤，疮疡肿痛。"),
    H("牛膝", latin="Achyranthes bidentata Bl.", family="苋科", part="根", aliases=["怀牛膝", "百倍"],
      qi="平", wei=["苦", "甘", "酸"], meridian=["肝", "肾"],
      effects=[("活血", "活血通经", 3), ("补虚", "补肝肾", 2), ("补虚", "强筋骨", 2), ("祛湿", "利尿通淋", 2),
               ("活血", "引血下行", 2)],
      guiding=[{"role": "yinjing", "kind": "fangwei", "dir": "down", "quote": "牛膝引药下行。", "ref": 3}],
      bingji=[("瘀血阻络", 2), ("气滞血瘀", 1), ("下焦湿热", 1)],
      raw="逐瘀通经，补肝肾，强筋骨，利尿通淋，引血下行。",
      indications="经闭，痛经，腰膝酸痛，筋骨无力，淋证，水肿，头痛，眩晕，牙痛，口疮，吐血，衄血。"),
    H("郁金", latin="Curcuma aromatica Salisb.", family="姜科", part="块根", aliases=["玉金", "广郁金", "川郁金", "黄郁金"],
      qi="寒", wei=["辛", "苦"], meridian=["肝", "心", "肺"],
      effects=[("活血", "活血止痛", 3), ("理气", "行气解郁", 3), ("清热", "清心凉血", 2), ("祛湿", "利胆退黄", 2)],
      bingji=[("肝郁气滞", 3), ("肝郁化火", 2), ("心血瘀阻", 2), ("气滞血瘀", 3), ("肝胆湿热", 2), ("瘀热互结", 2)],
      raw="活血止痛，行气解郁，清心凉血，利胆退黄。",
      indications="胸胁刺痛，胸痹心痛，经闭痛经，乳房胀痛，热病神昏，癫痫发狂，血热吐衄，黄疸尿赤。"),
    H("三七", latin="Panax notoginseng (Burk.) F. H. Chen", family="五加科", part="根", aliases=["田七", "参三七", "金不换"],
      qi="温", wei=["甘", "苦"], meridian=["肝", "胃"],
      effects=[("止血", "化瘀止血", 3), ("活血", "活血止痛", 2)],
      bingji=[("瘀血阻络", 2), ("气滞血瘀", 2), ("心血瘀阻", 1)],
      raw="散瘀止血，消肿定痛。",
      indications="咯血，吐血，衄血，便血，崩漏，外伤出血，胸腹刺痛，跌扑肿痛。"),
])

HERBS.extend([
    H("白茅根", latin="Imperata cylindrica (L.) Beauv. var. major (Nees) C. E. Hubb.", family="禾本科", part="根茎",
      aliases=["茅根", "白茅", "丝茅草根"], qi="寒", wei=["甘"], meridian=["肺", "胃", "膀胱"],
      effects=[("止血", "凉血止血", 3), ("清热", "清热生津", 1), ("祛湿", "利尿通淋", 2)],
      bingji=[("膀胱湿热", 1)],
      raw="凉血止血，清热生津，利尿通淋。",
      indications="血热吐血，衄血，尿血，热病烦渴，湿热黄疸，水肿尿少，热淋涩痛。"),
    H("艾叶", latin="Artemisia argyi Levl. et Vant.", family="菊科", part="叶", aliases=["艾蒿", "蕲艾", "冰台"],
      qi="温", wei=["辛", "苦"], du="小毒", meridian=["肝", "脾", "肾"],
      effects=[("止血", "温经止血", 3), ("温里", "散寒止痛", 2), ("祛湿", "祛湿止痒", 1)],
      bingji=[("寒湿困脾", 1)],
      raw="温经止血，散寒止痛；外用祛湿止痒。",
      indications="吐血，衄血，崩漏，月经过多，胎漏下血，少腹冷痛，经寒不调，宫冷不孕；外治皮肤瘙痒。"),
    H("山楂", latin="Crataegus pinnatifida Bge.", family="蔷薇科", part="成熟果实", aliases=["山里红", "红果", "山里果"],
      qi="温", wei=["酸", "甘"], meridian=["脾", "胃", "肝"],
      effects=[("消食", "消食化积", 3), ("活血", "行气散瘀", 2), ("祛湿", "化浊降脂", 1)],
      bingji=[("食积", 3), ("脾胃气滞", 2), ("气滞血瘀", 1)],
      raw="消食健胃，行气散瘀，化浊降脂。",
      indications="肉食积滞，胃脘胀满，泻痢腹痛，瘀血经闭，产后瘀阻，心腹刺痛，胸痹心痛，疝气疼痛，高脂血症。"),
    H("莱菔子", latin="Raphanus sativus L.", family="十字花科", part="成熟种子", aliases=["萝卜子", "莱菔仁"],
      qi="平", wei=["辛", "甘"], meridian=["肺", "脾", "胃"],
      effects=[("消食", "消食除胀", 3), ("化痰止咳", "降气化痰", 2)],
      bingji=[("食积", 3), ("脾胃气滞", 3), ("痰湿阻肺", 2), ("肺气壅滞", 2)],
      raw="消食除胀，降气化痰。",
      indications="饮食停滞，脘腹胀痛，大便秘结，积滞泻痢，痰壅喘咳。"),
    H("大黄", latin="Rheum palmatum L.", family="蓼科", part="根及根茎", aliases=["川军", "将军", "锦纹", "生大黄"],
      qi="寒", wei=["苦"], meridian=["脾", "胃", "大肠", "肝", "心包"],
      effects=[("泻下", "泻下攻积", 3), ("清热", "清热泻火", 2), ("清热", "凉血解毒", 2),
               ("活血", "逐瘀通经", 2), ("祛湿", "利湿退黄", 1)],
      tags=[("zoushou", "走而不守", "生大黄")],
      procs={"生大黄": "泻下力强，走而不守。", "酒大黄": "善清上焦血分热毒，活血化瘀。",
             "熟大黄": "泻下力缓，泻火解毒。", "大黄炭": "凉血化瘀止血。"},
      bingji=[("食积", 3), ("腑气不通", 3), ("湿热蕴结", 2), ("瘀血阻络", 2), ("瘀热互结", 2), ("肝胆湿热", 1)],
      rels=[("芒硝", "相须", "大黄配芒硝，峻下热结，相须为用（示例）。")],
      raw="泻下攻积，清热泻火，凉血解毒，逐瘀通经，利湿退黄。",
      indications="实热积滞便秘，血热吐衄，目赤咽肿，痈肿疔疮，肠痈腹痛，瘀血经闭，产后瘀阻，跌打损伤，湿热痢疾，黄疸尿赤，淋证，水肿；外治烧烫伤。"),
    H("芒硝", latin="Natrii Sulfas", family="硫酸盐类矿物芒硝族芒硝", part="矿石精制品（主含含水硫酸钠）", aliases=["朴硝"],
      qi="寒", wei=["咸", "苦"], meridian=["胃", "大肠"],
      effects=[("泻下", "泻下通便", 3), ("泻下", "润燥软坚", 2), ("清热", "清火消肿", 1)],
      bingji=[("食积", 2), ("腑气不通", 3)],
      raw="泻下通便，润燥软坚，清火消肿。",
      indications="实热积滞，腹满胀痛，大便燥结，肠痈肿痛；外治乳痈，痔疮肿痛。"),
    H("甘遂", latin="Euphorbia kansui T. N. Liou ex T. P. Wang", family="大戟科", part="块根", aliases=["主田", "甘泽"],
      qi="寒", wei=["苦"], du="有毒", meridian=["肺", "肾", "大肠"],
      effects=[("泻下", "泻水逐饮", 3), ("其他", "消肿散结", 2)],
      raw="泻水逐饮，消肿散结。",
      indications="水肿胀满，胸腹积水，痰饮积聚，气逆咳喘，二便不利，风痰癫痫，痈肿疮毒。"),
    H("独活", latin="Angelica pubescens Maxim. f. biserrata Shan et Yuan", family="伞形科", part="根",
      aliases=["川独活", "资丘独活", "香独活"], qi="温", wei=["辛", "苦"], meridian=["肾", "膀胱"],
      effects=[("祛风湿", "祛风除湿", 3), ("祛风湿", "通痹止痛", 2)],
      raw="祛风除湿，通痹止痛。", indications="风寒湿痹，腰膝疼痛，少阴伏风头痛，风寒挟湿头痛。"),
    H("秦艽", latin="Gentiana macrophylla Pall.", family="龙胆科", part="根", aliases=["西秦艽", "左秦艽", "大秦艽"],
      qi="平", wei=["辛", "苦"], meridian=["胃", "肝", "胆"],
      effects=[("祛风湿", "祛风除湿", 3), ("祛风湿", "通络止痛", 2), ("清热", "清虚热", 2), ("祛湿", "清热利湿", 1)],
      bingji=[("肝胆湿热", 2)],
      raw="祛风湿，清湿热，止痹痛，退虚热。",
      indications="风湿痹痛，中风半身不遂，筋脉拘挛，骨节酸痛，湿热黄疸，骨蒸潮热，小儿疳积发热。"),
    H("石菖蒲", latin="Acorus tatarinowii Schott", family="天南星科", part="根茎", aliases=["菖蒲", "昌阳", "阳春雪"],
      qi="温", wei=["辛", "苦"], meridian=["心", "胃"],
      effects=[("开窍", "开窍豁痰", 3), ("开窍", "醒神益智", 2), ("祛湿", "化湿开胃", 2)],
      bingji=[("痰蒙心窍", 3), ("湿阻中焦", 2), ("中焦痞塞", 1)],
      raw="开窍豁痰，醒神益智，化湿开胃。",
      indications="神昏癫痫，健忘失眠，耳鸣耳聋，脘痞不饥，噤口下痢。"),
    H("五味子", latin="Schisandra chinensis (Turcz.) Baill.", family="木兰科", part="成熟果实", aliases=["北五味子", "玄及", "会及"],
      qi="温", wei=["酸", "甘"], meridian=["肺", "心", "肾"],
      effects=[("收涩", "收敛固涩", 3), ("补虚", "益气生津", 2), ("安神", "补肾宁心", 2)],
      raw="收敛固涩，益气生津，补肾宁心。",
      indications="久嗽虚喘，梦遗滑精，遗尿尿频，久泻不止，自汗盗汗，津伤口渴，内热消渴，心悸失眠。"),
    H("莲子", latin="Nelumbo nucifera Gaertn.", family="睡莲科", part="成熟种子", aliases=["莲肉", "湘莲", "建莲"],
      qi="平", wei=["甘", "涩"], meridian=["脾", "肾", "心"],
      effects=[("补虚", "补脾止泻", 3), ("收涩", "止带", 2), ("收涩", "益肾涩精", 2), ("安神", "养心安神", 2)],
      raw="补脾止泻，止带，益肾涩精，养心安神。", indications="脾虚泄泻，带下，遗精，心悸失眠。"),
    H("赤石脂", latin="Halloysitum Rubrum", family="硅酸盐类矿物多水高岭石族多水高岭石", part="矿石（主含含水硅酸铝）",
      aliases=["赤符", "红高岭", "石脂"], qi="温", wei=["甘", "酸", "涩"], meridian=["大肠", "胃"],
      effects=[("收涩", "涩肠止泻", 3), ("止血", "收敛止血", 2), ("其他", "生肌敛疮", 1)],
      raw="涩肠止泻，收敛止血，生肌敛疮。",
      indications="久泻久痢，大便出血，崩漏带下；外治疮疡久溃不敛，湿疮脓水浸淫。"),
    H("麻黄根", latin="Ephedra sinica Stapf", family="麻黄科", part="根及根茎", aliases=["苦椿菜"], qi="平", wei=["甘", "涩"],
      meridian=["心", "肺"],
      effects=[("收涩", "固表止汗", 3)],
      raw="固表止汗。", indications="自汗，盗汗。"),
])

TAG_CAT_LABEL = {
    "qi": "四气", "wei": "五味", "du": "毒性", "zoushou": "走守", "gangrou": "刚柔", "dongjing": "动静",
    "huanji": "缓急", "qingzhuo": "清浊", "houbo": "厚薄", "dingzoupo": "定走破", "li": "力",
    "zaorun": "燥润", "qingzhong": "轻重", "huanigan": "滑腻干",
}

# ==== GENERATE ====
def sql_lit(v):
    if v is None:
        return "NULL"
    if isinstance(v, (int, float)):
        return str(v)
    return "'" + str(v).replace("'", "''") + "'"


def multi_insert(table, cols, rows):
    assert rows, f"no rows for {table}"
    body = ",\n".join("(" + ",".join(sql_lit(v) for v in row) + ")" for row in rows)
    return f"INSERT INTO {table} ({','.join(cols)}) VALUES\n{body}"


def _name_sql(name):
    return "(SELECT id FROM herb WHERE name_cn = " + sql_lit(name) + ")"


def write_v4_additions(effect_code):
    """Name-based v4 upgrade script for existing databases with custom data.

    The normal seed (assets/seed/seed.json) uses fixed ids and is loaded for a
    fresh or pristine demo database.  An existing database may already contain
    user herbs / saved formulas with ids that collide with new built-ins, so
    this script inserts new variant herbs without ids and resolves every link
    by name.  It is idempotent and never deletes user herbs or formulas.
    """
    from variants import (
        ALIASES_TO_REMOVE_FROM_PARENT, RAW_ALIASES, ALIAS_ADDITIONS, RELINK_EXISTING,
    )

    by_name = {h["name"]: h for h in HERBS}
    out = []
    # Dictionaries first (OR IGNORE keeps any locally edited entries).
    ref_rows = [(i + 1, *r) for i, r in enumerate(REFS)]
    out.append("INSERT OR IGNORE INTO ref (id,title,author,era,note) VALUES\n" + ",\n".join(
        "(" + ",".join(sql_lit(v) for v in row) + ")" for row in ref_rows))
    tag_rows = []
    for cat, items in TAG_DICT.items():
        for code, label in items:
            tag_rows.append((code, cat, label, "enum", 1))
    out.append("INSERT OR IGNORE INTO tag_dict (code,cat,label,kind,ref_id) VALUES\n" + ",\n".join(
        "(" + ",".join(sql_lit(v) for v in row) + ")" for row in tag_rows))
    bj_rows = [(code, label, cat, 1) for label, (code, cat) in BINGJI.items()]
    out.append("INSERT OR IGNORE INTO bingji_dict (code,label,cat,ref_id) VALUES\n" + ",\n".join(
        "(" + ",".join(sql_lit(v) for v in row) + ")" for row in bj_rows))
    out.append(multi_insert("meridian_map", ["zangfu", "meridian"], list(MERIDIAN_MAP.items())).replace(
        "INSERT INTO", "INSERT OR IGNORE INTO", 1))
    effect_cats = {}
    for h in HERBS:
        for e in h["effects"]:
            old = effect_cats.get(e[1])
            if old is not None and old != e[0]:
                raise ValueError(f"effect {e[1]} category conflict while writing v4 additions")
            effect_cats[e[1]] = e[0]
    eff_rows = [(code, label, effect_cats[label], 1) for label, code in effect_code.items()]
    out.append("INSERT OR IGNORE INTO effect_dict (code,label,cat,ref_id) VALUES\n" + ",\n".join(
        "(" + ",".join(sql_lit(v) for v in row) + ")" for row in eff_rows))

    # Link already-existing separate herbs into a comparison family.
    for name in RELINK_EXISTING:
        h = by_name[name]
        out.append(
            "UPDATE herb SET " + ", ".join([
                "parent_id = " + _name_sql(h["_variant_parent"]),
                "variant_kind = " + sql_lit(h["_variant_kind"]),
                "variant_note = " + sql_lit(h["_variant_note"]),
            ]) + " WHERE name_cn = " + sql_lit(name))

    for base_name, bad in ALIASES_TO_REMOVE_FROM_PARENT.items():
        for alias in bad:
            out.append(
                "DELETE FROM herb_alias WHERE herb_id = " + _name_sql(base_name) +
                " AND alias = " + sql_lit(alias))
    for base_name, aliases in RAW_ALIASES.items():
        for alias in aliases:
            out.append(
                "INSERT OR IGNORE INTO herb_alias (herb_id, alias) VALUES (" +
                _name_sql(base_name) + ", " + sql_lit(alias) + ")")
    for base_name, aliases in ALIAS_ADDITIONS.items():
        for alias in aliases:
            out.append(
                "INSERT OR IGNORE INTO herb_alias (herb_id, alias) VALUES (" +
                _name_sql(base_name) + ", " + sql_lit(alias) + ")")

    # v1.3 had folded two processed forms into their base card.  New variants
    # carry those effects now; restore the old base rows to the raw monograph
    # (only when they still look like the built-in merged text, so deliberate
    # user edits are not overwritten).
    out.append(
        "UPDATE herb SET effect_raw = '解毒，消痈，截疟，润肠通便', "
        "indication_raw = '用于疮痈，瘰疬，风疹瘙痒，久疟体虚，肠燥便秘' "
        "WHERE name_cn = '何首乌' AND effect_raw LIKE '%制何首乌%'")
    out.append(
        "DELETE FROM herb_effect WHERE herb_id = " + _name_sql("何首乌") +
        " AND proc_id IS NULL AND ref_id = 6 AND code IN (SELECT code FROM effect_dict WHERE label IN "
        "('补肝肾','益精血','乌须发','强筋骨','化浊降脂'))")
    out.append(
        "UPDATE herb SET effect_raw = '散结消肿', indication_raw = '外用治痈肿，蛇虫咬伤' "
        "WHERE name_cn = '天南星' AND effect_raw = '燥湿化痰，祛风止痉，散结消肿'")
    out.append(
        "DELETE FROM herb_effect WHERE herb_id = " + _name_sql("天南星") +
        " AND proc_id IS NULL AND ref_id = 6 AND code IN (SELECT code FROM effect_dict WHERE label IN "
        "('燥湿化痰','祛风止痉'))")

    # Insert variant herb rows by name (no fixed id); populate children by
    # looking up the name again, so existing custom ids are untouched.
    new_variants = [h for h in HERBS if h.get("_source") == "bopu2020_variant"]
    for h in new_variants:
        cols = ("name_cn", "latin", "family", "part", "is_guide", "effect_raw", "indication_raw",
                "parent_id", "variant_kind", "variant_note")
        vals = (h["name"], h["latin"], h["family"], h["part"], None, h["raw"], h["indications"],
                _name_sql(h["_variant_parent"]), h["_variant_kind"], h["_variant_note"])
        out.append("INSERT OR IGNORE INTO herb (" + ",".join(cols) + ") VALUES (" +
                   ",".join(v if isinstance(v, str) and v.startswith("(SELECT") else sql_lit(v) for v in vals) + ")")

    for h in new_variants:
        name_sql = _name_sql(h["name"])
        for alias in h["aliases"]:
            out.append("INSERT OR IGNORE INTO herb_alias (herb_id, alias) VALUES (" +
                       name_sql + ", " + sql_lit(alias) + ")")
        # 四气、五味、毒性
        base_tags = []
        if h.get("_qi"):
            base_tags.append((TAG_LOOKUP[("qi", h["_qi"])], 6, "mid"))
        for w in h.get("_wei", []):
            base_tags.append((TAG_LOOKUP[("wei", w)], 6, "mid"))
        if h.get("_du"):
            base_tags.append((TAG_LOOKUP[("du", h["_du"])], 6, "mid"))
        for code, ref_id, conf in base_tags:
            out.append(
                "INSERT OR IGNORE INTO herb_tag (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (" +
                name_sql + ", NULL, " + sql_lit(code) + ", NULL, " + str(ref_id) + ", NULL, " + sql_lit(conf) + ")")
        for t in h.get("tags", []):
            cat, label = t[0], t[1]
            out.append(
                "INSERT OR IGNORE INTO herb_tag (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (" +
                name_sql + ", NULL, " + sql_lit(TAG_LOOKUP[(cat, label)]) + ", NULL, 1, NULL, 'low')")
        for organ in h.get("meridian", []):
            out.append(
                "INSERT OR IGNORE INTO herb_locus (herb_id, proc_id, sys, code, ref_id, quote) VALUES (" +
                name_sql + ", NULL, 'jingluo', " + sql_lit(organ) + ", 6, NULL)")
        for e in h.get("effects", []):
            cat, label, lv = e[0], e[1], e[2]
            out.append(
                "INSERT OR IGNORE INTO herb_effect (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (" +
                name_sql + ", NULL, " + sql_lit(effect_code[label]) + ", " + str(lv) + ", 6, NULL, 'mid')")

    # Base tags that used to hang off a proc_id (大黄 走而不守; 干姜 ...).
    for base_name in ("大黄", "干姜"):
        h = by_name[base_name]
        for t in h.get("tags", []):
            cat, label = t[0], t[1]
            out.append(
                "INSERT OR IGNORE INTO herb_tag (herb_id, proc_id, code, lv, ref_id, quote, conf) VALUES (" +
                _name_sql(base_name) + ", NULL, " + sql_lit(TAG_LOOKUP[(cat, label)]) + ", NULL, 1, NULL, 'low')")

    # Relations (including contraindications propagated to variants) by name.
    for h in HERBS:
        for other, cn_rel, quote in h.get("rels", []):
            out.append(
                "INSERT OR IGNORE INTO herb_rel (a_id, b_id, rel, ref_id, quote) VALUES (" +
                _name_sql(h["name"]) + ", " + _name_sql(other) + ", " + sql_lit(REL_MAP[cn_rel]) +
                ", 4, " + sql_lit(quote) + ")")

    path = ROOT / "assets/seed/v4_additions.json"
    path.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"  v4 additions written: {len(new_variants)} new variants, {len(out)} statements -> {path.relative_to(ROOT)}")


def schema_statements_from_dart():
    src = (ROOT / "lib/data/schema.dart").read_text(encoding="utf-8")
    pattern = re.compile(r"'''\n(.*?)'''|\"([^\"\n]*)\"|'([^'\n]*)'", re.S)
    stmts = []
    for marker in (
        "const List<String> schemaV1Statements = [",
        "const List<String> schemaV2Statements = [",
        "const List<String> schemaV4Statements = [",
        "const List<String> schemaV5Statements = [",
    ):
        block = src.split(marker, 1)[1].split("\n];", 1)[0]
        for m in pattern.finditer(block):
            if m.group(1) is not None:
                stmts.append(m.group(1))
            elif m.group(2) is not None:
                stmts.append(m.group(2).replace("\\\"", '"'))
            else:
                stmts.append(m.group(3).replace("\\'", "'"))
    assert len(stmts) >= 30, f"schema parse produced only {len(stmts)} statements"
    return stmts


def write_v5_additions(formulas, derivations, names, alias_lookup):
    """Name-based v5 upgrade script for existing databases with custom content.

    Adds all built-in formulas that are missing (no fixed ids), inserts their
    items only when the formula row is a built-in with no item at that
    sort_order, and adds explicit derivation edges by formula name.  Idempotent
    and careful not to stuff built-in items into a user's same-named custom
    formula.
    """
    out = []
    id_to_herb = {h["_id"]: h["name"] for h in HERBS}
    created = "2026-12-22"
    # v5 also surfaces the Pharmacopoeia usage/caution already present in the
    # facts file, and records whether toxicity was actually listed there.
    for h in HERBS:
        sets = []
        if h.get("_usage") is not None:
            sets.append("usage_text = " + sql_lit(h["_usage"]))
        if h.get("_caution") is not None:
            sets.append("caution_text = " + sql_lit(h["_caution"]))
        if h.get("_du_listed") is not None:
            sets.append("du_listed = " + ("1" if h["_du_listed"] else "0"))
        if sets:
            out.append("UPDATE herb SET " + ", ".join(sets) + " WHERE name_cn = " + sql_lit(h["name"]))
    for f in formulas:
        vals = [
            f["name"], f.get("alias") or None, f.get("source") or None,
            f.get("category") or None, f.get("function") or None,
            f.get("indication") or None, f.get("usage") or None,
            f.get("analysis") or None, f.get("modification") or None,
            f.get("caution") or None, f.get("mnemonic") or None,
            1, created, created,
        ]
        out.append(
            "INSERT OR IGNORE INTO formula (name, alias, source, category, function_text, indication_text, "
            "usage_text, analysis_text, modification_text, caution_text, mnemonic, is_builtin, created_at, updated_at) "
            "VALUES (" + ",".join(sql_lit(v) for v in vals) + ")")
        if f["name"] == "银翘散":
            # v1.5 adds 竹叶 at sort_order 8; old 银翘散 had 甘草 at 8.
            # Shift the old 甘草 to 9 first only if the formula is still the
            # old 9-item version, then the generic loop inserts 竹叶 at 8.
            out.append(
                "UPDATE formula_item SET sort_order = 9 WHERE formula_id = "
                "(SELECT id FROM formula WHERE name = '银翘散' AND is_builtin = 1) "
                "AND sort_order = 8 AND herb_name = '甘草' AND NOT EXISTS "
                "(SELECT 1 FROM formula_item fi WHERE fi.formula_id = formula_item.formula_id "
                "AND (fi.sort_order = 9 OR fi.herb_name = '竹叶'))")
        for oi, it in enumerate(f["items"]):
            hid = names.get(it["herb"]) or alias_lookup.get(it["herb"])
            resolved = id_to_herb.get(hid) if hid is not None else None
            herb_expr = _name_sql(resolved) if resolved else "NULL"
            out.append(
                "INSERT INTO formula_item (formula_id, herb_id, herb_name, role, dose_text, sort_order, note) "
                "SELECT f.id, " + herb_expr + ", " + sql_lit(it["herb"]) + ", " + sql_lit(it["role"]) + ", " +
                sql_lit(it.get("dose")) + f", {oi}, " + sql_lit(it.get("note")) +
                " FROM formula f WHERE f.name = " + sql_lit(f["name"]) +
                " AND f.is_builtin = 1 AND NOT EXISTS (SELECT 1 FROM formula_item fi "
                f"WHERE fi.formula_id = f.id AND fi.sort_order = {oi})")
    for parent_name, child_name, relation, note, source in derivations:
        out.append(
            "INSERT OR IGNORE INTO formula_derivation (parent_id, child_id, relation, note, source) "
            "SELECT p.id, c.id, " + sql_lit(relation) + ", " + sql_lit(note) + ", " + sql_lit(source) +
            " FROM formula p, formula c WHERE p.name = " + sql_lit(parent_name) +
            " AND c.name = " + sql_lit(child_name) + " AND p.is_builtin = 1 AND c.is_builtin = 1")
    # Existing old DBs keep the original 28 formula rows (auto ids); point
    # their processed-name notes at the now-explicit variant herbs as well.
    out.append(
        "UPDATE formula_item SET herb_name = '炙甘草', herb_id = " + _name_sql("炙甘草") +
        ", note = NULL WHERE herb_name = '甘草' AND note = '炙' AND formula_id IN "
        "(SELECT id FROM formula WHERE is_builtin = 1)")
    out.append(
        "UPDATE formula_item SET herb_name = '制附子', herb_id = " + _name_sql("制附子") +
        ", note = '先煎' WHERE herb_name = '附子' AND note = '制，先煎' AND formula_id IN "
        "(SELECT id FROM formula WHERE is_builtin = 1)")
    out.append(
        "UPDATE formula_item SET herb_name = '法半夏', herb_id = " + _name_sql("法半夏") +
        ", note = CASE WHEN note = '原方用半夏曲' THEN '原方用半夏曲；本库以法半夏列' "
        "ELSE '原方用半夏；本库以法半夏列（姜半夏、清半夏可随证选用）' END "
        "WHERE herb_name = '半夏' AND formula_id IN (SELECT id FROM formula WHERE is_builtin = 1)")
    out.append(
        "UPDATE formula_item SET herb_name = '炮姜', herb_id = " + _name_sql("炮姜") +
        ", note = '原方炮用（干姜炮制品）' WHERE herb_name = '干姜' AND note = '原方炮用' "
        "AND formula_id IN (SELECT id FROM formula WHERE is_builtin = 1)")
    # A v4 database with custom content upgrading directly to v5 also needs
    # the v5-era herb variants (e.g. 制附子/黑顺片/白附片/炮附片/淡附片) and
    # corrected aliases. Reuse the idempotent name-based v4 addition script;
    # v4_additions.json was written earlier in this build.
    v4_path = ROOT / "assets/seed/v4_additions.json"
    if v4_path.exists():
        out = json.loads(v4_path.read_text(encoding="utf-8")) + out
    path = ROOT / "assets/seed/v5_additions.json"
    path.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"  v5 additions written: {len(formulas)} formulas, {len(derivations)} derivation edges, "
          f"{len(out)} statements -> {path.relative_to(ROOT)}")


def build():
    stmts = []
    # Refs
    ref_rows = [(i + 1, *r) for i, r in enumerate(REFS)]
    stmts.append(multi_insert("ref", ["id", "title", "author", "era", "note"], ref_rows))

    # Tag dictionary
    rows = []
    for cat, items in TAG_DICT.items():
        for code, label in items:
            rows.append((code, cat, label, "enum", 1))
    stmts.append(multi_insert("tag_dict", ["code", "cat", "label", "kind", "ref_id"], rows))

    # Bingji dictionary
    rows = [(code, label, cat, 1) for label, (code, cat) in BINGJI.items()]
    stmts.append(multi_insert("bingji_dict", ["code", "label", "cat", "ref_id"], rows))

    # Meridian map
    rows = [(organ, meridian) for organ, meridian in MERIDIAN_MAP.items()]
    stmts.append(multi_insert("meridian_map", ["zangfu", "meridian"], rows))

    # Validate herbs and collect dictionaries that derive from them
    names = {}
    for idx, h in enumerate(HERBS, start=1):
        h["_id"] = idx
        if h["name"] in names:
            raise SystemExit(f"duplicate herb name: {h['name']}")
        names[h["name"]] = idx

    effect_cat = OrderedDict()
    effect_code = OrderedDict()
    for h in HERBS:
        for eff in h["effects"]:
            cat, label, lv = eff[0], eff[1], eff[2]
            proc = eff[3] if len(eff) > 3 else None
            if label in effect_cat and effect_cat[label] != cat:
                raise SystemExit(f"effect {label} has conflicting categories: {effect_cat[label]} / {cat}")
            effect_cat[label] = cat
            if proc is not None and proc not in h["procs"]:
                raise SystemExit(f"{h['name']}: effect {label} references missing proc {proc}")
            if h["procs"] and proc is not None and proc not in h["procs"]:
                raise SystemExit(f"{h['name']}: unknown proc {proc}")
            if not isinstance(lv, int) or not 0 <= lv <= 3:
                raise SystemExit(f"{h['name']} / {label}: invalid lv {lv}")
    for i, (label, cat) in enumerate(effect_cat.items(), start=1):
        effect_code[label] = f"eff_{i:03d}"
    rows = [(effect_code[label], label, cat, 1) for label, cat in effect_cat.items()]
    stmts.append(multi_insert("effect_dict", ["code", "label", "cat", "ref_id"], rows))

    # Herbs.  Processed products and region/species variants are first-class
    # rows linked by parent_id / variant_kind; see tool/variants.py.
    rows = []
    for h in HERBS:
        is_guide = 1 if h["guiding"] else None
        parent = h.get("_variant_parent")
        rows.append((h["_id"], h["name"], h["latin"], h["family"], h["part"], is_guide,
                     h["raw"], h["indications"], names[parent] if parent else None,
                     h.get("_variant_kind", "base"), h.get("_variant_note"),
                     h.get("_usage"), h.get("_caution"),
                     None if h.get("_du_listed") is None else (1 if h.get("_du_listed") else 0)))
    stmts.append(multi_insert(
        "herb", ["id", "name_cn", "latin", "family", "part", "is_guide", "effect_raw", "indication_raw",
                 "parent_id", "variant_kind", "variant_note", "usage_text", "caution_text", "du_listed"], rows))

    alias_rows, proc_rows, tag_rows, locus_rows, effect_rows = [], [], [], [], []
    proc_ids = {}
    for h in HERBS:
        hid = h["_id"]
        for alias in h["aliases"]:
            alias_rows.append((hid, alias))
        for pname, note in h["procs"].items():
            pid = len(proc_rows) + 1
            proc_ids[(hid, pname)] = pid
            proc_rows.append((pid, hid, pname, note))
        # Four natures / five flavours / toxicity → herb_tag
        href = h.get("_ref_id", 1)
        hconf = h.get("_conf", "mid")
        qi, wei, du = h.get("_qi"), h.get("_wei", []), h.get("_du", "无毒")
        assert qi in {label for _, label in TAG_DICT["qi"]} or (qi is None), f"{h['name']}: bad qi {qi}"
        base = []
        if qi:
            base.append(("qi", qi))
        for w in wei:
            base.append(("wei", w))
        if du:
            base.append(("du", du))
        for cat, label in base:
            key = (cat, label)
            if key not in TAG_LOOKUP:
                raise SystemExit(f"{h['name']}: unknown tag {key}")
            tag_rows.append((hid, None, TAG_LOOKUP[key], None, href, None, hconf))
        for t in h["tags"]:
            cat, label = t[0], t[1]
            pname = t[2] if len(t) > 2 else None
            key = (cat, label)
            if key not in TAG_LOOKUP:
                raise SystemExit(f"{h['name']}: unknown extra tag {key}")
            pid = None
            if pname is not None:
                if (hid, pname) not in proc_ids:
                    raise SystemExit(f"{h['name']}: tag references unknown proc {pname}")
                pid = proc_ids[(hid, pname)]
            tag_rows.append((hid, pid, TAG_LOOKUP[key], None, 1, None, "low"))
        locs = [("jingluo", c) for c in h["meridian"]] + [("sanjiao", c) for c in h["sanjiao"]] + list(h["loci"])
        seen_locs = set()
        for sysname, code in locs:
            if sysname not in LOCUS_CODES or code not in LOCUS_CODES[sysname]:
                raise SystemExit(f"{h['name']}: bad locus {sysname}/{code}")
            if (sysname, code) in seen_locs:
                continue
            seen_locs.add((sysname, code))
            locus_rows.append((hid, None, sysname, code, href if sysname == "jingluo" else 1, None))
        for eff in h["effects"]:
            cat, label, lv = eff[0], eff[1], eff[2]
            pname = eff[3] if len(eff) > 3 else None
            pid = proc_ids[(hid, pname)] if pname else None
            effect_rows.append((hid, pid, effect_code[label], lv, href, None, hconf))

    assert alias_rows, "no aliases"
    stmts.append(multi_insert("herb_alias", ["herb_id", "alias"], alias_rows))
    # v4 promotes all processed products to real herb rows, so the legacy
    # per-herb proc_id dimension has no seeded rows any more (the table stays
    # for backwards compatibility with existing custom databases).
    if proc_rows:
        stmts.append(multi_insert("herb_proc", ["id", "herb_id", "proc_name", "note"], proc_rows))
    stmts.append(multi_insert("herb_tag", ["herb_id", "proc_id", "code", "lv", "ref_id", "quote", "conf"], tag_rows))
    stmts.append(multi_insert("herb_locus", ["herb_id", "proc_id", "sys", "code", "ref_id", "quote"], locus_rows))
    stmts.append(multi_insert(
        "herb_effect", ["herb_id", "proc_id", "code", "lv", "ref_id", "quote", "conf"], effect_rows))

    guide_rows = []
    for h in HERBS:
        for g in h["guiding"]:
            kind, target, dirn = g.get("kind"), g.get("target"), g.get("dir")
            if kind == "jingluo":
                assert target in MERIDIAN_MAP and dirn is None, f"{h['name']}: bad jingluo guiding"
                target_sys = "jingluo"
            elif kind == "fangwei":
                assert target is None and dirn in ("up", "down", "direct", "carrier"), f"{h['name']}: bad fangwei guiding"
                target_sys = None
            else:
                assert kind is None and target is None and dirn is None, f"{h['name']}: incomplete guiding"
                target_sys = None
            assert g["role"] in ("yinjing", "shiyao", "yaoyin")
            guide_rows.append((h["_id"], None, g["role"], kind, target, target_sys, dirn,
                               g.get("ref", 3), g.get("quote")))
    stmts.append(multi_insert(
        "guiding", ["herb_id", "proc_id", "role", "kind", "target", "target_sys", "dir", "ref_id", "quote"], guide_rows))

    rel_rows = []
    seen_rel = set()
    for h in HERBS:
        for other_name, cn_rel, quote in h["rels"]:
            if other_name not in names:
                raise SystemExit(f"{h['name']}: relation points to missing herb {other_name}")
            if other_name == h["name"]:
                raise SystemExit(f"{h['name']}: self relation")
            code = REL_MAP[cn_rel]
            key = (h["_id"], names[other_name], code)
            if key in seen_rel:
                continue
            seen_rel.add(key)
            rel_rows.append((h["_id"], names[other_name], code, 4, quote))
    stmts.append(multi_insert("herb_rel", ["a_id", "b_id", "rel", "ref_id", "quote"], rel_rows))

    bj_rows = []
    for h in HERBS:
        seen = set()
        for label, lv in h["bingji"]:
            if label not in BINGJI_CODE:
                raise SystemExit(f"{h['name']}: unknown bingji {label}")
            assert 0 <= lv <= 3
            if label in seen:
                raise SystemExit(f"{h['name']}: duplicate bingji {label}")
            seen.add(label)
            bj_rows.append((h["_id"], BINGJI_CODE[label], lv, None))
    stmts.append(multi_insert("herb_bingji", ["herb_id", "code", "lv", "quote"], bj_rows))

    # ---------- built-in formulas (v2): 读方 / 配药台 ----------
    from formula_seed import FORMULAS
    alias_lookup = {}
    for h in HERBS:
        for alias in h["aliases"]:
            alias_lookup.setdefault(alias, h["_id"])
    formula_rows = []
    formula_item_rows = []
    unlinked_ingredients = []
    for fi, f in enumerate(FORMULAS, start=1):
        formula_rows.append((fi, f["name"], f.get("alias") or None, f.get("source") or None,
                             f.get("category") or None, f.get("function") or None,
                             f.get("indication") or None, f.get("usage") or None,
                             f.get("analysis") or None, f.get("modification") or None,
                             f.get("caution") or None, f.get("mnemonic") or None, 1,
                             "2026-12-20", "2026-12-20"))
        for oi, it in enumerate(f["items"]):
            herb_id = names.get(it["herb"]) or alias_lookup.get(it["herb"])
            if herb_id is None:
                unlinked_ingredients.append((f["name"], it["herb"]))
            formula_item_rows.append((len(formula_item_rows) + 1, fi, herb_id, it["herb"],
                                      it["role"], it.get("dose"), oi, it.get("note")))
    if len({f[1] for f in formula_rows}) != len(formula_rows):
        raise SystemExit("duplicate formula names")
    stmts.append(multi_insert("formula", [
        "id", "name", "alias", "source", "category", "function_text", "indication_text",
        "usage_text", "analysis_text", "modification_text", "caution_text", "mnemonic",
        "is_builtin", "created_at", "updated_at"], formula_rows))
    stmts.append(multi_insert("formula_item", [
        "id", "formula_id", "herb_id", "herb_name", "role", "dose_text", "sort_order", "note"], formula_item_rows))

    # ---------- v5: explicit formula derivation / 类方谱系 ----------
    from formula_relations import FORMULA_DERIVATIONS
    formula_id_by_name = {f["name"]: fi for fi, f in enumerate(FORMULAS, start=1)}
    deriv_rows = []
    seen_deriv = set()
    allowed_relations = {"add", "remove", "modify", "merge", "derive", "modern", "same"}
    for parent_name, child_name, relation, note, source in FORMULA_DERIVATIONS:
        if parent_name not in formula_id_by_name:
            raise SystemExit(f"formula_derivation parent missing: {parent_name}")
        if child_name not in formula_id_by_name:
            raise SystemExit(f"formula_derivation child missing: {child_name}")
        if relation not in allowed_relations:
            raise SystemExit(f"formula_derivation bad relation: {relation}")
        key = (parent_name, child_name, relation)
        if parent_name == child_name or key in seen_deriv:
            raise SystemExit(f"formula_derivation duplicate/self edge: {key}")
        seen_deriv.add(key)
        deriv_rows.append((len(deriv_rows) + 1, formula_id_by_name[parent_name],
                           formula_id_by_name[child_name], relation, note, source))
    if deriv_rows:
        stmts.append(multi_insert("formula_derivation", [
            "id", "parent_id", "child_id", "relation", "note", "source"], deriv_rows))

    # ---------- validate against a real SQLite engine ----------
    schema = schema_statements_from_dart()
    con = sqlite3.connect(":memory:")
    con.execute("PRAGMA foreign_keys=ON")
    for s in schema:
        con.execute(s)
    for s in stmts:
        con.execute(s)
    con.commit()
    fk = con.execute("PRAGMA foreign_key_check").fetchall()
    assert not fk, f"foreign key violations: {fk[:5]}"
    con.close()

    # For existing v1-v3 databases that contain custom content, a full reset
    # would lose data.  Emit a name-based, idempotent additions script that
    # adds the new variant rows without touching user herbs / formulas.
    write_v4_additions(effect_code)
    write_v5_additions(FORMULAS, FORMULA_DERIVATIONS, names, alias_lookup)

    out_dir = ROOT / "assets/seed"
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "seed.json").write_text(json.dumps(stmts, ensure_ascii=False, indent=1), encoding="utf-8")
    (ROOT / "docs").mkdir(exist_ok=True)
    (ROOT / "docs/seed.sql").write_text("BEGIN TRANSACTION;\n" + ";\n".join(stmts) + ";\nCOMMIT;\n", encoding="utf-8")
    (ROOT / "docs/schema.sql").write_text(
        "-- 本草经纬 SQLite schema（与 lib/data/schema.dart 保持同步，由 tool/build_seed.py 生成）\n"
        "-- v1: 14 张普通表 + herb_fts 虚拟表 + v_meridian 视图 + 3 个 FTS 同步触发器\n"
        "-- v2: + formula / formula_item（方剂库与配药台）\n"
        "-- v4: herb.parent_id / variant_kind / variant_note（炮制品与地域品种独立成条）\n"
        "-- v5: + formula_derivation（内置方剂的显式派生/类方谱系）\n"
        "PRAGMA foreign_keys = ON;\n\n" + ";\n\n".join(schema) + ";\n",
        encoding="utf-8",
    )
    write_herb_classes()
    print(f"herbs={len(HERBS)} effects={len(effect_cat)} bingji={len(BINGJI)} tags={len(TAG_LOOKUP)} "
          f"statements={len(stmts)} schema={len(schema)}")
    # Re-open for a compact count report.
    con = sqlite3.connect(":memory:")
    con.execute("PRAGMA foreign_keys=ON")
    for s in schema:
        con.execute(s)
    for s in stmts:
        con.execute(s)
    for table in ("herb", "herb_proc", "herb_tag", "herb_locus", "herb_effect", "guiding", "herb_rel",
                  "bingji_dict", "herb_bingji", "effect_dict", "tag_dict", "ref", "herb_alias", "herb_fts",
                  "formula", "formula_item", "formula_derivation"):
        print(f"  {table}: {con.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]}")
    print("  unlinked formula herbs:", unlinked_ingredients)
    con.close()


def write_herb_classes():
    """Write textbook chapter/section labels for the 配药台 class filters."""
    def q(value):
        return json.dumps(value, ensure_ascii=False)

    lines = [
        "// GENERATED by tool/build_seed.py — do not edit by hand.",
        "// 本草教材章节分类（供配药台「按药类找」使用；不参与性味归经推导）。",
        "",
        "const Map<String, String> kHerbChapters = {",
    ]
    for h in HERBS:
        chapter = h.get("_chapter") or ""
        if chapter:
            lines.append(f"  {q(h['name'])}: {q(chapter)},")
    lines += ["};", "", "const Map<String, String> kHerbSections = {"]
    for h in HERBS:
        section = h.get("_section") or ""
        if section:
            lines.append(f"  {q(h['name'])}: {q(section)},")
    lines += ["};", ""]
    path = ROOT / "lib/data/herb_classes.dart"
    path.write_text("\n".join(lines), encoding="utf-8")
    print(f"  herb classes written: {len(HERBS)} herbs -> {path.relative_to(ROOT)}")


from rag_expand import expand_herbs

HERBS[:] = expand_herbs(HERBS)

from bopu_apply import apply_bopu_audit

HERBS[:] = apply_bopu_audit(HERBS)

from variants import apply_variants

HERBS[:] = apply_variants(HERBS)

if __name__ == "__main__":
    build()
