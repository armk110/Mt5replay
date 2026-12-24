#!/usr/bin/env python3
"""Conformance check of the MT5Replay v1.9 sources against the specification.

It reads the actual source files and asserts the tables and switches the
specification fixes (defaults of every PLAN group, the three entry models,
the journal columns, the session names, ...).  Run it after every edit:

    python3 tools/spec_check.py MT5Replay_v1.9
"""
import os
import re
import sys

FILES = {}


def load(root):
    for name in os.listdir(root):
        if name.endswith('.mq5') or name.endswith('.mqh'):
            FILES[name] = open(os.path.join(root, name), encoding='utf-8').read()


def find(pattern, flags=re.S):
    out = {}
    for name, src in FILES.items():
        for m in re.finditer(pattern, src, flags):
            out.setdefault(name, []).append(m)
    return out


def must(cond, msg):
    if cond:
        print('  ok   ' + msg)
        return 0
    print('  FAIL ' + msg)
    return 1


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else 'MT5Replay_v1.9'
    load(root)
    plan = FILES['RP_Plan.mqh']
    common = FILES['RP_Common.mqh']
    panel = FILES['RP_Panel.mqh']
    trade = FILES['RP_Trade.mqh']
    rules = FILES['RP_Rules.mqh']
    journal = FILES['RP_Journal.mqh']
    review = FILES['RP_Review.mqh']
    main = [v for k, v in FILES.items() if k.endswith('.mq5')][0]
    bad = 0

    print('capacity / lists')
    bad += must('PG_MAXS   16' in common, 'PG_MAXS = 16')
    bad += must('PG_MAXSTOP 3' in common, 'PG_MAXSTOP = 3')
    bad += must('"Normal","AGGR","V-AGGR"' in plan, 'profiles Normal / AGGR / V-AGGR')
    bad += must('"AGR"' not in plan, 'no AGR profile name')

    print('bias reasons')
    bad += must('string g_baseBiasR[6]' in plan, 'exactly six bias reasons')
    for nm in ['HTF Reaction Array', 'Sharp Candle', 'Last Leg PDA', '3 Drives / 2 Drives',
               'TM in Bias Direction', 'Path Clearance']:
        bad += must(nm in plan, 'bias reason: ' + nm)
    bad += must('Weekly/Monthly' not in plan, 'no Weekly/Monthly reason')

    print('PLAN defaults (spec 9.3 - 9.9)')
    for m in re.finditer(r'SlotSet\(g,s,([^;]*)\);', plan):
        pass
    bad += must('int idx[6]= {BR_HTF,BR_SHARP,BR_LASTLEG,BR_DRIVE,BR_TM,BR_PATH};' in plan,
                'bias reasons default order')
    bad += must('int tfs[6]= {ICT_TF_D1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1};' in plan,
                'bias reasons default TFs (Daily, H1 x5)')
    bad += must('int idx[7]= {AN_OB,AN_FVG,AN_OLDHL,AN_PDEQ,AN_REJ,AN_EQ,AN_PROP};' in plan,
                'reaction arrays default (OB,FVG,OldHL,PD/EQ,RejBlk,EQH/EQL,PropBlk)')
    bad += must('int tfs[4]= {ICT_TF_M5,ICT_TF_M15,ICT_TF_M30,ICT_TF_H1};' in plan,
                'MSS rows M5,M15,M30,H1')
    bad += must('int ons[4]= {1,1,0,0};' in plan, 'MSS rows ON,ON,OFF,OFF')
    bad += must('SlotSet(g,s,1,tfs[s],1,1,-1,-1,ons[s]);' in plan,
                'MSS rows: type MSS, profile AGGR, probability Medium')
    bad += must('int idx[7]= {AN_OB,AN_FVG,AN_OLDHL,AN_PDEQ,AN_REJ,AN_PDH,AN_EQ};' in plan,
                'target arrays default (OB,FVG,OldHL,PD/EQ,RejBlk,PDH/PDL,EQH/EQL)')
    bad += must('SlotSet(g,s,idx[s],ICT_TF_H1,1,0,0,-1,1);' in plan,
                'targets: H1, Medium, Firm, In NY window')
    bad += must('SlotSet(g,0,0,ICT_TF_H1,1,-1,4,-1,1);' in plan,
                'default stop: Lower-TF stop, H1, Medium, Beyond liquidity')
    bad += must('SlotSet(g,0,0,ICT_TF_H1,1,RP_ARRMASK_DEF,4,3,1);' in plan,
                'default partial: At target array, H1, Medium, 50%, R=2')
    bad += must('(1<<AN_OB)|(1<<AN_FVG)|(1<<AN_OLDHL)|(1<<AN_PDEQ)|(1<<AN_REJ)|(1<<AN_PDH)|(1<<AN_EQ)' in plan,
                'partial multi-select defaults = the target arrays')
    bad += must('Liquidity Sweep' in main, 'Setup default Liquidity Sweep')
    bad += must('g_applyPlan=true' in main, 'Apply plan to selected ON by default')

    print('entry models (spec 6 / 9.11)')
    bad += must('InpModelNormalOn     = false' in main, 'Normal OFF by default')
    bad += must('InpModelAggrOn       = true' in main, 'AGGR ON by default')
    bad += must('InpModelVAggrOn      = false' in main, 'V-AGGR OFF by default')
    bad += must('InpAggrFactor        = 0.5' in main, 'AGGR factor 0.5')
    bad += must('InpVAggrFactor       = 0.25' in main, 'V-AGGR factor 0.25')
    bad += must('g_balance*g_riskPct/100.0' in trade, 'full risk per model (no split)')
    bad += must('g_riskMult' not in trade, 'no risk split factor left')
    bad += must('PBtn("MN"' in panel and 'PBtn("MA"' in panel and 'PBtn("MV"' in panel,
                'three model buttons on MAIN')
    bad += must('PlanLevels(m,en[m],sl[m],tp[m])' in trade,
                'all three model levels recorded at CONFIRM')
    bad += must('JournalModel(p,RP_M_NORMAL)' in journal and 'JournalModel(p,RP_M_AGGR)' in journal
                and 'JournalModel(p,RP_M_VAGGR)' in journal, 'journal records the three models')
    bad += must('normal_result' in journal and 'aggr_result' in journal and 'vaggr_result' in journal,
                'journal result column per model')
    bad += must('normal_traded' in journal and 'aggr_traded' in journal and 'vaggr_traded' in journal,
                'journal traded flag per model')

    print('rules (spec 7)')
    bad += must('InpAutoRun' in main, 'InpAutoRun input')
    bad += must('g_autoRun=InpAutoRun' in main, 'InpAutoRun default ON')
    bad += must('void RuCoverTick' in rules, 'covering candle rule')
    bad += must('RuHalfAndBE' in rules, 'covering candle: 50% + breakeven')
    bad += must('void RuCPHere' in rules, 'CP here button logic')
    bad += must('gb_auto' not in rules, 'no typo')
    for token in ['RuAuto("Friday', 'RuAuto(tw+"R>=1', 'RuAuto(t14+', 'RuAuto(head+" AGGR',
                  'RuAuto(head+" reached', 'RuAuto("Covering Candle']:
        bad += must(token in rules, 'auto action: ' + token)
    bad += must('bias is not High, next target is High - close 50%' in rules,
                'case 2 reminder (bias non-High, next target High)')
    bad += must('"50% (structure)",1,"25%"' in rules, 'window end R<1: two Run buttons')

    print('sessions / news (spec 1.2 / 1.6)')
    bad += must('"London"' in FILES['RP_Extras.mqh'] and '"New York"' in FILES['RP_Extras.mqh'],
                'session names London / New York')
    bad += must('InpNYWin1            = "01:30-05:30"' in main, 'London window 01:30-05:30')
    bad += must('InpNYWin2            = "07:00-12:00"' in main, 'New York window 07:00-12:00')
    bad += must('InpNewsOnChart' in main, 'news-on-chart input')
    bad += must('InpNewsChartMinutes  = 30' in main, 'red news +/- 30 minutes')
    bad += must('RuNewsDraw' in rules, 'red news drawn on the chart')
    bad += must('PBtn("NCHART"' in panel, 'independent news-on-chart switch')

    print('review (spec 10)')
    bad += must('void ReviewSetDefaults' in review, 'default outcome per item')
    bad += must('void ReviewConfirm' in review, 'Confirm button logic')
    bad += must('better_entry_R' in review, 'better entry R recorded')
    bad += must('stop_models' in review, 'three-model comparison column')
    bad += must('PBtn("RVOK"' in panel, 'Confirm button on the REVIEW page')

    print('TF ranges and the corrected rules (spec 2.1 / 2.3 / 2.4 / 7.3.3 / 10.2)')
    bad += must('if(g==PG_REACT)' in plan and 'lo=ICT_TF_M15' in plan,
                'reaction arrays M15..MN')
    bad += must('if(g==PG_CONF)' in plan and 'hi=ICT_TF_H1' in plan,
                'confirmations M1..H1')
    for tok in ['bool against=', 'bool prevSame=', 'bool beyond=']:
        bad += must(tok in rules, 'covering candle condition: ' + tok.strip('= '))
    bad += must('nTargets+nParts>=3' in review, 'REVIEW counts targets + partials (spec 10.2)')
    # spec 10.2: default overall = FAILED when the stop closed the trade, AS PLANNED with
    # three or more planned items, PART/FAIL (1) otherwise
    bad += must('int ov=1;' in review and 'if(bySL)' in review and 'else if(planItems>=3)' in review,
                'overall default: SL = FAILED, 3+ planned items = AS PLANNED, fewer = PART/FAIL')

    print('journal completeness (spec 6.2.2)')
    bad += must('string JournalRow(' in journal, 'row builder is separate and testable')
    bad += must('int JournalCountFields(' in journal, 'column counter for the self-test')
    bad += must('"not filled ("' in trade, 'a cancelled order is journaled as not filled')

    print('self-test (runs inside MetaTrader)')
    selftest = FILES['RP_SelfTest.mqh']
    bad += must('int RpSelfTest()' in selftest, 'RpSelfTest() present')
    bad += must('journal.csv header and row have the same column count' in selftest,
                'self-test checks the journal column count')
    bad += must('PBtn("SELFT"' in panel, 'Self-test button on PLAN > MANAGE')

    print('no leftovers of the replaced v1.7/v1.8 features')
    for token in ['PlanHas2', 'PlanRRS', 'ScnName(', 'PlanToggle2', 'RuPlanDraw', 'RuPlanUpdate',
                  'g_plan2On', 'g_openScn', 'g_showAgr', 'g_showVag', 'InpPlanTwoScenarios',
                  'InpConSLFactor', 'InpBothSplitRisk', 'PlanSetTpManualS']:
        present = any(token in src for src in FILES.values())
        bad += must(not present, 'removed: ' + token)

    print('')
    if bad:
        print('%d conformance problem(s)' % bad)
        return 1
    print('specification conformance OK')
    return 0


if __name__ == '__main__':
    sys.exit(main())
