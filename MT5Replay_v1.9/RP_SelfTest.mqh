//+------------------------------------------------------------------+
//| RP_SelfTest.mqh - v1.9 internal self-test                         |
//|                                                                  |
//| Runs the tables and the pure formulas inside MetaTrader itself and |
//| prints PASS / FAIL lines to the Experts log. The current PLAN is    |
//| saved and restored, so nothing of your work is lost.               |
//| Press "Self-test" on PLAN > MANAGE (or call RpSelfTest() from the   |
//| tester). With InpSelfTestOnStart=true it also runs in OnInit.       |
//+------------------------------------------------------------------+
int  g_stFail=0;
int  g_stPass=0;

void StOk(bool cond,string what)
  {
   if(cond)
     {
      g_stPass++;
      return;
     }
   g_stFail++;
   Print("[SELFTEST] FAIL: ",what);
  }

void StEq(int got,int want,string what)
  {
   StOk(got==want,what+" (got "+IntegerToString(got)+", want "+IntegerToString(want)+")");
  }

void StEqD(double got,double want,string what)
  {
   StOk(MathAbs(got-want)<=1e-9,what+" (got "+D2(got)+", want "+D2(want)+")");
  }

int RpSelfTest()
  {
   g_stFail=0;
   g_stPass=0;
   string savedPlan=PlanSave();
   //--- 1. the default plan of spec 9.3 - 9.9
   PlanLoadDefaults();
   StEq(PlanCount(PG_BIAS),6,"bias reasons: six items");
   StEq(PlanOnCount(PG_BIAS),6,"bias reasons: all ON");
   StEq(g_ps[PIdx(PG_BIAS,0)].a,BR_HTF,"bias 1 = HTF reaction array");
   StEq(g_ps[PIdx(PG_BIAS,0)].t,ICT_TF_D1,"bias 1 TF = Daily");
   StEq(g_ps[PIdx(PG_BIAS,1)].a,BR_SHARP,"bias 2 = Sharp Candle");
   StEq(g_ps[PIdx(PG_BIAS,5)].a,BR_PATH,"bias 6 = Path Clearance");
   StEq(PlanCount(PG_REACT),7,"reaction arrays: seven items");
   StEq(g_ps[PIdx(PG_REACT,3)].a,AN_PDEQ,"reaction 4 = PD/EQ");
   StEq(PlanCount(PG_CONF),4,"confirmations: four MSS rows");
   StEq(g_ps[PIdx(PG_CONF,0)].t,ICT_TF_M5,"MSS row 1 = M5");
   StEq(g_ps[PIdx(PG_CONF,3)].t,ICT_TF_H1,"MSS row 4 = H1");
   StEq(g_ps[PIdx(PG_CONF,2)].en,0,"MSS row 3 (M30) OFF");
   StEq(g_ps[PIdx(PG_CONF,3)].en,0,"MSS row 4 (H1) OFF");
   StEq(g_ps[PIdx(PG_CONF,0)].b,1,"MSS profile = AGGR (1)");
   StEq(PlanCount(PG_TARGET),7,"targets: seven items");
   StEq(g_ps[PIdx(PG_TARGET,5)].a,AN_PDH,"target 6 = PDH/PDL");
   StEq(g_ps[PIdx(PG_TARGET,0)].c,0,"target timing = In NY window");
   StEq(PlanCount(PG_STOP),1,"stops: one item");
   StEq(g_ps[PIdx(PG_STOP,0)].c,4,"stop reason = Beyond liquidity");
   StEq(PlanCount(PG_PART),1,"partials: one item");
   StEq(g_ps[PIdx(PG_PART,0)].c,4,"partial = 50%");
   StEq(g_ps[PIdx(PG_PART,0)].d,3,"partial at R = 2");
   //--- 2. ON/OFF semantics: Clear keeps the rows, Defaults restores them
   PlanClearGroup(PG_TARGET);
   StEq(PlanCount(PG_TARGET),7,"Clear keeps the seven target rows");
   StEq(PlanOnCount(PG_TARGET),0,"Clear switches every target OFF");
   PlanDefaults(PG_TARGET);
   StEq(PlanOnCount(PG_TARGET),7,"Defaults switches them back ON");
   int added=PlanAdd(PG_TARGET);
   StEq(added,7,"add appends at index 7");
   StEq(PlanCount(PG_TARGET),8,"add makes eight targets");
   PlanSlotDel(PG_TARGET,7);
   StEq(PlanCount(PG_TARGET),7,"delete compacts back to seven");
   //--- 3. the three models
   StEqD(ModelFactor(RP_M_NORMAL),1.0,"Normal factor 1.0");
   StEqD(ModelFactor(RP_M_AGGR),InpAggrFactor,"AGGR factor = InpAggrFactor");
   StEqD(ModelFactor(RP_M_VAGGR),InpVAggrFactor,"V-AGGR factor = InpVAggrFactor");
   //--- 4. R of a what-if model (own stop distance = 1R)
   SPos t;
   ZeroMemory(t);
   t.type=RP_BUY;
   t.entry=100.0;
   t.nSL=99.0;
   StEqD(RuScnR(t,99.0,102.0),2.0,"buy R: entry 100, SL 99, exit 102 = +2R");
   StEqD(RuScnR(t,99.0,98.5),-1.5,"buy R: exit 98.5 = -1.5R");
   t.type=RP_SELL;
   StEqD(RuScnR(t,101.0,98.0),2.0,"sell R: entry 100, SL 101, exit 98 = +2R");
   //--- spec 6.2.2: a what-if model is measured from its own entry and its own stop
   t.type=RP_BUY;
   t.nEn=101.0;
   t.nSL=99.5;
   StEqD(RuScnEntry(t,RP_M_NORMAL),101.0,"RuScnEntry returns the entry of the model");
   StEqD(RuScnRAt(t,RuScnEntry(t,RP_M_NORMAL),99.5,102.0),1.0/1.5,"model R: (102-101)/(101-99.5) = +0.67R");
   StEqD(RuScnRAt(t,RuScnEntry(t,RP_M_NORMAL),99.5,99.5),-1.0,"model R: the model stop is -1R of that model");
   SPos t2;
   ZeroMemory(t2);
   t2.entry=100.0;
   t2.type=RP_BUY;
   StEqD(RuScnEntry(t2,RP_M_AGGR),100.0,"a model without its own entry falls back to the trade entry");
   //--- 5. REVIEW default outcomes (spec 10.2)
   SClosed c;
   ZeroMemory(c);
   c.rDist=1.0;
   c.resR=-1.0;
   c.reason="SL";
   c.items="Overall (whole trade)~Target 1: OB H1~Stop 1: Lower-TF stop H1~Partial 1: At target array H1";
   c.outc="";
   c.scn="AGGR";
   SPos pp;
   ZeroMemory(pp);
   pp.initSL=99.0;
   pp.initTP=104.0;
   pp.worstPx=99.0;
   ReviewSetDefaults(c,pp);
   StEq(ReviewOutcome(c,0),0,"Overall of a stopped trade = FAILED");
   StEq(ReviewOutcome(c,2),0,"the default stop of a stopped trade = FAILED");
   StEq(ReviewOutcome(c,1),1,"a target with fewer than three planned targets = PART>FAIL+REV");
   //--- three planned items together (targets + partials) are AS PLANNED (spec 10.2)
   SClosed c3;
   ZeroMemory(c3);
   c3.rDist=1.0;
   c3.resR=2.0;
   c3.reason="TP";
   c3.items="Overall (whole trade)~Target 1: OB H1~Target 2: FVG H1~Partial 1: At target array H1~Stop 1: Lower-TF stop H1";
   ReviewSetDefaults(c3,pp);
   StEq(ReviewOutcome(c3,0),2,"three planned items, closed at TP: overall AS PLANNED");
   StEq(ReviewOutcome(c3,2),2,"three planned items: target 2 AS PLANNED");
   StEq(ReviewOutcome(c3,3),2,"three planned items: partial 1 AS PLANNED");
   //--- 6. TF ranges fixed by the specification
   int lo=0,hi=0;
   PlanTfRange(PG_REACT,lo,hi);
   StEq(lo,ICT_TF_M15,"reaction arrays start at M15 (spec 2.1)");
   StEq(hi,ICT_TF_MN,"reaction arrays end at Monthly (spec 2.1)");
   PlanTfRange(PG_CONF,lo,hi);
   StEq(lo,ICT_TF_M1,"confirmations start at M1 (spec 2.3)");
   StEq(hi,ICT_TF_H1,"confirmations end at H1 (spec 2.3)");
   PlanTfRange(PG_TARGET,lo,hi);
   StEq(lo,ICT_TF_H1,"targets start at H1 (spec 2.4)");
   StEq(hi,ICT_TF_MN,"targets end at Monthly (spec 2.4)");
   //--- 7. journal.csv: the header and the row must have the same number of columns
   SPos z;
   ZeroMemory(z);
   z.id=1;
   z.sym="TEST";
   z.type=RP_BUY;
   z.setup="OB";
   z.notes="note, with a comma";           // a comma inside the quoted notes must not count
   z.snap=BuildSnapshot(g_bid);
   int hf=JournalCountFields(JournalHeader());
   int rf=JournalCountFields(JournalRow(z,0,0.0,"selftest"));
   StOk(hf>100,"journal.csv has more than 100 columns (got "+IntegerToString(hf)+")");
   StEq(rf,hf,"journal.csv header and row have the same column count");
   //--- 8. Covering Candle predicates (spec 7.3.3 / 7.3.4)
   //--- BUY trade: previous candle bullish, new candle bearish and closing at/below its open
   StOk(RuCoverBlockOk(true,1.120,1.095,1.100,1.115),"buy: bearish candle closes below the previous open = covering candle");
   StOk(!RuCoverBlockOk(true,1.090,1.110,1.100,1.115),"buy: a bullish candle is never the covering candle");
   StOk(!RuCoverBlockOk(true,1.120,1.101,1.100,1.115),"buy: close above the previous open is not a block");
   StOk(!RuCoverBlockOk(true,1.120,1.095,1.110,1.100),"buy: previous candle bearish = no opposing block");
   //--- SELL trade is the mirror image
   StOk(RuCoverBlockOk(false,1.100,1.125,1.120,1.105),"sell: bullish candle closes above the previous open = covering candle");
   StOk(!RuCoverBlockOk(false,1.100,1.125,1.110,1.120),"sell: previous candle bullish = no opposing block");
   //--- case 2 (spec 7.3.4): closes against the trade, crosses the low of the covering candle,
   //--- closes below its close, body >= largest wick
   StOk(RuCoverCase2Ok(true,1.104,1.1045,1.091,1.092,1.113,1.100,1.105),"buy case 2: bearish candle crosses the low, body >= wick");
   StOk(!RuCoverCase2Ok(true,1.096,1.0965,1.091,1.0955,1.113,1.100,1.105),"buy case 2: tiny body (body < wick) is rejected");
   StOk(!RuCoverCase2Ok(true,1.104,1.1045,1.101,1.102,1.113,1.100,1.105),"buy case 2: low did not cross the covering low");
   StOk(!RuCoverCase2Ok(true,1.115,1.1152,1.0995,1.106,1.113,1.100,1.105),"buy case 2: close did not go below the covering close");
   StOk(RuCoverCase2Ok(false,1.096,1.109,1.0955,1.108,1.108,1.100,1.105),"sell case 2: bullish candle crosses the high, body >= wick");
   StOk(!RuCoverCase2Ok(false,1.096,1.109,1.0955,1.104,1.108,1.100,1.105),"sell case 2: close did not go above the covering close");
   //--- CSV column counter: a comma inside quotes is one field
   StEq(JournalCountFields("a,b,\"c,d\",e"),4,"JournalCountFields: quoted comma does not split a field");
   StEq(JournalCountFields("a,b,c"),3,"JournalCountFields: three plain fields");
   StEq(JournalCountFields(""),1,"JournalCountFields: an empty line is one field");
   //--- 8b. an order that never filled has no snapshot: the row still keeps the header layout
   SPos z2;
   ZeroMemory(z2);
   z2.id=2;
   z2.sym="TEST";
   z2.type=RP_SELL;
   z2.placed=1700000000;
   z2.filled=0;
   z2.snap="";
   StEq(JournalCountFields(SnapshotNA()),JournalCountFields(SnapshotHeader()),
        "SnapshotNA fills exactly the snapshot columns");
   StEq(JournalCountFields(JournalRow(z2,0,0.0,"not filled (selftest)")),hf,
        "a cancelled order (no snapshot) keeps the journal column count");
   //--- no R, no MAE and no MFE for an order that never filled
   string rowNoFill=JournalRow(z2,0,0.0,"not filled");
   string parts[];
   int nf=StringSplit(rowNoFill,',',parts);
   StOk(nf>20 && parts[18]=="NA","result_R is NA for a never filled order");
   StOk(nf>20 && parts[19]=="NA","mae_R is NA for a never filled order");
   //--- a quote in notes never breaks the CSV
   SPos z3;
   ZeroMemory(z3);
   z3.id=3;
   z3.notes="say \"hi\" now";
   z3.snap="";
   StEq(JournalCountFields(JournalRow(z3,0,0.0,"q")),hf,"a quote inside notes keeps the column count");
   StOk(StringFind(JournalRow(z3,0,0.0,"q"),"say 'hi' now")>0,"JQ turns the quote into a single quote");
   //--- 8b2. review.csv: header and row must have the same number of columns
   SClosed rv;
   ZeroMemory(rv);
   rv.id=7;
   rv.sym="TEST";
   rv.dir=1;
   rv.reason="manual, with a comma";
   rv.items="Overall (whole trade)~Target 1: OB H1~Target 2: FVG H1~Partial 1: At target array H1";
   rv.rDist=1.0;
   rv.resR=1.5;
   rv.scn="Normal";
   rv.betterPx=1.2;
   rv.betterArr="H4 FVG+";
   rv.stopModels="(analysis) Normal SL 1.0";
   ReviewSetDefaults(rv,pp);
   int rhf=JournalCountFields(ReviewHeader());
   StEq(JournalCountFields(ReviewRow(rv)),rhf,"review.csv header and row have the same column count");
   StOk(StringFind(ReviewRow(rv),",manual  with a comma,")>0,"a comma in the reason is removed from review.csv");
   //--- 8c. DST switches at 02:00 local on the transition Sunday (US) / 01:00 (EU)
   StOk(!TzUsDst(StringToTime("2026.03.08 01:59")),"US DST: not yet at 01:59 on the second Sunday of March");
   StOk(TzUsDst(StringToTime("2026.03.08 02:00")),"US DST: active from 02:00 on the second Sunday of March");
   StOk(!TzUsDst(StringToTime("2026.03.07 12:00")),"US DST: off the day before the switch");
   StOk(TzUsDst(StringToTime("2026.11.01 01:59")),"US DST: still active at 01:59 on the first Sunday of November");
   StOk(!TzUsDst(StringToTime("2026.11.01 02:00")),"US DST: off from 02:00 on the first Sunday of November");
   StOk(TzUsDst(StringToTime("2026.06.15 12:00")),"US DST: active in June");
   StOk(!TzUsDst(StringToTime("2026.01.15 12:00")),"US DST: off in January");
   StOk(!TzEuDst(StringToTime("2026.03.29 00:59")),"EU DST: not yet at 00:59 on the last Sunday of March");
   StOk(TzEuDst(StringToTime("2026.03.29 01:00")),"EU DST: active from 01:00 on the last Sunday of March");
   StOk(TzEuDst(StringToTime("2026.10.25 00:59")),"EU DST: still active at 00:59 on the last Sunday of October");
   StOk(!TzEuDst(StringToTime("2026.10.25 01:00")),"EU DST: off from 01:00 on the last Sunday of October");
   //--- the NY windows are mapped through the server offset (winter GMT+2 / summer GMT+3 feed)
   STzConfig tc;
   tc.winterOffset=2;
   tc.dstMode=TZ_DST_US;
   MqlDateTime tds;
   TimeToStruct(TzServerToNY(tc,StringToTime("2026.06.10 08:30")),tds);
   StEq(tds.hour*60+tds.min,90,"summer: server 08:30 on a GMT+3 feed is 01:30 New York");
   TimeToStruct(TzServerToNY(tc,StringToTime("2026.01.14 08:30")),tds);
   StEq(tds.hour*60+tds.min,90,"winter: server 08:30 on a GMT+2 feed is 01:30 New York");
   TimeToStruct(TzServerToNY(tc,StringToTime("2026.01.14 13:30")),tds);
   StEq(tds.hour*60+tds.min,6*60+30,"winter: server 13:30 is 06:30 New York (London window closed, NY window not open)");
   //--- 9. helpers
   StEq(RuParseMin("14:00",0),840,"RuParseMin 14:00 = 840");
   StOk(RuLimit()>=1,"stop limit >= 1");
   if(ArraySize(g_closed)>0)
      StOk(ReviewItemCount(g_closed[0])>=1,"the first closed trade has REVIEW items");
   //--- restore the plan the user had
   PlanLoad(savedPlan);
   Print("[SELFTEST] ",IntegerToString(g_stPass)," passed, ",IntegerToString(g_stFail)," failed");
   return g_stFail;
  }
//+------------------------------------------------------------------+
