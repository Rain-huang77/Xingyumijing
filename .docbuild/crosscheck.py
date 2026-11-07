# -*- coding: utf-8 -*-
"""Lead-side cross-check maths for the 星屿秘境 v3 analysis."""
import json, math

out = {}

# --- 1) 秘境每小时收益（按 5.1 表区间中点 / 表内耗时）
tiers = {
    '浅层 1-10': (10, 800, 1600, 2500),
    '中层 11-20': (18, 2000, 4000, 6000),
    '深层 21-30': (30, 4000, 9000, 20000),
}
gph = {}
for k, (mins, lo, hi, lucky) in tiers.items():
    mid = (lo + hi) / 2
    gph[k] = {'mid_G_per_h': round(mid / mins * 60, 1),
              'lo_G_per_h': round(lo / mins * 60, 1),
              'hi_G_per_h': round(hi / mins * 60, 1),
              'lucky_G_per_h': round(lucky / mins * 60, 1)}
out['secret_realm_gph'] = gph

# 生活线 5.2
season_g = 50000
season_hours = 7.0
out['life_line_gph'] = round(season_g / season_hours, 1)

# 5.3 声称的 8500 vs 生活 7000 => 1.21
out['claimed_ratio'] = round(8500 / 7000, 3)
# 若按 5.1 中点算，秘境平均（等时长权重）对比
avg_mid = ((800+1600)/2*10 + (2000+4000)/2*18 + (4000+9000)/2*30) / (10+18+30)  # 每分钟
out['mixed_weighted_G_per_min'] = round(avg_mid, 2)
out['mixed_weighted_G_per_h'] = round(avg_mid * 60, 1)
out['mixed_ratio_vs_life'] = round(avg_mid * 60 / (season_g / season_hours), 3)

# --- 2) 时间口径
minutes_per_day_real = 15.0
active_hours = 20.0
out['real_minutes_for_active_20h'] = round(minutes_per_day_real * active_hours / 24, 2)
out['dungeon_days'] = {k: round(v[0] / minutes_per_day_real, 2) for k, v in tiers.items()}

# --- 3) 28% / 72%
atk_base, atk_class, atk_weapon = 10, 27, 90
total = atk_base + atk_class + atk_weapon
out['attack_ratio_class_share'] = round(atk_class / total * 100, 1)
out['attack_with_final_dmg_1_09'] = round(total * 1.09, 1)
out['class_share_with_1_09'] = round(atk_class * 1.09 / (total * 1.09) * 100, 1)
out['class_share_excl_base'] = round(atk_class / (atk_class + atk_weapon) * 100, 1)
# 生命侧
out['hp_class'] = 90
out['hp_armor_legendary'] = (90, 130)
out['hp_class_share_low'] = round(90 / (100 + 90 + 90) * 100, 1)
out['hp_class_share_high'] = round(90 / (100 + 90 + 130) * 100, 1)

# --- 4) 体力账
stamina_cap = 200
cap_early = 100
cap_house_only = 100 + 28
cap_house_plus_one_class = 100 + 28 + 18
out['stamina_caps'] = {'初始': cap_early, '房屋满': cap_house_only,
                       '房屋满+1职业满': cap_house_plus_one_class, '封顶': stamina_cap,
                       '四职业满+房屋满': 100 + 72 + 28}
out['dungeon_stamina'] = {'浅层': 70, '中层': 140, '深层': 220}
out['mid_run_pct_of_initial_cap'] = round(140 / 100 * 100, 0)
out['deep_run_pct_of_cap'] = round(220 / 200 * 100, 0)
# 补体力成本：面包 60G/30体力 = 2G/点；体力药水 150G/50 = 3G/点
out['stamina_gold_cost_per_point'] = {'面包': 2.0, '体力药水': 3.0, '小药': round(80/30, 2), '大药': round(200/60, 2)}
deep_cost_gold = 220 * 2.0
out['deep_run_stamina_gold_cost'] = deep_cost_gold
out['deep_run_net_after_stamina'] = (4000 + 9000) / 2 - deep_cost_gold
out['deep_run_gph_after_stamina'] = round(((4000 + 9000) / 2 - deep_cost_gold) / 30 * 60, 1)
# 每分钟体力消耗率（中层 140 / 18 分钟）
out['stamina_per_min_mid'] = round(140 / 18, 2)
out['stamina_per_min_deep'] = round(220 / 30, 2)

