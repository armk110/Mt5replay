//+------------------------------------------------------------------+
//|                                                    MT5Replay.mq5 |
//|  MT5 Replay Trading Simulator v1.9                                |
//|  Bar/tick replay on a custom symbol + simulated trading, journal, |
//|  ICT PD-array overlays and NY-time sessions/killzones.            |
//+------------------------------------------------------------------+
#property copyright "MT5 Replay v1"
#property version   "1.90"
#property description "Market replay on a custom symbol (EURUSD.rp etc.) with simulated trading,"
#property description "risk-based lots, draggable SL/TP, partial closes, CSV journal,"
#property description "ICT PD arrays and NY sessions/killzones. Attach to EURUSD/GBPUSD/XAUUSD chart."

enum ENUM_RP_TZMODE
  {
   RP_TZ_AUTO=0,      // Auto (server clock, US DST - typical GMT+2/+3)
   RP_TZ_US=1,        // Manual winter offset + US DST
   RP_TZ_EU=2,        // Manual winter offset + EU DST
   RP_TZ_NONE=3       // Manual fixed offset, no DST
  };

input group "=== Replay ==="
input string   InpSymbolSuffix      = "";          // Broker suffix override (e.g. m or .r), empty = auto
input datetime InpStartTime         = 0;           // Start time on first attach (0 = resume / 7 days ago)
input int      InpHistoryDays       = 60;          // Days of M1 history loaded before start
input int      InpHistoryYearsHTF   = 6;           // Years of D1/W1/MN history left of the start (0 = off)
input int      InpPickDays          = 180;         // Days loaded for "Click chart" pick mode
input bool     InpUseRealTicks      = true;        // Use broker real ticks when available
input int      InpSynthTicksPerBar  = 24;          // Synthetic ticks per M1 bar (no real ticks)
input int      InpDefaultSpreadPts  = 0;           // Spread (points) if bar has none (0 = current)
input int      InpWindowMinutes     = 60;          // Tick window loaded at a time (minutes)
input int      InpGapSkipSec        = 120;         // Skip idle gaps longer than this (sim seconds)
input int      InpTimerMs           = 40;          // Timer period (ms)
input string   InpLondonOpenNY      = "03:00";     // "London>" jump target (NY time)
input string   InpNYOpenNY          = "08:30";     // "NY>" jump target (NY time)

input group "=== Panel ==="
input double   InpPanelScale        = 2.0;         // Panel size (1.0 = small, 2.0 = double; A-/A+ on the panel)
input double   InpPanelWidthScale   = 1.25;        // Extra panel width (1.25 = +25%; W-/W+ on the panel)
input bool     InpPanelSelfCheck    = true;        // Check the panel layout for overlaps (Experts log)

input group "=== Panel theme (colours) ==="
input color    InpThBg              = C'18,20,28';    // Panel background
input color    InpThHeader          = C'30,46,78';    // Header bar
input color    InpThBorder          = C'70,78,98';    // Panel border
input color    InpThBtn             = C'50,56,72';    // Neutral button
input color    InpThOff             = C'42,44,52';    // OFF cell / toggle
input color    InpThTabOn           = C'0,150,136';   // Active tab / selected
input color    InpThPlay            = C'30,100,200';  // Play / speed / step (blue)
input color    InpThPlayOn          = C'0,170,240';   // Play button while playing
input color    InpThJumpBack        = C'120,70,180';  // Jump back buttons (purple)
input color    InpThJumpFwd         = C'0,128,140';   // Jump forward buttons (teal)
input color    InpThBuy             = C'0,150,80';    // BUY (green)
input color    InpThSell            = C'200,40,50';   // SELL (red)
input color    InpThPending         = C'185,135,0';   // PLACE pending (amber)
input color    InpThClose           = C'215,105,20';  // Partial close / close (orange)
input color    InpThCloseAll        = C'140,20,30';   // CLOSE ALL (dark red)
input color    InpThWarn            = C'230,120,0';   // Active mode (pick / plan)

