//+------------------------------------------------------------------+
//| RP_Common.mqh - shared types, globals and helpers                 |
//| MT5 Replay Trading Simulator v1                                   |
//+------------------------------------------------------------------+
#define RP_PREFIX   "RP_"
#define RP_SUFFIX   ".rp"
#define RP_FOLDER   "MT5Replay\\"
#define RP_NARR     16

enum ENUM_RP_TYPE
  {
   RP_BUY=0,
   RP_SELL=1,
   RP_BUY_LIMIT=2,
   RP_SELL_LIMIT=3,
   RP_BUY_STOP=4,
   RP_SELL_STOP=5
  };

//--- one simulated position or pending order
struct SPos
  {
   long              id;
   string            sym;
   int               type;
   double            lots;
   double            initLots;
   double            entry;
   double            sl;
   double            tp;
   double            initSL;
   double            initTP;
   datetime          placed;
   datetime          filled;
   double            riskPct;
   double            riskMoney;
   double            mae;        // max adverse excursion (price distance)
   double            mfe;        // max favourable excursion (price distance)
   double            realized;   // realized money incl. commission
   double            comm;       // commission paid
   string            setup;
   string            area;
   string            bias;
   string            notes;
   string            arrTypes;   // "FVG|OB"
   string            arrTfs;     // "H4|H1"
   int               confCount;
   string            confTfMax;
   string            partials;   // "time:lots:price:pnl;..."
   string            snap;       // comma separated snapshot values
   double            plannedRR;  // TP distance / SL distance at entry (0 = no TP or SL)
   //--- v1.7: trade plan (journal text, items in priority order, ";" between items, "|" between fields)
   string            jBias;      // "Bull|H4"
   string            jBiasR;     // bias reasons
   string            jReact;     // reaction arrays
   string            jConf;      // confirmations
   string            jTarget;    // targets
   string            jStop;      // stops
   string            jPcPlan;    // planned partial closes
   string            scn;        // v1.9 entry model of this order: Normal / AGGR / V-AGGR
   string            altScn;     // the other models' plans (levels + R), for the journal
   string            pcLog;      // partial closes done: "25%@+1.20R(reason);..."
   string            slLog;      // SL moves: "+0.50R@08:31(reason);..."
   string            revItems;   // REVIEW item names, "^" separated
   //--- v1.9: the three entry models (Normal / AGGR / V-AGGR).
   //--- The traded model's levels are the order's own; the other two are recorded for analysis only
   //--- (they never touch the balance). state: 0 none, 1 open, 2 SL hit, 3 TP hit,
   //--- 4 closed together with the trade, 5 waiting for the pending fill
   double            nSL;        // Normal model: SL price
   double            nTP;
   double            nEn;        // Normal model: entry price
   int               nSt;
   double            nExit;
   bool              nTraded;    // this model opened a real order
   double            aSL;        // AGGR model: SL price
   double            aTP;
   double            aEn;
   int               aSt;
   double            aExit;
   bool              aTraded;
   double            vSL;        // V-AGGR model
   double            vTP;
   double            vEn;
   int               vSt;
   double            vExit;
   bool              vTraded;
   //--- v1.8: situation at entry (for the journal)
   string            xWin;       // "W1" / "W2" / "-" : NY trading window of the entry
   int               xStops;     // stops counted in that window at the entry
   string            xNews;      // news of that window (text)
   double            tgt1;       // price of the nearest plan target at entry (0 = none found)
   string            tgt1Txt;    // its label, e.g. "H4 FVG+"
   //--- v1.9: better entry point (the worst price after the entry without the stop being hit)
   double            worstPx;    // worst adverse price seen while the trade was open
   datetime          worstT;     // when it happened
   //--- v1.9: Covering Candle state machine (spec 7.3)
   int               ccStage;    // 0 waiting, 1 covering candle found, 2 done
   double            ccHi;       // extreme of the covering candle
   double            ccLo;
   double            ccClose;    // close of the covering candle
   datetime          ccBar;      // open time of the covering candle
   int               ccDir;      // direction against the trade (+1 CCL is bullish, -1 bearish)
   int               r1Sec;      // v1.9: seconds from the fill to the first +1R (0 = not reached yet)
  };

