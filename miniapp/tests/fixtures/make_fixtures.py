#!/usr/bin/env python3
"""Фікстури JSON за контрактом docs/W6_2_JSON_CONTRACT.md. ДЕМО-числа з дошок макета W6.5 (п. 18) — лише для тестів,
у код продукту не потрапляють (п. 57). Тон рахується тут за правилом п. 15/53 (у продукті його рахує SQL): план green, факт neutral,
прогноз і різниця — за знаком різниці."""
import json, os

OUT = os.path.dirname(os.path.abspath(__file__))
CO = "00000000-0000-4000-8000-000000000001"


def tone_of(d):
    if d is None:
        return "neutral"
    return "red" if d < 0 else "green"


def cell(plan, fact, fc, diff, unit):
    t = tone_of(diff)
    return {"plan": plan, "fact": fact, "forecast": fc, "diff": diff, "unit": unit,
            "tone": {"plan": "green", "fact": "neutral", "forecast": t if fc is not None else "neutral", "diff": t}}


def env(page, role, data, project_id=None, as_of="2026-11-25"):
    return {"schema": "miniapp/1", "page": page, "role": role, "company_id": CO, "project_id": project_id,
            "as_of": as_of, "ok": True, "data": data}


def write(name, obj):
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)


# ---- Портфель
plan_year = {
    "projects": cell(56, 10, 28, -28, "pcs"),
    "workload": cell(67200, 5236, 3240, -58724, "hours"),
    "done_to_spent": cell(1.0, 0.96, 0.96, -0.04, "index"),
    "profit": cell(7560000, -1190000, 970000, -6590000, "uah"),
    "rent_contract": cell(20.0, -49.3, 13.6, -6.4, "pct"),
    "kp_sent": cell(280, 90, None, None, "pcs"),
    "contracts_signed": cell(56, 10, 18, -38, "pcs"),
}
weeks = [
    {"week_start": "2026-11-09", "budget_uah": 17415, "owner_money_uah": 0, "idx": None, "tone_idx": "neutral"},
    {"week_start": "2026-10-26", "budget_uah": 429147, "owner_money_uah": 36839, "idx": 1.67, "tone_idx": "green"},
    {"week_start": "2026-10-12", "budget_uah": 190788, "owner_money_uah": 0, "idx": 1.67, "tone_idx": "green"},
    {"week_start": "2026-10-05", "budget_uah": 212175, "owner_money_uah": 0, "idx": 0.88, "tone_idx": "red"},
]
projects = [
    {"id": "DEMO-07", "status": "red", "profit_diff": -217360},
    {"id": "DEMO-05", "status": "red", "profit_diff": -78123},
    {"id": "DEMO-03", "status": "red", "profit_diff": -69966},
    {"id": "DEMO-06", "status": "red", "profit_diff": -40658},
    {"id": "DEMO-08", "status": "green", "profit_diff": 18059},
]
write("portfolio.owner", env("portfolio", "owner", {
    "plan_year": plan_year, "weekly_progress": weeks,
    "weekly_progress_note": "09.11 — годин за період не внесено, індекс не рахується.",
    "projects_summary": {"total": 10, "below_plan": 5, "in_plan": 5, "no_forecast": 0}, "projects": projects}))
ex_py = {k: v for k, v in plan_year.items() if k != "profit"}
write("portfolio.executor", env("portfolio", "executor", {
    "plan_year": ex_py, "projects_summary": {"total": 10},
    "projects": [{"id": p["id"], "status": p["status"]} for p in projects]}))

# ---- Проєкт
bars = [
    {"kind": "plan", "label": "За планом", "spent": 608.2, "left": 273.8, "overrun": 0, "total": 882},
    {"kind": "forecast", "label": "За прогнозом ПМа", "spent": 608.2, "left": 273.8, "overrun": 306.2, "total": 1188},
]
stages = [
    {"stage": "МБР", **cell(60, -6.0, 0, -6.0, "hours")},
    {"stage": "ЕП", **cell(167, -42.1, 0, -42.1, "hours")},
    {"stage": "П", **cell(268, 3.9, 125, -121.1, "hours")},
    {"stage": "Р", **cell(387, 318, 455, -137, "hours")},
]
etc = {"plan_hours": 882, "fact_hours": 273.8, "forecast_hours": 580, "gap_hours": -306.2,
       "tone": {"plan": "green", "fact": "neutral", "forecast": "red", "gap": "red"},
       "bars": bars, "stages": stages, "total": cell(882, 273.8, 580, -306.2, "hours")}