input group "=== Account ==="
input double   InpInitialBalance    = 10000;       // Initial virtual balance
input bool     InpResetAccount      = false;       // Reset virtual account on load
input double   InpCommissionPerLot  = 0.0;         // Commission per lot, round turn
input double   InpDefaultRiskPct    = 1.0;         // Default risk % per trade
input double   InpDefaultSLPts      = 150;         // Default SL distance (points)
input double   InpDefaultTP_R       = 3.0;         // Default TP as R multiple (plan TP follows entry/SL until dragged)
input double   InpPlanSLAtrMult     = 1.5;         // "SL: ATR" mode: SL = x * ATR14 of the chart TF
input bool     InpOneClickTrade     = false;       // true = BUY/SELL open at once (no SL/TP confirm step)
input double   InpMinRR             = 3.0;         // Minimum R:R - below it the plan shows an orange "R<3" warning (never blocks)

input group "=== Entry models: Normal / AGGR / V-AGGR (v1.9) ==="
input double   InpAggrFactor        = 0.5;         // AGGR model: default SL distance = x * Normal SL distance (drag the lines to a pivot/array)
input double   InpVAggrFactor       = 0.25;        // V-AGGR model: default SL distance = x * Normal SL distance
input color    InpColAggr           = clrDarkOrange; // AGGR model lines (dotted)
input color    InpColVAggr          = clrHotPink;  // V-AGGR model lines (dotted)
input bool     InpModelNormalOn     = false;       // MAIN page default: Normal model lines ON
input bool     InpModelAggrOn       = true;        // MAIN page default: AGGR model lines ON (spec 9.11)
input bool     InpModelVAggrOn      = false;       // MAIN page default: V-AGGR model lines ON

input group "=== Plan: your own extra options (comma separated, v1.7) ==="
input string   InpBiasReasonsExtra  = "";          // Extra bias reasons
input string   InpConfirmExtra      = "";          // Extra confirmation types (after BOS,MSS,CHoCH)
input string   InpStopReasonsExtra  = "";          // Extra stop / SL-move reasons
input string   InpPartialReasonsExtra = "";        // Extra partial-close reasons

input group "=== Review (v1.7) ==="
input string   InpAfterCloseNY      = "17:00";     // After-close tracking ends at this NY time of the next weekday (or at the stop level)

input group "=== Journal ==="
input string   InpSetupList         = "OB,FVG,BOS/CHoCH,Liquidity Sweep,S/R,Breaker,Trendline,Other"; // Setup types (comma separated)
input bool     InpUseCommonFolder   = true;        // Files in Common\Files\MT5Replay (else MQL5\Files)
input double   InpConfTolATR        = 0.25;        // Auto-confluence tolerance (x ATR14)

input group "=== ICT arrays ==="
input int      InpIctBars           = 300;         // Bars scanned per timeframe (M15..H4)
input int      InpIctBarsM1         = 400;         // Bars scanned on M1 (~6.5 hours)
input int      InpIctBarsM5         = 400;         // Bars scanned on M5 (~1.5 days)
input ENUM_TIMEFRAMES InpLowTfArraysMaxChart = PERIOD_H1; // M1/M5 arrays drawn only on charts up to this TF
input int      InpIctMaxPerType     = 3;           // Max active arrays shown per type/TF (panel -/+)
input bool     InpShowMitigated     = false;       // Show mitigated/invalidated arrays (dimmed)
input int      InpIctMaxInvalid     = 1;           // Max invalidated arrays shown per type/TF (if shown)
input int      InpExtendBars        = 8;           // Extend active arrays N bars past the current bar
input int      InpArrayLabelSize    = 9;           // Array / session label font size
input double   InpIctMinGapATR      = 0.05;        // Min FVG size (x ATR14)
input double   InpIctDispFactor     = 1.5;         // OB displacement: body >= x * avg body
input double   InpIctEqTolATR       = 0.10;        // EQH/EQL tolerance (x ATR14)
input int      InpOverlayRefreshMs  = 1000;        // Overlay refresh (ms real time)
input color    InpColM1             = clrMediumPurple; // Colour M1
input color    InpColM5             = clrAqua;     // Colour M5
input color    InpColM15            = clrSilver;   // Colour M15
input color    InpColM30            = clrLightSeaGreen; // Colour M30
input color    InpColH1             = clrDodgerBlue; // Colour H1
input color    InpColH4             = clrOrange;   // Colour H4
input color    InpColD1             = clrMagenta;  // Colour D1
input color    InpColW1             = clrLime;     // Colour W1
input color    InpColMN             = clrGold;     // Colour MN