//--- v1.8: one news event of the current NY day
struct SNews
  {
   datetime          t;          // server time
   string            cur;
   int               imp;        // 3 red (high), 2 orange (medium), 1 yellow (low)
   string            title;
  };

//--- v1.7: one prioritized plan item (bias reason / reaction array / confirmation / target / stop / partial)
//--- a = main choice (-1 = empty slot), t = timeframe, p = probability (0 High, 1 Medium, 2 Low),
//--- b, c, d = extra fields; their meaning depends on the group (see RP_Plan.mqh)
struct SPlanSlot
  {
   int               a;
   int               t;
   int               p;
   int               b;
   int               c;
   int               d;
   int               en;      // 1 = the item is ON, 0 = switched off but still in the row (spec 9.1)
  };

//--- v1.9: functions of RP_Rules.mqh used by files included before it
void   RuInitPos(SPos &p,bool filledNow);
void   RuScnTick(int i);
void   RuScnFill(SPos &p);
void   RuOnClose(SPos &p,double px,string reason);
bool   RuTradeAllowed(string &msg);
void   RuResetAll();
void   RuDrawPosLines(long cid,int i);
string RuScnResult(int st);
double RuScnR(const SPos &p,double sl,double exitPx);
double RuScnRAt(const SPos &p,double entry,double sl,double exitPx);
bool   SaveTextAtomic(string name,string body);
double RuScnEntry(const SPos &p,int m);
void   RuRemFind();
void   RuCoverTick(int i);
void   RuNewsDraw();
double RuFirstTargetPx(const SPos &p);
int    RuNextTargetProb();
void   RuCPHere();
void   RuNewsEnsure();
string RuNearestArray(double price);
void   PlanApplyToSelected();

//--- v1.9: the three entry models (spec 6.1)
#define RP_M_NORMAL 0
#define RP_M_AGGR   1
#define RP_M_VAGGR  2
#define RP_NMODEL   3
bool     g_modelOn[RP_NMODEL];    // model buttons on the MAIN page (one, two or all three)
double   g_modelEn[RP_NMODEL];    // levels of the three models handed to OpenOrder
double   g_modelSL[RP_NMODEL];
double   g_modelTP[RP_NMODEL];
double   g_modelRisk[RP_NMODEL];  // lots / risk of each model at CONFIRM
double   g_modelLots[RP_NMODEL];

long     g_ruNextMsc=-1;      // sim time (msc) of the last reminder check
long     g_ccNextMsc=-1;      // v1.9: covering-candle check throttle (sim time)

//--- replay state
string   g_src="";            // source (broker) symbol, e.g. EURUSDm
string   g_sym="";            // custom replay symbol, e.g. EURUSDm.rp
bool     g_idle=false;
long     g_simMsc=0;
double   g_bid=0.0;
double   g_ask=0.0;
bool     g_playing=false;
bool     g_ff=false;
long     g_ffTarget=0;
int      g_speedIdx=5;
bool     g_pickMode=false;
long     g_pickPrevMsc=0;
bool     g_endOfData=false;
bool     g_realOk=true;
int      g_realMiss=0;
double   g_defSpread=10;
MqlTick  g_buf[];
int      g_bufN=0;
int      g_bufPos=0;
long     g_bufEndMsc=0;
MqlTick  g_batch[];
int      g_batchN=0;
ulong    g_lastTimerMs=0;
ulong    g_lastUiMs=0;
ulong    g_lastSaveMs=0;
ulong    g_lastMirrorMs=0;

//--- account
double   g_balance=0.0;
long     g_nextId=1;
long     g_selId=0;
SPos     g_pos[];