# --- 5) 怪物曲线
small = lambda n: 30 * 1.06 ** (n - 1)
atk = lambda n: 8 * 1.04 ** (n - 1)
out['monster_curve'] = {
    'L5_hp': round(small(5), 1), 'L5_boss_hp': round(small(5) * 22, 1),
    'L10_hp': round(small(10), 1), 'L20_hp': round(small(20), 1), 'L30_hp': round(small(30), 1),
    'L30_boss_hp': round(small(30) * 22, 1), 'L30_elite_hp': round(small(30) * 6, 1),
    'L30_atk': round(atk(30), 1), 'L30_boss_atk': round(atk(30) * 1.6, 1),
}
out['hp_growth_1to30'] = round(small(30) / small(1), 2)
out['weapon_growth_common_to_legend'] = round(90 / 5, 2)
# 前期打 5 层 BOSS 需要几刀（普攻）
out['boss5_hits_with_atk_13'] = math.ceil(small(5) * 22 / 13)
out['boss30_hits_with_atk_127'] = math.ceil(small(30) * 22 / 127)
out['boss30_hits_with_atk_138'] = math.ceil(small(30) * 22 / 138.4)

# --- 6) 经验曲线 / 升级节奏
exp_cum = 11500
daily = {'农夫': 214, '渔夫': 186, '矿工': 234, '勇士': round(11500 / 38, 0)}
out['days_to_max'] = {k: round(exp_cum / v, 1) for k, v in daily.items()}
out['all_four_classes_total_exp'] = exp_cum * 4
out['all_four_days_solo'] = round(exp_cum * 4 / 214, 0)

# --- 7) 好感度
per_week = 20 * 7 + 80 * 2
out['favor_per_week'] = per_week
out['weeks_to_max'] = round(2500 / per_week, 2)
out['weeks_to_max_with_commission_1'] = round(2500 / (per_week + 100), 2)
out['all_npc_10_heart_days'] = round(2500 / per_week * 7 * 12 / 12, 0)  # 并行

# --- 8) 掉落期望
drop_ev = 0.48 * 8 + 0.08 * 16 + 0.035 * 30 + 0.005 * 60
out['small_monster_ev'] = round(drop_ev, 2)
# 若一层 8 只小怪、10 层浅层
for n_monsters, label in [(6, '6只/层'), (8, '8只/层'), (10, '10只/层')]:
    run_g = n_monsters * 10 * drop_ev
    out[f'shallow_material_value_{label}'] = round(run_g, 1)
out['boss_drop_ev_rare'] = round(2.5 * 30 + 0.7 * 90 + 0.45 * 0 + 0.03 * 320, 1)
out['boss_drop_ev_deep'] = round(2.5 * 30 + 0.7 * 90 + 0.18 * 320, 1)

# --- 9) 建造门槛 vs 收益
build_costs = {'房屋1': 5000, '房屋2': 20000, '温室': 35000, '畜舍': 10000, '鸡舍': 4000, '工坊': 3000, '仓库': 2000, '自动农具站': 15000}
out['build_total_for_greenhouse_chain'] = 5000 + 20000 + 35000
out['days_to_afford'] = {k: round(v / (50000 / 28), 0) for k, v in build_costs.items()}
out['early_life_g_per_day_assumed'] = round(50000 / 28, 0)

# --- 10) 秘境体力 vs 上限（能否连续两局）
out['two_deep_runs_stamina'] = 440
out['bread_needed_for_two_deep'] = math.ceil((440 - 200) / 30)
out['bread_cost_for_two_deep'] = math.ceil((440 - 200) / 30) * 60

print(json.dumps(out, ensure_ascii=False, indent=1))
with open(r'E:\godot\星屿秘境\docs\analysis\00_crosscheck.json', 'w', encoding='utf-8') as f:
    json.dump(out, f, ensure_ascii=False, indent=1)