deadlines = {"stages": [
    {"stage": "МБР", "plan_date": None, "forecast_date": None, "diff_days": None, "ready_pct": 100},
    {"stage": "ЕП", "plan_date": None, "forecast_date": None, "diff_days": None, "ready_pct": 100},
    {"stage": "П", "plan_date": "2026-10-23", "forecast_date": "2026-11-20", "diff_days": -28, "ready_pct": 64},
    {"stage": "Р", "plan_date": "2026-12-11", "forecast_date": "2027-01-15", "diff_days": -35, "ready_pct": 10}]}
acts = {"acts_to_plan": {"plan": 1.0, "fact": None, "diff": None, "unit": "index", "tone": {"plan": "green", "fact": "neutral", "diff": "neutral"}},
        "paid_to_acts": cell(1.0, 1.53, None, 0.53, "index"),
        "nearest": {"stage": "П", "date": "2026-11-06", "probability_of_10": 4}}
acts["paid_to_acts"]["tone"]["forecast"] = "neutral"
proj_common = {
    "spent_ready": {"spent_pct": 69.0, "ready_pm_pct": 49.6},
    "etc": etc, "deadlines": deadlines, "acts": acts,
    "blocker": {"none": True, "types": [], "since": None, "days": None, "need": None},
    "doc_probability": {"value": 4},
    "help_text": "Прошу обговорити із замовником оплату додаткових змін",
}
owner_proj = dict(proj_common)
owner_proj["header"] = {
    "profit_forecast": {"value": -112637, "to_plan": -217360, "unit": "uah", "tone": {"value": "red", "to_plan": "red"}},
    "money_table": [
        {"row": "profit", **cell(104700, -256700, -112600, -217400, "uah")},
        {"row": "rent", **cell(14.9, None, -16.0, -30.9, "pct")},
        {"row": "cost", **cell(597300, 412700, 814600, -217400, "uah")},
    ]}
owner_proj["owner_money"] = {"weeks": [
    {"week_start": "2026-10-26", "budget_uah": 45630, "owner_money_uah": 33377, "idx": 0.58, "tone_idx": "red"},
    {"week_start": "2026-10-12", "budget_uah": 28080, "owner_money_uah": 0, "idx": 1.15, "tone_idx": "green"},
    {"week_start": "2026-10-05", "budget_uah": 16848, "owner_money_uah": 0, "idx": 1.13, "tone_idx": "green"}]}
owner_proj["koshtorys_link"] = {"page": "koshtorys"}
owner_proj["documents"] = {
    "contract": {"title": "Договір", "url": "https://example.invalid/contract", "signed_date": "2026-01-10", "status": "signed"},
    "addenda": {"count": 2, "items": [
        {"id": 2, "number": "ДУ-2", "agreement_date": "2026-05-01", "description": "тест", "status": "preparing", "url": None},
        {"id": 1, "number": "ДУ-1", "agreement_date": "2026-03-01", "description": "тест", "status": "signed", "url": "https://example.invalid/addendum-1"}]}}
write("project.owner", env("project", "owner", owner_proj, "DEMO-07"))
exec_proj = dict(proj_common)
exec_proj["header"] = {"money_hidden_note": "Гроші приховано для вашої ролі. Години, терміни й готовність доступні."}
write("project.executor", env("project", "executor", exec_proj, "DEMO-07"))