input group "=== Sessions / Killzones (New York time) ==="
input ENUM_RP_TZMODE InpServerTZMode = RP_TZ_AUTO; // Server time zone mode
input int      InpServerWinterGMT   = 2;           // Manual: server GMT offset in winter
input int      InpSessionDays       = 3;           // Days of sessions drawn
input string   InpSessAsia          = "18:00-03:00"; // Asia session
input string   InpSessLondon        = "03:00-11:00"; // London session
input string   InpSessNY            = "08:00-17:00"; // New York session
input string   InpKzAsia            = "20:00-00:00"; // Asian killzone
input string   InpKzLondon          = "02:00-05:00"; // London killzone
input string   InpKzNYAM            = "07:00-10:00"; // NY AM killzone
input string   InpKzNYLunch         = "12:00-13:00"; // NY lunch
input string   InpKzNYPM            = "13:30-16:00"; // NY PM killzone
input string   InpKzLondonClose     = "10:00-12:00"; // London close killzone
input string   InpSbLondon          = "03:00-04:00"; // Silver Bullet London
input string   InpSbAM              = "10:00-11:00"; // Silver Bullet AM
input string   InpSbPM              = "14:00-15:00"; // Silver Bullet PM
input color    InpColAsia           = C'60,60,140';  // Asia colour
input color    InpColLondon         = C'40,110,60';  // London colour
input color    InpColNY             = C'130,60,40';  // New York colour
input color    InpColKzAsia         = clrSlateBlue;  // Asian KZ colour
input color    InpColKzLondon       = clrMediumSeaGreen; // London KZ colour
input color    InpColKzNYAM         = clrTomato;     // NY AM KZ colour
input color    InpColKzLunch        = clrGray;       // NY lunch colour
input color    InpColKzNYPM         = clrSandyBrown; // NY PM KZ colour
input color    InpColKzLClose       = clrMediumOrchid; // London close colour
input color    InpColSB             = clrGold;       // Silver Bullet colour
input color    InpColMidnight       = clrAqua;       // Midnight open colour
input color    InpCol0830           = clrKhaki;      // 08:30 open colour

input group "=== NY windows (current day only, New York time) ==="
input string   InpNYWin1            = "01:30-05:30"; // Window 1
input string   InpNYWin2            = "07:00-12:00"; // Window 2
input color    InpColNYWin1         = clrDeepSkyBlue; // Window 1 colour
input color    InpColNYWin2         = clrOrange;     // Window 2 colour
input ENUM_LINE_STYLE InpNYWinStyle = STYLE_DOT;     // Style of the vertical start/end lines

input group "=== Rules (v1.9) ==="
input int      InpStopLimit         = 2;           // Stops in one London / New York window before trading stops until the next window (a target takes one away)
input bool     InpStopLimitBlock    = true;        // true = CONFIRM is refused at the limit, false = only a warning (see the open conflict note in README)
input bool     InpAutoRun           = true;        // Auto: run the clear-cut management rules (14:00 NY, window end R>=1, Friday 15:30, AGGR 2R/1R, R:R=3, Covering Candle)
input bool     InpReminders         = true;        // Reminders with a Run button for the rules that need judgement
input bool     InpSelfTestOnStart   = false;       // Run the internal self-test when the EA starts (result in the Experts log)
input string   InpCheckNY           = "14:00";     // NY time of the first-target check
input string   InpWeekEndNY         = "15:30";     // Friday NY time: close the trades before the weekend
input int      InpNewsLevel         = 2;           // News listed for the London / New York windows: 3 = red only, 2 = red + orange, 1 = also yellow
input bool     InpNewsCsv           = true;        // If the MT5 calendar has no data, read MT5Replay\news.csv
input bool     InpNewsOnChart       = true;        // Show red news on the replay chart (default ON, own switch on the SESSIONS page)
input int      InpNewsChartMinutes  = 30;          // Red-news band on the chart: +/- this many minutes around the news
input color    InpColNewsRed        = clrRed;      // Red news band colour