//--- UI settings (persisted)
double   g_riskPct=1.0;
double   g_manualLots=0.10;
bool     g_manualMode=false;
double   g_slPts=150;
double   g_rr=3.0;
double   g_customPct=30;
int      g_stepTfIdx=2;
int      g_setupIdx=0;
int      g_areaIdx=3;             // H1
int      g_biasIdx=0;
string   g_notes="";
bool     g_planActive=false;
bool     g_collapsed=false;
int      g_page=0;            // 0 MAIN, 1 ARRAYS, 2 SESSIONS, 3 PLAN, 4 REVIEW
bool     g_drawArrays=false;
string   g_msg="";
string   g_startStr="";
string   g_ffStr="";
int      g_arrTf[RP_NARR];     // legacy (v1.4-v1.6 confluence grid, no longer on the panel)

double            g_speeds[12]= {1,2,5,10,30,60,120,300,600,1800,3600,0};
#define RP_NTFNAMES 9
string            g_tfNames[RP_NTFNAMES]= {"M1","M5","M15","M30","H1","H4","D1","W1","MN"};   // same order as ICT_TF_*
long              g_ictEpoch=0;      // bumped on every replay reset / symbol switch (array cache key)
ENUM_TIMEFRAMES   g_stepTfs[6]= {PERIOD_M1,PERIOD_M5,PERIOD_M15,PERIOD_H1,PERIOD_H4,PERIOD_D1};
string            g_biasList[3]= {"Bull","Bear","Neutral"};
string            g_arrNames[RP_NARR]=
  {
   "OB","Breaker","MitigBlk","FVG","IFVG","BPR","LiqVoid","RejBlk",
   "PropBlk","OldHL","EQH/EQL","PDH/PDL","PWH/PWL","PMH/PML","NDOG/NWOG","PD/EQ"
  };
string   g_setupList[];

//--- v1.7: PLAN page. Bias direction + TF, and 6 groups of prioritized slots
#define PG_BIAS   0        // bias reasons (4)
#define PG_REACT  1        // reaction arrays (4)
#define PG_CONF   2        // confirmations (4)
#define PG_TARGET 3        // targets (4)
#define PG_STOP   4        // stops (3)
#define PG_PART   5        // planned partial closes (3)
#define PG_N      6
#define PG_MAXS   16      // v1.9: every group holds up to 16 items (stops: 3)
#define PG_MAXSTOP 3
int        g_bDir=-1;          // bias: 0 = Bull, 1 = Bear
int        g_bTf=-1;           // bias TF: index into g_tfNames (H1..MN)
int        g_bProb=-1;         // v1.9: bias probability 0 High, 1 Medium, 2 Low (spec 2.2 / 9.3)
SPlanSlot  g_ps[PG_N*PG_MAXS]; // slot s of group g = g_ps[g*PG_MAXS+s] (each slot has an "enabled" flag)
int        g_planTab=0;        // PLAN sub-tab: 0 BIAS, 1 ENTRY, 2 TARGET, 3 MANAGE
int        g_pgPage[PG_N];     // page of each PLAN group (16 items, 6 rows per page)
int        g_pkG=-1;           // open picker: group (-1 = no picker)
int        g_pkS=-1;           // open picker: slot
int        g_pkF=-1;           // open picker: field (PF_*)
int        g_pkPage=0;         // picker page (long lists)
//--- option lists (built in OnInit from the fixed lists + the "extra" inputs)
string     g_lBiasR[];
string     g_lConf[];
string     g_lPcR[];
string     g_lStopR[];
string     g_lSlMv[];
//--- v1.9: plan behaviour
bool       g_autoRun=true;       // InpAutoRun: clear-cut rules run automatically
bool       g_applyPlan=true;     // "Apply plan to selected" toggle (spec 9.10), ON by default
bool       g_manE[RP_NMODEL];    // the entry line of a model was dragged by hand
bool       g_manSL[RP_NMODEL];   // its SL line was dragged
bool       g_manTP[RP_NMODEL];   // its TP line was dragged
bool       g_cpPick=false;       // "CP here" was pressed (spec 7.4)
string     g_modelNote="";       // per-model R:R line of the MAIN page
//--- v1.7: reason strip (partial close / SL move) on the MAIN page
int        g_rsKind=0;           // 0 none, 1 partial close, 2 SL move
long       g_rsId=0;
int        g_rsIdx=-1;
string     g_rsInfo="";
//--- v1.7: REVIEW page
int        g_revSel=-1;          // index into g_closed (-1 = newest)
int        g_revPage=0;