# ---- Кошторис
kosh_owner = {
    "ok": True, "has_version": True, "project_id": "DEMO-06", "kind": "stages", "version_kind": "initial",
    "version": {"version_no": 3, "approved_at": "2026-11-25T17:02:00+00:00"},
    "data_updated_at": "2026-11-25T20:06:11+00:00",
    "totals": {"contract": 288000, "cost": 230495.05, "cost_team": 198495.05, "cost_sub": 32000, "profit": 57504.95,
               "hours": 337, "rent_contract_pct": 20.0, "rent_cost_pct": 24.9},
    "stages": [
        {"stage": "МБР", "hours": 23, "cost": 15048.18, "price": 16000, "profit": 951.82, "rent_pct": 5.9},
        {"stage": "ЕП", "hours": 64, "cost": 51029.40, "price": 48000, "profit": -3029.40, "rent_pct": -6.3},
        {"stage": "П", "hours": 102, "cost": 67712.21, "price": 96000, "profit": 28287.79, "rent_pct": 29.5},
        {"stage": "Р", "hours": 148, "cost": 96705.26, "price": 128000, "profit": 31294.74, "rent_pct": 24.4}],
    "versions": [
        {"version_no": 3, "status": "approved", "created_at": "2026-11-25T17:02:00+00:00", "approved_at": "2026-11-25T17:02:00+00:00", "delta": None, "file_url": "https://example.invalid/file"},
        {"version_no": 2, "status": "superseded", "created_at": "2026-11-25T13:49:00+00:00", "approved_at": "2026-11-25T13:49:00+00:00", "delta": None},
        {"version_no": 1, "status": "superseded", "created_at": "2026-11-23T04:55:00+00:00", "approved_at": "2026-11-23T04:55:00+00:00", "delta": None}],
    "changes": [], "addenda": [], "comments": [],
    "documents": {"contract_url": "https://example.invalid/contract", "items": []},
}
write("koshtorys.owner", env("koshtorys", "owner", kosh_owner, "DEMO-06"))
kosh_exec = {
    "ok": True, "role": "executor", "kind": "stages", "project_id": "DEMO-06", "has_version": True, "visit": None,
    "data_updated_at": "2026-11-25T20:06:11+00:00", "version": {"version_no": 3, "approved_at": "2026-11-25T17:02:00+00:00"},
    "totals": {"hours": 337, "rent_contract_pct": 20.0, "rent_cost_pct": 24.9},
    "stages": [{"stage": s["stage"], "hours": s["hours"], "rent_pct": s["rent_pct"]} for s in kosh_owner["stages"]],
    "versions": [{k: v[k] for k in ("version_no", "status", "created_at", "approved_at", "delta")} for v in kosh_owner["versions"]],
    "addenda": [], "changes": []}
write("koshtorys.executor", env("koshtorys", "executor", kosh_exec, "DEMO-06"))

# ---- Брифінг (структура archi_brief_doc)
brief = {
    "meta": {"as_of": "2026-11-29", "data_date": "2026-11-25", "projects_total": 10,
             "report_dates": {"last_closed_week": {"start": "2026-11-23", "end": "2026-11-29", "total": 10, "reported": 0}}},
    "counts": {"flags": {"blocker": 1, "sub_blocked": 1, "client_unpaid": 3, "etc_red": 5, "rent_below": 5, "rework": 1}},
    "sections": [
        {"id": "portfolio", "rows": [
            {"ref": "P-05", "label": "Прибуток", "plan": 1188081, "forecast": 561787, "diff": -626293, "color": "red"},
            {"ref": "P-11", "label": "Прогноз нижче плану", "n": 4, "sum": -689220, "color": "red"},
            {"ref": "P-07", "label": "Рентабельність від контракту", "plan_pct": 18.7, "forecast_pct": 8.8, "diff_pp": -9.9, "color_plan": "red"},
            {"no_forecast": ["DEMO-09"]}]},
        {"id": "rework", "ref": "RW-01", "zero": False, "items": [
            {"payer": "undetermined", "stage": "П", "cost_uah": 27389, "ready_now": 98, "project_id": "DEMO-06", "hours_after": 46.5, "ready_before": 100}]},
        {"id": "projects", "items": [
            {"project_id": "DEMO-07", "group": "deviation", "color": "red", "flags": ["client_unpaid", "etc_red", "rent_below"], "order_key": 1, "profit_diff": -217360},
            {"project_id": "DEMO-05", "group": "deviation", "color": "red", "flags": ["blocker", "etc_red", "rent_below"], "order_key": 2, "profit_diff": -78123},
            {"project_id": "DEMO-02", "group": "in_plan", "color": "green", "flags": [], "order_key": 6, "profit_diff": 2595},
            {"project_id": "DEMO-09", "group": "no_forecast", "color": "red", "flags": [], "order_key": 10, "profit_diff": None}]},
        {"id": "actions", "tail": {"waiting": [{"project_id": "DEMO-09", "week_start": "2026-11-30", "quote": "Потрібне рішення замовника щодо комплектації стадії Р"}], "other": []},
         "items": [
            {"rank": 1, "project_id": "DEMO-05", "marker": "red", "headline": "проєкт стоїть",
             "insight": [{"text": "Проєкт стоїть 75 дн. (з 15.09.2026): потрібні люди й гроші", "color": "red"}],
             "impact": [{"text": "Потрібно перевести архітектора з іншого проєкту або погодити перенесення дедлайну"}],
             "action": {"type": "propose", "to_role": "ПМ проєкту, ГАП, Головний конструктор", "template_text": "Підготуйте два варіанти і зателефонуйте мені до наступної наради."}},
            {"rank": 2, "project_id": "DEMO-05", "marker": "red", "headline": "акт прострочено",
             "insight": [{"text": "Акт по стадії П на 414 000 грн прострочено на 80 дн.", "color": "red"}],
             "impact": [{"text": "протермінований акт, є ризик касового розриву"}],
             "action": {"type": "command", "to_role": "ПМ проєкту", "template_text": "З’ясуй причину і назви дату оплати."}},
            {"rank": 3, "project_id": "DEMO-02", "marker": "blocked", "headline": "питання ПМа",
             "insight": [{"text": "ПМ у звіті: «Потрібне рішення замовника щодо складу аркушів стадії Р»"}], "impact": [],
             "action": {"type": "call", "to_role": "Власник", "template_text": "Зателефонувати замовнику."}}]}],
    "group_actions": []}