input group "=== Higher / lower TF mini candles ==="
input int      InpMiniOffsetBars    = 6;             // Gap (chart bars) between the last bar and the first group
input int      InpMiniShiftPct      = 35;            // Chart right margin % while mini candles are ON (10-50)
input int      InpMiniRightPadPx    = 10;            // Gap (pixels) between the candles and the price scale
input int      InpMiniLabelSize     = 7;             // Label font size (TF + time left)
input int      InpMiniLabelGapPx    = 6;             // Gap (pixels) between the candle and its label
input color    InpMiniBull          = clrMediumSeaGreen; // Bull candle colour
input color    InpMiniBear          = clrIndianRed;  // Bear candle colour

#include "RP_ICT.mqh"
#include "RP_Sessions.mqh"
#include "RP_Common.mqh"
#include "RP_Plan.mqh"
#include "RP_Feed.mqh"
#include "RP_Trade.mqh"
#include "RP_Analysis.mqh"
#include "RP_Journal.mqh"
#include "RP_Review.mqh"
#include "RP_State.mqh"
#include "RP_Draw.mqh"
#include "RP_Extras.mqh"
#include "RP_Rules.mqh"
#include "RP_SelfTest.mqh"
#include "RP_Panel.mqh"

//--- fresh attach: every array cell, the master switch and all sessions start OFF;
//--- overlay display options come back to the input values
void ResetOverlayDefaults()
  {
   g_drawArrays=false;
   for(int k=0; k<ICT_KINDS; k++)
      for(int t=0; t<ICT_NTF; t++)
         g_vis[k][t]=false;
   for(int i=0; i<RP_NSESS; i++)
      g_sessOn[i]=false;
   g_showOld=InpShowMitigated;
   g_maxPer=(InpIctMaxPerType<1 ? 1 : InpIctMaxPerType);
   g_nyWinOn[0]=false;
   g_nyWinOn[1]=false;
   g_miniHi=false;
   g_miniLo=false;
   g_resetOnRestart=false;   // v1.5: "Reset on restart" starts OFF on every fresh attach
   g_newsOnChart=InpNewsOnChart;   // v1.9: red news on the chart has its own switch (spec 1.6)
  }

//--- defaults applied before the saved state is loaded
void ApplyDefaults()
  {
   g_riskPct=InpDefaultRiskPct;
   g_slPts=InpDefaultSLPts;
   g_rr=InpDefaultTP_R;
   g_resetBal=(InpInitialBalance>0.0 ? InpInitialBalance : 10000.0);
   g_manualLots=0.10;
   g_customPct=30;
   for(int q=0; q<ArraySize(g_setupList); q++)
      if(g_setupList[q]=="Liquidity Sweep")
         g_setupIdx=q;         // spec 9.9: the default Setup is Liquidity Sweep
   for(int i=0; i<RP_NARR; i++)
      g_arrTf[i]=0;
   PlanLoadDefaults();          // spec 9.1.1: in an empty PLAN the group defaults are ON
   g_planTab=0;
   g_pkG=-1;
   g_modelOn[RP_M_NORMAL]=InpModelNormalOn;
   g_modelOn[RP_M_AGGR]=InpModelAggrOn;
   g_modelOn[RP_M_VAGGR]=InpModelVAggrOn;
   g_autoRun=InpAutoRun;
   g_applyPlan=true;              // spec 9.10: Apply Plan to Selected is a toggle, ON by default
   RsEnd();
   g_scale=MathMax(0.75,MathMin(3.0,InpPanelScale));
   g_wscale=MathMax(0.8,MathMin(2.0,InpPanelWidthScale));
   ResetOverlayDefaults();
  }

datetime ChooseStart(long savedSim)
  {
   if(savedSim>0 && CountOpen()>0)
      return (datetime)(savedSim/1000);
   if(InpStartTime>0)
      return InpStartTime;
   if(savedSim>0)
      return (datetime)(savedSim/1000);
   return (datetime)((long)TimeCurrent()-7*86400);
  }

