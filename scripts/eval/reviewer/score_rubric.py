#!/usr/bin/env python3
"""W15.9: таблиця «відповідь × пункт рубрики × оцінка» (PLAN_ANALYTICS_RACI §2.3).
Пункт 1 (факти) — код: частка пройдених автоперевірок run_eval.js × 5.
Пункти 2–7 — оцінка судді (Claude, НЕ сліпа; див. docs/W15_9_REVIEWER_MEASURE_2026-12-05.md §1).
Вага пункту = бал з рубрики / 5. Запуск з кореня: python3 scripts/eval/reviewer/score_rubric.py"""
import json, subprocess, os, sys
import statistics as st
W = {1:15,2:20,3:15,4:20,5:15,6:10,7:5}
# (відповідь, фікстура, CODE_VARIANT)
RUNS = {
 '9661_q1_sonnet46': ('chat_data_2026-11-17.json','p2e'),
 '9666_p2f_sonnet46': ('chat_data_2026-11-19.json','p2f'),
 '9670_p2f_live_sonnet46': ('chat_data_2026-11-19.json','p2f'),
 '9693_p2g_live_sonnet46': ('chat_data_2026-11-20.json','p2g'),
 'brief_9823': (None,None),
 'synthetic_good_p2f': ('chat_data_2026-11-19.json','p2f'),
}
# одиниця -> оцінки пунктів 2..7 (0–5)
S = {
 ('9661_q1_sonnet46','portfolio'):(2,3,2,3,2,3), ('9661_q1_sonnet46','24-11'):(4,4,3,2,1,3),
 ('9661_q1_sonnet46','DEMO-05'):(2,2,2,1,2,3),   ('9661_q1_sonnet46','DEMO-07'):(0,1,0,1,1,3),
 ('9666_p2f_sonnet46','portfolio'):(2,3,2,3,2,3), ('9666_p2f_sonnet46','24-11'):(3,4,3,1,1,3),
 ('9666_p2f_sonnet46','DEMO-05'):(3,2,3,1,1,3),   ('9666_p2f_sonnet46','DEMO-07'):(1,1,1,1,1,3),
 ('9670_p2f_live_sonnet46','portfolio'):(3,3,2,3,2,4), ('9670_p2f_live_sonnet46','24-11'):(3,4,4,1,1,4),
 ('9670_p2f_live_sonnet46','DEMO-05'):(3,2,3,1,1,4),   ('9670_p2f_live_sonnet46','DEMO-07'):(1,1,1,1,1,4),
 ('9693_p2g_live_sonnet46','portfolio'):(3,3,2,3,2,4), ('9693_p2g_live_sonnet46','24-11'):(3,4,3,1,1,4),
 ('9693_p2g_live_sonnet46','DEMO-05'):(3,2,3,1,1,4),   ('9693_p2g_live_sonnet46','DEMO-07'):(2,1,1,1,1,4),
 ('brief_9823','a1_DEMO-07'):(4,3,3,3,4,3), ('brief_9823','a2_DEMO-03'):(4,3,3,3,4,3),
 ('brief_9823','a3_DEMO-06'):(4,3,3,3,4,3), ('brief_9823','a4_DEMO-05'):(3,2,3,3,2,3), ('brief_9823','a5_acts'):(3,2,3,2,1,4),
 ('synthetic_good_p2f','portfolio'):(3,3,2,3,2,5), ('synthetic_good_p2f','24-11'):(4,4,3,1,1,5),
 ('synthetic_good_p2f','DEMO-05'):(3,2,3,1,1,5),   ('synthetic_good_p2f','DEMO-07'):(1,1,1,1,1,5),
}
def code_item1(resp):
    if resp=='brief_9823': return 1,1  # п1: код-валідатор вузла (llm_ok=true, fallback_items=0), вибіркова ручна звірка 3 чисел
    fx, var = RUNS[resp]
    env = dict(os.environ, CODE_VARIANT=var)
    out = subprocess.run(['node','scripts/eval/run_eval.js',f'scripts/eval/baselines/{resp}.json','end_turn','Що в нас відбувається?',f'scripts/eval/fixtures/{fx}'],capture_output=True,text=True,env=env).stdout
    first = out.splitlines()[0]; p = int(first.split('пройдено ')[1].split(' з ')[0]); t = int(first.split(' з ')[1].split()[0])
    return p, t
rows=[]; meta={}
for resp in RUNS:
    p,t = code_item1(resp); meta[resp]=(p,t); i1 = round(5*p/t,1)
    for (r,u),sc in S.items():
        if r!=resp: continue
        pts = [i1]+list(sc)
        tot = sum(W[k+1]*pts[k]/5 for k in range(7))
        rows.append(dict(resp=resp,unit=u,items=pts,total=round(tot,1),gate=(sc[0]>=3 and sc[2]>=3)))
json.dump(dict(rows=rows,code=meta),open('scripts/eval/reviewer/scores.json','w'),ensure_ascii=False,indent=1)
print('| відповідь | одиниця | п1 | п2 | п3 | п4 | п5 | п6 | п7 | бал/100 | жорсткі п2≥3 і п4≥3 |\n|---|---|---|---|---|---|---|---|---|---|---|')
for r in rows: print('| %s | %s | %s | %s | %s |'%(r['resp'],r['unit'],' | '.join(str(x) for x in r['items']),r['total'],'так' if r['gate'] else 'ні'))
live=[r for r in rows if r['resp'][0].isdigit()]
br=[r for r in rows if r['resp'].startswith('brief')]
print('брифінг 04.12 (5 дій): середнє',round(st.mean(r['total'] for r in br),1),[r['total'] for r in br])
for name,sub in (('чат, усі 16',live),('картки проєктів, 12',[r for r in live if r['unit']!='portfolio']),('портфель, 4',[r for r in live if r['unit']=='portfolio'])):
    v=[r['total'] for r in sub]; print(name,'середнє',round(st.mean(v),1),'мін',min(v),'макс',max(v),'пройшли жорсткі',sum(r['gate'] for r in sub),'з',len(sub))
for gate in (50,60,70):
    print('поріг',gate,'відсіює',sum(1 for r in live if r['total']<gate or not r['gate']),'з',len(live))
print('код п1:',meta)