write("brief.owner", env("brief", "owner", brief))
write("brief.executor", {"schema": "miniapp/1", "page": "brief", "role": "executor", "ok": False, "denied": True, "reason": "role"})

# ---- Чат
questions = [
    (1, "Що в нас зараз відбувається?"), (2, "Де може запалати?"), (3, "Чи потрібно мені зараз щось робити?"),
    (4, "Чи вистачить грошей на ЗП?"), (5, "Чи є ризик касового розриву?"), (6, "На скільки часу в команди є робота?"),
    (7, "Чи виконуємо ми річний план по прибутку?"), (8, "Чи є небезпечні дедлайни?"),
    (9, "За що нам може прилетіти від ключового / якірного замовника?"), (10, "Що ми / PM пообіцяли замовнику на останній нараді?")]
example = {"question": "На скільки часу в команди є робота?", "as_of": "2026-11-25",
           "insight": [{"text": "Роботи лишилось на 3 240 год: це Σ ETC_прогноз по всіх проєктах"}],
           "impact": [{"text": "Річний план Workload 67 200 год; факт 5 236 + прогноз 3 240 — різниця −58 724 год", "color": "red"}],
           "action": {"text": "Залучати нові проєкти: команда не завантажена", "color": "red"}}
inp = {"text": True, "attach_screen": True, "voice": True}
write("chat.owner", env("chat", "owner", {"as_of": "2026-11-25", "example": example, "questions": [{"n": n, "text": t} for n, t in questions], "input": inp}))
write("chat.executor", env("chat", "executor", {"as_of": "2026-11-25", "example": example,
      "questions": [{"n": n, "text": t} for n, t in questions if n not in (4, 5, 7)], "input": inp}))

# ---- RACI (демо, п. 18, 53)
roles = ["Архітектор 1", "Архітектор 2", "Конструктор 1", "Конструктор 2", "Підрядник 1", "ПМ", "Представники замовника"]
raci = {"status": "demo", "version_date": "2026-11-28", "roles": roles, "matrix": [
    {"activity": "Години й готовність розділу", "A": ["ПМ"], "R": roles[:4], "C": [], "I": []},
    {"activity": "Тижневий звіт ПМа", "A": ["Власник"], "R": ["ПМ"], "C": [], "I": []},
    {"activity": "Дедлайн документації", "A": ["ПМ"], "R": roles[:5], "C": [], "I": ["Представники замовника"]},
    {"activity": "Прострочений акт", "A": ["Власник"], "R": ["ПМ"], "C": ["Представники замовника"], "I": []}]}