//--- v1.8: stops per trading window (NY windows), reminders, news
long       g_stopDay=-1;          // NY day number the counters belong to
int        g_stopCnt[2]= {0,0};   // stops counted in NY window 1 / 2 (a target takes one away)
string     g_remKey="";           // active management reminder ("" = none)
string     g_remText="";
int        g_remAct=0;            // 0 info only, 1 close 25%, 2 close 50%, 3 close the trade, 4 close all
long       g_remPos=0;
double     g_remArg=0.0;
bool       g_remNew=false;        // a reminder was just raised: the MAIN page must be rebuilt
string     g_remDone="|";         // keys of reminders already shown
SNews      g_news[];
long       g_newsDay=-1;
string     g_newsSym="";
string     g_newsNote="";
bool       g_newsNew=false;       // the news list changed: the SESSIONS page must be rebuilt
int        g_remAct2=0;           // second Run button of the reminder (0 = none)
string     g_remLbl1="Run";
string     g_remLbl2="";
datetime   g_ruNext=0;            // next reminder check (sim time)
//--- v1.9: sharp candle recorder (spec 3.2)
bool       g_sharpPick=false;     // "Sharp candle: click chart" is armed
string     g_shTopTf="";          // TF of the recorded sharp candle
string     g_shTopTime="";
string     g_shTopOhlc="";
string     g_shTopOrigin="";      // origin block / swing the sharp candle left
double     g_shTopCover=0.0;      // coverage % within 1-5 candles of the same TF
int        g_shTopState=0;        // 1..3 = the three Cover 75% states, 0 = not recorded
string     g_shTopCross="";       // which TF produced the close beyond open / close
string     g_shTopEntry="";       // entry option (Normal / AGGR) when no close crossed
//--- v1.9: red news on the chart (spec 1.6) and London / New York naming (spec 1.2)
bool       g_newsOnChart=true;    // own switch, independent of the SESSIONS news list

//--- overlays: ICT array visibility matrix and sessions / killzones
#define RP_NSESS 14
bool       g_vis[ICT_KINDS][ICT_NTF];
SIctParams g_ictParams;
STzConfig  g_tz;
SSessDef   g_sess[RP_NSESS];
bool       g_sessOn[RP_NSESS];
bool       g_overlayDirty=true;
bool       g_showOld=false;      // show mitigated / invalidated arrays (dimmed)
int        g_maxPer=3;           // max active arrays shown per type/TF
double     g_scale=2.0;          // panel scale (runtime, A-/A+)
double     g_scaleEff=2.0;       // scale actually used (may be reduced to fit chart)
double     g_wscale=1.25;        // extra horizontal scale of the panel (W-/W+)
int        g_planDir=1;          // plan direction while confirming a trade (1 buy, -1 sell)
bool       g_planPending=false;  // plan is a pending order (entry line draggable)
bool       g_pendMode=false;     // BUY/SELL start a pending-order plan
bool       g_slAtr=false;        // default plan SL from ATR instead of SL points
bool       g_miniHi=false;       // higher-TF mini candles on the right of the chart
bool       g_miniLo=false;       // lower-TF mini candles on the right of the chart
int        g_miniN=1;            // one candle per side: the forming candle of each TF
bool       g_nyWinOn[2];         // NY time windows for the current day
long       g_lastMiniSim=-1;
ulong      g_deferStartMs=0;     // "Start here" pressed: run after the edit text is committed
ulong      g_deferGoMs=0;        // "Fast-fwd" pressed: same
int        g_lastChartH=0;
bool       g_planTpManual=false; // v1.4: plan TP was dragged by hand (stops following entry/SL)
string     g_histNote="";        // v1.4: ", HTF since <date>" from the last history load
double     g_resetBal=10000.0;   // v1.5: balance used by "Reset acct" (panel field, saved)
bool       g_resetOnRestart=false; // v1.5: "Restart here" / chart pick also resets the account
ulong      g_resetArmMs=0;       // v1.5: first "Reset acct" press, waiting for the confirm press until this tick
long       g_miniSig=0;          // v1.4: chart geometry signature for the right-edge mini candles
ulong      g_lastOverlayMs=0;
long       g_lastOverlaySim=0;