void SetupChart()
  {
   ChartSetInteger(0,CHART_SHOW_ASK_LINE,true);
   ChartSetInteger(0,CHART_SHIFT,true);
   ChartSetInteger(0,CHART_AUTOSCROLL,true);
   ChartSetInteger(0,CHART_EVENT_OBJECT_DELETE,false);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   g_idle=false;
   ArrayResize(g_setupList,0);
   StringSplit(InpSetupList,',',g_setupList);
   PlanInitLists();
   IctDefaultParams(g_ictParams);
   g_ictParams.minGapAtr=InpIctMinGapATR;
   g_ictParams.dispFactor=InpIctDispFactor;
   g_ictParams.eqTolAtr=InpIctEqTolATR;
   ApplyDefaults();
   InitSessions();
   string savedSrc="";
   long savedSim=LoadState(savedSrc);
   LoadAccount();
   ClosedLoad();
   int reason=UninitializeReason();
   //--- only a timeframe/symbol switch keeps the overlay toggles; any fresh attach,
   //--- parameter change or terminal restart starts with everything OFF
   if(reason!=REASON_CHARTCHANGE)
      ResetOverlayDefaults();
   IctCacheInvalidate();

   //--- attached to a normal chart: prepare the replay symbol and switch this chart to it
   if(!IsReplaySymbol(_Symbol))
     {
      if(reason==REASON_CHARTCHANGE)
        {
         g_idle=true;
         Comment("MT5 Replay idle: this chart is not a replay symbol. Re-attach the EA to start.");
         return INIT_SUCCEEDED;
        }
      string base=BaseOf(_Symbol);
      if(base=="")
         base=BaseOf(savedSrc);
      if(base=="")
         base="EURUSD";
      g_src=ResolveSource(base);
      if(g_src=="")
        {
         Alert("MT5 Replay: symbol ",base," not found. Set InpSymbolSuffix.");
         return INIT_FAILED;
        }
      if(!EnsureCustom(g_src,g_sym))
        {
         Alert("MT5 Replay: ",g_msg);
         return INIT_FAILED;
        }
      if(!ReplayReset(ChooseStart(savedSim)))
        {
         Alert("MT5 Replay: ",g_msg);
         return INIT_FAILED;
        }
      SaveState();
      g_idle=true;   // the EA re-initialises on the replay chart
      ChartSetSymbolPeriod(0,g_sym,(ENUM_TIMEFRAMES)_Period);
      return INIT_SUCCEEDED;
     }

   //--- running on the replay chart
   g_sym=_Symbol;
   g_src=SourceOfReplay(_Symbol);
   if(!SymbolSelect(g_src,true))
     {
      Alert("MT5 Replay: source symbol ",g_src," not available");
      return INIT_FAILED;
     }
   SymbolSelect(g_sym,true);
   UpdateDefaultSpread();
   if(reason==REASON_CHARTCHANGE && savedSim>0)
     {
      //--- timeframe / symbol switch: continue where we were
      g_simMsc=savedSim;
      MqlRates r[];
      if(CopyRates(g_sym,PERIOD_M1,0,1,r)==1)
        {
         g_bid=r[0].close;
         g_ask=NormalizeDouble(g_bid+(r[0].spread>0 ? (double)r[0].spread : g_defSpread)*SymPoint(),SymDigits());
        }
      MqlTick lt;
      if(SymbolInfoTick(g_sym,lt) && lt.bid>0.0 && MathAbs((double)(lt.time_msc-g_simMsc))<120000.0)
        {
         g_bid=lt.bid;
         g_ask=lt.ask;
        }
      LoadWindow(g_simMsc+1);
     }
   else
     {
      //--- fresh attach or terminal restart: rebuild history up to the saved moment
      if(!ReplayReset(ChooseStart(savedSim)))
        {
         Alert("MT5 Replay: ",g_msg);
         return INIT_FAILED;
        }
     }
   SetupChart();
   PlanRestore();
   Comment("");
   g_startStr=TStr(SimTime());
   g_ffStr=TStr(SimTime()+3600);
   EventSetMillisecondTimer(InpTimerMs<10 ? 10 : InpTimerMs);
   g_lastTimerMs=GetTickCount64();
   PanelBuild();
   TradeLinesRedraw();
   MiniApplyShift();
   g_overlayDirty=true;
   OverlayStep(true);
   if(g_planActive)
      PlanUpdate();
   if(InpSelfTestOnStart)
      RpSelfTest();
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(!g_idle)
     {
      FlushBatch();
      SaveAll();
     }
   PanelClear();
   if(reason!=REASON_CHARTCHANGE)
     {
      long ids[];
      int n=ReplayCharts(ids);
      for(int i=0; i<n; i++)
        {
         ObjectsDeleteAll(ids[i],"RP_A_");
         ObjectsDeleteAll(ids[i],"RP_S_");
         ObjectsDeleteAll(ids[i],"RP_L_");
         ObjectsDeleteAll(ids[i],"RP_P_");
         ObjectsDeleteAll(ids[i],"RP_W_");
         ObjectsDeleteAll(ids[i],"RP_M_");
         ObjectsDeleteAll(ids[i],"RP_N_");
        }
      ChartSetDouble(0,CHART_SHIFT_SIZE,10.0);
     }
   Comment("");
  }