write("raci.owner", env("raci", "owner", {"raci": raci}, "DEMO-07"))
write("raci.executor", env("raci", "executor", {"raci": raci}, "DEMO-07"))
# ---- Картка проєкту: план ширший або рівний прогнозу — смуга плану на всю ширину (дефект 05.12.2026: «592 год» над кінцем плану)
wide_etc = {"plan_hours": 592, "fact_hours": 40, "forecast_hours": 40, "gap_hours": 0,
            "tone": {"plan": "green", "fact": "neutral", "forecast": "neutral", "gap": "green"},
            "bars": [{"kind": "plan", "label": "За планом", "spent": 552, "left": 40, "overrun": 0, "total": 592},
                     {"kind": "forecast", "label": "За прогнозом ПМа", "spent": 552, "left": 40, "overrun": 0, "total": 592}],
            "stages": [{"stage": "Р", **cell(592, 40, 40, 0, "hours")}], "total": cell(592, 40, 40, 0, "hours")}
wide = dict(owner_proj)
wide["etc"] = wide_etc
empty_docs = dict(owner_proj)
empty_docs["documents"] = {"contract": None, "addenda": {"count": 0, "items": []}}
write("project.owner.DEMO-EMPTY", env("project", "owner", empty_docs, "DEMO-EMPTY"))
write("project.owner.DEMO-WIDE", env("project", "owner", wide, "DEMO-WIDE"))
print("ok")

# ---- EVM (класичний): демо-числа макетів 05.12.2026 (live SQL DEMO-07 і портфель 10 проєктів), лише для тестів; у продукті даних немає (п. 57)
evm_vals = {"cpi": 0.687, "spi": 0.564, "tcpi": 1.998, "bac": 597277, "pv": 554377, "ev": 312438, "ac": 454695,
            "cv": -142256, "sv": -241939, "eac": 869224, "etc": 414529, "vac": -271946}
evm_base = {"has_baseline": True, "as_of_status": "2026-11-29", "baseline_no": 1, "packages": 8, "source": "demo", "unit": "uah", "notes": []}
write("evm.owner", env("evm", "owner", {**evm_base, "values": evm_vals}, "DEMO-07", as_of="2026-12-03"))
write("evm.executor", env("evm", "executor", {**evm_base, "values": {k: evm_vals[k] for k in ("cpi", "spi", "tcpi")}}, "DEMO-07", as_of="2026-12-03"))
P_ROWS = [("DEMO-07", .687, .564, -271946), ("DEMO-06", .692, .580, -102507), ("DEMO-05", .858, .225, -145700), ("DEMO-08", 1.024, 1.0, 18059), ("DEMO-01", 1.237, 1.0, 105101)]
pv = {"cpi": 0.964, "spi": 0.667, "tcpi": 1.072, "bac": 5544353, "pv": 5313903, "ev": 3546230, "ac": 3679730,
      "cv": -133500, "sv": -1767672, "eac": 5999802, "etc": 2320072, "vac": -455450}
pbase = {"has_baseline": True, "as_of_status": "2026-11-29", "projects_total": 6, "projects_counted": 5, "unit": "uah", "notes": []}
plist_o = [{"id": i, "has_baseline": True, "cpi": c, "spi": s, "vac": v} for i, c, s, v in P_ROWS] + [{"id": "DEMO-11", "has_baseline": False, "cpi": None, "spi": None, "vac": None}]
plist_e = [{"id": i, "has_baseline": True, "cpi": c, "spi": s} for i, c, s, v in P_ROWS] + [{"id": "DEMO-11", "has_baseline": False, "cpi": None, "spi": None}]
write("evm_portfolio.owner", env("evm_portfolio", "owner", {**pbase, "values": pv, "projects": plist_o}, None, as_of="2026-12-03"))
write("evm_portfolio.executor", env("evm_portfolio", "executor", {**pbase, "values": {k: pv[k] for k in ("cpi", "spi", "tcpi")}, "projects": plist_e}, None, as_of="2026-12-03"))
write("evm.owner.DEMO-10", env("evm", "owner", {"has_baseline": False, "as_of_status": "2026-11-29", "note": "Базовий план не заданий"}, "DEMO-10", as_of="2026-12-03"))