//+------------------------------------------------------------------+
string TfName(ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_M1:  return "M1";
      case PERIOD_M5:  return "M5";
      case PERIOD_M15: return "M15";
      case PERIOD_M30: return "M30";
      case PERIOD_H1:  return "H1";
      case PERIOD_H4:  return "H4";
      case PERIOD_D1:  return "D1";
      case PERIOD_W1:  return "W1";
      case PERIOD_MN1: return "MN";
      default:         break;
     }
   return "TF";
  }

int    SymDigits() { return (int)SymbolInfoInteger(g_src,SYMBOL_DIGITS); }
double SymPoint()
  {
   double p=SymbolInfoDouble(g_src,SYMBOL_POINT);
   if(p<=0.0)
      p=0.00001;
   return p;
  }
string Px(double p)        { return DoubleToString(p,SymDigits()); }
string Mn(double m)        { return DoubleToString(m,2); }
string D2(double v)        { return DoubleToString(v,2); }
datetime SimTime()         { return (datetime)(g_simMsc/1000); }
string TStr(datetime t)    { return TimeToString(t,TIME_DATE|TIME_MINUTES); }
string TStrS(datetime t)   { return TimeToString(t,TIME_DATE|TIME_SECONDS); }

string Sanitize(string s)
  {
   StringReplace(s,"|"," ");
   StringReplace(s,","," ");
   StringReplace(s,";"," ");
   StringReplace(s,"\n"," ");
   StringReplace(s,"\r"," ");
   StringReplace(s,"\"","'");
   return s;
  }

bool     g_msgErr=false;      // last panel message is an error (shown in orange)

void SetMsg(string m)
  {
   g_msg=m;
   g_msgErr=false;
   Print("[Replay] ",m);
  }

void SetErr(string m)
  {
   g_msg=m;
   g_msgErr=true;
   Print("[Replay] ERROR: ",m);
  }

int FileFlagsCommon()
  {
   return (InpUseCommonFolder ? FILE_COMMON : 0);
  }

bool IsBuyType(int type)
  {
   return (type==RP_BUY || type==RP_BUY_LIMIT || type==RP_BUY_STOP);
  }
bool IsPendingType(int type)
  {
   return (type>=RP_BUY_LIMIT);
  }
string TypeName(int type)
  {
   switch(type)
     {
      case RP_BUY:        return "BUY";
      case RP_SELL:       return "SELL";
      case RP_BUY_LIMIT:  return "BUY_LIMIT";
      case RP_SELL_LIMIT: return "SELL_LIMIT";
      case RP_BUY_STOP:   return "BUY_STOP";
      case RP_SELL_STOP:  return "SELL_STOP";
     }
   return "?";
  }

//--- timeframe rank for "highest timeframe" calculation
int TfRankByName(string n)
  {
   for(int i=0; i<RP_NTFNAMES; i++)
      if(g_tfNames[i]==n)
         return i;
   return -1;
  }

int FindPos(long id)
  {
   int n=ArraySize(g_pos);
   for(int i=0; i<n; i++)
      if(g_pos[i].id==id)
         return i;
   return -1;
  }

int CountOpen()
  {
   return ArraySize(g_pos);
  }
//+------------------------------------------------------------------+