//+------------------------------------------------------------------+
void OnTick()
  {
   //--- ticks are generated by the EA itself; nothing to do here
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   if(g_idle)
      return;
   ulong now=GetTickCount64();
   //--- deferred Start / Fast-fwd: read the edit box directly (ENDEDIT may arrive after the click)
   if(g_deferStartMs>0 && now>=g_deferStartMs)
     {
      g_deferStartMs=0;
      g_startStr=ReadEdit("START",g_startStr);
      StartFromText(g_startStr);
      SaveState();
      PanelBuild();
      TradeLinesRedraw();
      OverlayStep(true);
     }
   //--- v1.5: an unconfirmed "Reset acct" press expires after a few seconds
   if(g_resetArmMs>0 && now>g_resetArmMs)
     {
      g_resetArmMs=0;
      PSetText("RP_B_RSTACC","Reset acct");
      PBtnColor("RP_B_RSTACC",C_CLALL);
      SetMsg("Account reset NOT done (not confirmed)");
     }
   if(g_deferGoMs>0 && now>=g_deferGoMs)
     {
      g_deferGoMs=0;
      g_ffStr=ReadEdit("FF",g_ffStr);
      datetime t;
      string err;
      if(!ParseUserTime(g_ffStr,t,err))
         SetErr(err);
      else
         JumpTo(t);
      SaveState();
      PanelBuild();
      TradeLinesRedraw();
      OverlayStep(true);
     }
   FeedStep();
   if(now-g_lastUiMs>=250)
     {
      g_lastUiMs=now;
      if(ArraySize(g_pos)>0)
         UpdateLineLabelsChart(ChartID());
      if(g_planActive)
         PlanUpdate();
      PanelRefresh();
      MiniStep(MiniGeometryChanged());
      //--- v1.8: reminders and the news list
      RuRemStep();
      if(g_page==2)
         RuNewsEnsure();
      bool rebuildRem=(g_remNew && g_page==0);
      bool rebuildNews=(g_newsNew && g_page==2);
      g_remNew=false;
      g_newsNew=false;
      if(rebuildRem || rebuildNews)
         PanelBuild();
     }
   OverlayStep(false);
   if(now-g_lastMirrorMs>=3000)
     {
      g_lastMirrorMs=now;
      long ids[];
      int n=ReplayCharts(ids);
      for(int i=0; i<n; i++)
         if(ids[i]!=ChartID())
            TradeLinesRedrawChart(ids[i]);
     }
   if(now-g_lastSaveMs>=5000)
     {
      g_lastSaveMs=now;
      SaveState();
      if(ArraySize(g_pos)>0)
         SaveAccount();
     }
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   if(g_idle)
      return;
   if(id==CHARTEVENT_OBJECT_CLICK)
     {
      if(StringFind(sparam,"RP_B_")==0)
        {
         if(HandleButton(sparam))
            PanelBuild();
         else
            PanelRefresh();
         //--- array / session toggles take effect immediately (draw or delete objects)
         if(g_overlayDirty)
            OverlayStep(true);
         return;
        }
      if(StringFind(sparam,"RP_L_EN_")==0 || StringFind(sparam,"RP_L_SL_")==0 || StringFind(sparam,"RP_L_TP_")==0)
        {
         long pid=StringToInteger(StringSubstr(sparam,8));
         if(FindPos(pid)>=0)
            g_selId=pid;
         PanelRefresh();
        }
      return;
     }
   if(id==CHARTEVENT_CLICK)
     {
      if(g_sharpPick && !InPanel((int)lparam,(int)dparam))
        {
         int sub0=0;
         datetime ts=0;
         double ps=0.0;
         if(ChartXYToTimePrice(0,(int)lparam,(int)dparam,sub0,ts,ps) && ts>0)
           {
            SharpPickAt(ts);
            PanelBuild();
           }
         return;
        }
      if(g_pickMode && !InPanel((int)lparam,(int)dparam))
        {
         int sub=0;
         datetime t=0;
         double p=0.0;
         if(ChartXYToTimePrice(0,(int)lparam,(int)dparam,sub,t,p) && t>0)
           {
            //--- v1.4: same checks as typed times (weekend -> next bar, too old -> first M1 day)
            StartAtTime(t,true);
            PanelBuild();
           }
        }
      return;
     }
   if(id==CHARTEVENT_OBJECT_DRAG)
     {
      if(StringFind(sparam,"RP_P_")==0)
        {
         //--- v1.9: every dragged line of every model keeps its price ("manual")
         PlanMarkManual(sparam);
         PlanUpdate();
         PanelRefresh();
         return;
        }
      if(StringFind(sparam,"RP_L_EN_")==0 || StringFind(sparam,"RP_L_SL_")==0 || StringFind(sparam,"RP_L_TP_")==0)
        {
         string w=StringSubstr(sparam,5,2);
         long pid=StringToInteger(StringSubstr(sparam,8));
         int i=FindPos(pid);
         if(i>=0)
           {
            double price=ObjectGetDouble(0,sparam,OBJPROP_PRICE);
            int which=(w=="SL" ? 0 : (w=="TP" ? 1 : 2));
            ModifyLevel(i,which,price,"drag");
           }
         TradeLinesRedraw();
         //--- v1.7: an SL move opens the reason strip on the MAIN page
         if(g_rsNew)
           {
            g_rsNew=false;
            PanelBuild();
           }
         else
            PanelRefresh();
        }
      return;
     }
   if(id==CHARTEVENT_CHART_CHANGE)
     {
      //--- chart window resized: re-fit the panel
      int ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
      if(ch!=g_lastChartH)
         PanelBuild();
      //--- v1.4: zoom / scroll / resize moves the right edge: re-anchor the TF candles
      if(g_miniHi || g_miniLo)
         MiniStep(true);
      return;
     }
   if(id==CHARTEVENT_OBJECT_ENDEDIT)
     {
      //--- remember the typed start time at once (the Start button also reads the box directly)
      //--- v1.4: check the typed time at once and say what to do next
      if(sparam=="RP_E_START" || sparam=="RP_E_FF")
        {
         bool isStart=(sparam=="RP_E_START");
         string txt=ObjectGetString(0,sparam,OBJPROP_TEXT);
         if(isStart)
            g_startStr=txt;
         else
            g_ffStr=txt;
         datetime tt;
         string err;
         if(!ParseUserTime(txt,tt,err))
            SetErr(err);
         else
            if((isStart ? g_deferStartMs : g_deferGoMs)==0)
               SetMsg((isStart ? "Start" : "Go-to")+string(" time OK: ")+TStr(tt)+" server (NY "+TimeToString(TzServerToNY(g_tz,tt),TIME_MINUTES)+
                      ") - now press "+(isStart ? "Restart here" : "Go >>"));
        }
      //--- v1.7: REVIEW page "Extra R" (empty or "auto" = use the automatic value)
      if(sparam=="RP_E_XR")
        {
         ReviewSetXR(ObjectGetString(0,sparam,OBJPROP_TEXT));
         PanelBuild();
         return;
        }
      PanelReadEdits();
      //--- v1.4: a new "TP R" value puts the plan TP back on automatic at that R
      if(sparam=="RP_E_RR" && g_planActive)
        {
         PlanSetTpManual(false);
         PlanUpdate();
        }
      SaveState();
      PanelRefresh();
      return;
     }
  }
//+------------------------------------------------------------------+
