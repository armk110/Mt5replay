//+------------------------------------------------------------------+
//| RP_Rules.mqh - v1.9 trading rules                                 |
//|  1. stops per London / New York window (a target takes one away)  |
//|  2. the three entry models Normal / AGGR / V-AGGR: what-if levels |
//|     and results of the models that were not traded                |
//|  3. automatic execution (InpAutoRun) + reminders with Run buttons |
//|  4. Covering Candle rule (spec 7.3) and "CP here" (spec 7.4)       |
//|  5. news of the London / New York windows and red news on chart   |
//+------------------------------------------------------------------+
//--- prototypes
long   RuNYDay(datetime serverT);
int    RuNYMin(datetime serverT);
bool   RuWeekend(datetime serverT);
bool   RuFriday(datetime serverT);
int    RuParseMin(string s,int def);
bool   RuWinTimes(int w,datetime serverT,datetime &s1,datetime &s2);
int    RuWinAt(datetime t);
string RuWinName(int w);
void   RuRoll();
int    RuLimit();
bool   RuBlocked(int w);
string RuStopsText();
bool   RuTradeAllowed(string &msg);
string RuScnResult(int st);
double RuScnR(const SPos &p,double sl,double exitPx);
double RuScnRAt(const SPos &p,double entry,double sl,double exitPx);
double RuScnEntry(const SPos &p,int m);
void   RuInitPos(SPos &p,bool filledNow);
void   RuScnTick(int i);
void   RuScnFill(SPos &p);
void   RuOnClose(SPos &p,double px,string reason);
void   RuDrawPosLines(long cid,int i);
void   RuFindTarget1(SPos &p);
double RuFirstTargetPx(const SPos &p);
int    RuNextTargetProb();
bool   RuRemDone(string key);
void   RuRemMarkDone(string key);
void   RuRemClear();
void   RuResetAll();
void   RuRemSet(string key,string text,int act,string lbl1,int act2,string lbl2,long posId);
double RuPosRNow(int i);
void   RuRemFind();
bool   RuRemStillValid();
void   RuRemStep();
void   RuRemRun(int which);
void   RuCoverTick(int i);
bool   RuCoverBlockOk(bool buy,double cOp,double cCl,double pOp,double pCl);
bool   RuCoverCase2Ok(bool buy,double o,double h,double l,double c,double ccHi,double ccLo,double ccClose);
void   RuCPHere();
string RuImpName(int imp);
bool   RuCurrencyWanted(string cur);
void   RuNewsAdd(datetime t,string cur,int imp,string title);
void   RuNewsSort();
int    RuImpFromText(string s);
int    RuNewsFromCalendar(datetime from,datetime to);
int    RuNewsFromCsv(datetime from,datetime to);
void   RuNewsEnsure();
int    RuNewsInWindow(int w,string &lines[]);
int    RuNewsPanelLines(string &out[],int maxLines);
string RuNewsText(int w);
void   RuNewsDraw();

//--- NY helpers -----------------------------------------------------
long RuNYDay(datetime serverT)
  {
   return (long)TzServerToNY(g_tz,serverT)/86400;
  }

int RuNYMin(datetime serverT)
  {
   MqlDateTime dt;
   TimeToStruct(TzServerToNY(g_tz,serverT),dt);
   return dt.hour*60+dt.min;
  }

bool RuWeekend(datetime serverT)
  {
   MqlDateTime dt;
   TimeToStruct(TzServerToNY(g_tz,serverT),dt);
   return (dt.day_of_week==0 || dt.day_of_week==6);
  }

bool RuFriday(datetime serverT)
  {
   MqlDateTime dt;
   TimeToStruct(TzServerToNY(g_tz,serverT),dt);
   return (dt.day_of_week==5);
  }

int RuParseMin(string s,int def)
  {
   string p[];
   if(StringSplit(s,':',p)!=2)
      return def;
   return (int)StringToInteger(p[0])*60+(int)StringToInteger(p[1]);
  }

//--- server start / end of window w (0 = London, 1 = New York) on the NY day of serverT
bool RuWinTimes(int w,datetime serverT,datetime &s1,datetime &s2)
  {
   int sm=0,em=0;
   if(!SessParse(NYWinSpec(w),sm,em) || sm==em)
      return false;
   datetime nyNow=TzServerToNY(g_tz,serverT);
   datetime nyDay=(datetime)((long)nyNow-((long)nyNow%86400));
   SSessDef d;
   d.name="";
   d.startMin=sm;
   d.endMin=em;
   d.clr=clrWhite;
   d.style=SESS_BORDER;
   SessWindowServer(g_tz,d,nyDay,s1,s2);
   return true;
  }

//--- which window (0/1) holds server time t; -1 = none (also on weekend days)
int RuWinAt(datetime t)
  {
   if(RuWeekend(t))
      return -1;
   int m=RuNYMin(t);
   for(int w=0; w<2; w++)
     {
      int s=0,e=0;
      if(!SessParse(NYWinSpec(w),s,e) || s==e)
         continue;
      if(SessInWindow(m,s,e))
         return w;
     }
   return -1;
  }

//--- spec 1.2: the first window is London, the second is New York
string RuWinName(int w)
  {
   return (w==0 ? "London" : "New York");
  }

//--- 1. stops per window --------------------------------------------
datetime g_ruSeen=0;

void RuRoll()
  {
   datetime now=SimTime();
   if(g_ruSeen>0 && now+60<g_ruSeen)
      RuResetAll();             // the replay was moved back: forget the later stops and reminders
   g_ruSeen=now;
   long d=RuNYDay(now);
   if(g_stopDay!=d)
     {
      g_stopDay=d;
      g_stopCnt[0]=0;
      g_stopCnt[1]=0;
     }
  }

int RuLimit()
  {
   return (InpStopLimit<1 ? 1 : InpStopLimit);
  }

bool RuBlocked(int w)
  {
   if(w<0 || w>1)
      return false;
   RuRoll();
   return (g_stopCnt[w]>=RuLimit());
  }

string RuStopsText()
  {
   RuRoll();
   string s="Stops London "+IntegerToString(g_stopCnt[0])+"/"+IntegerToString(RuLimit())+
            "  New York "+IntegerToString(g_stopCnt[1])+"/"+IntegerToString(RuLimit());
   int w=RuWinAt(SimTime());
   if(w>=0)
      s+="  now "+RuWinName(w)+(RuBlocked(w) ? " BLOCKED" : " ok");
   else
      s+="  (outside the windows)";
   return s;
  }

//--- may a new trade be opened now? msg explains; false = refused
bool RuTradeAllowed(string &msg)
  {
   msg="";
   int w=RuWinAt(SimTime());
   if(w<0 || !RuBlocked(w))
      return true;
   msg=RuWinName(w)+" window ("+NYWinSpec(w)+") already has "+IntegerToString(g_stopCnt[w])+
       " stops - no new trade until the next window";
   return !InpStopLimitBlock;
  }

//--- 2. the three entry models ---------------------------------------
string RuScnResult(int st)
  {
   switch(st)
     {
      case 1: return "open";
      case 2: return "SL";
      case 3: return "TP";
      case 4: return "closed_with_trade";
      case 5: return "not_filled";
     }
   return "-";
  }

//--- R of a price move measured from the entry of the model itself (spec 6.2.2):
//--- its own stop distance is 1R
double RuScnRAt(const SPos &p,double entry,double sl,double exitPx)
  {
   if(entry<=0.0)
      entry=p.entry;
   double d=MathAbs(entry-sl);
   if(d<=0.0 || exitPx<=0.0)
      return 0.0;
   return (IsBuyType(p.type) ? exitPx-entry : entry-exitPx)/d;
  }

//--- R of a model on the entry of the trade
double RuScnR(const SPos &p,double sl,double exitPx)
  {
   return RuScnRAt(p,p.entry,sl,exitPx);
  }

//--- entry price recorded for model m (0 when the model has no level)
double RuScnEntry(const SPos &p,int m)
  {
   double en=(m==RP_M_NORMAL ? p.nEn : (m==RP_M_AGGR ? p.aEn : p.vEn));
   return (en>0.0 ? en : p.entry);
  }

//--- index of the model that was really traded (-1 = none)
int RuTradedModel(const SPos &p)
  {
   for(int m=0; m<RP_NMODEL; m++)
      if(p.scn==ModelName(m))
         return m;
   return -1;
  }

void RuScnStart(SPos &p,bool filled)
  {
   p.nSt=(p.nSL>0.0 ? (filled ? 1 : 5) : 0);
   p.aSt=(p.aSL>0.0 ? (filled ? 1 : 5) : 0);
   p.vSt=(p.vSL>0.0 ? (filled ? 1 : 5) : 0);
  }

//--- called from OpenOrder for the new position
void RuInitPos(SPos &p,bool filledNow)
  {
   bool buy=IsBuyType(p.type);
   p.nEn=g_modelEn[RP_M_NORMAL];
   p.nSL=g_modelSL[RP_M_NORMAL];
   p.nTP=g_modelTP[RP_M_NORMAL];
   p.aEn=g_modelEn[RP_M_AGGR];
   p.aSL=g_modelSL[RP_M_AGGR];
   p.aTP=g_modelTP[RP_M_AGGR];
   p.vEn=g_modelEn[RP_M_VAGGR];
   p.vSL=g_modelSL[RP_M_VAGGR];
   p.vTP=g_modelTP[RP_M_VAGGR];
   p.nExit=0.0;
   p.aExit=0.0;
   p.vExit=0.0;
   p.nTraded=(p.scn=="Normal");
   p.aTraded=(p.scn=="AGGR");
   p.vTraded=(p.scn=="V-AGGR");
   //--- a level on the wrong side of the model's own entry is dropped (what-if only, never traded)
   double nEn=(p.nEn>0.0 ? p.nEn : p.entry),aEn=(p.aEn>0.0 ? p.aEn : p.entry),vEn=(p.vEn>0.0 ? p.vEn : p.entry);
   if(p.nSL>0.0 && (buy ? p.nSL>=nEn : p.nSL<=nEn))
      p.nSL=0.0;
   if(p.aSL>0.0 && (buy ? p.aSL>=aEn : p.aSL<=aEn))
      p.aSL=0.0;
   if(p.vSL>0.0 && (buy ? p.vSL>=vEn : p.vSL<=vEn))
      p.vSL=0.0;
   if(p.nTP>0.0 && (buy ? p.nTP<=nEn : p.nTP>=nEn))
      p.nTP=0.0;
   if(p.aTP>0.0 && (buy ? p.aTP<=aEn : p.aTP>=aEn))
      p.aTP=0.0;
   if(p.vTP>0.0 && (buy ? p.vTP<=vEn : p.vTP>=vEn))
      p.vTP=0.0;
   RuScnStart(p,filledNow);
   RuRoll();
   int w=RuWinAt(SimTime());
   p.xWin=(w>=0 ? RuWinName(w) : "-");
   p.xStops=(w>=0 ? g_stopCnt[w] : 0);
   p.xNews=(w>=0 ? RuNewsText(w) : "-");
   p.worstPx=0.0;              // set with the first adverse tick (better entry point)
   p.worstT=SimTime();
   p.ccStage=0;
   p.ccHi=0.0;
   p.ccLo=0.0;
   p.ccClose=0.0;
   p.ccBar=0;
   p.ccDir=0;
   p.r1Sec=0;
   RuFindTarget1(p);
  }

//--- every tick: what-if SL/TP of the two models that were not traded (balance untouched)
void RuScnTick(int i)
  {
   if(IsPendingType(g_pos[i].type))
      return;
   bool buy=(g_pos[i].type==RP_BUY);
   double px=(buy ? g_bid : g_ask);
   int traded=RuTradedModel(g_pos[i]);
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(m==traded)
         continue;
      int st=(m==RP_M_NORMAL ? g_pos[i].nSt : (m==RP_M_AGGR ? g_pos[i].aSt : g_pos[i].vSt));
      if(st!=1)
         continue;
      double sl=(m==RP_M_NORMAL ? g_pos[i].nSL : (m==RP_M_AGGR ? g_pos[i].aSL : g_pos[i].vSL));
      double tp=(m==RP_M_NORMAL ? g_pos[i].nTP : (m==RP_M_AGGR ? g_pos[i].aTP : g_pos[i].vTP));
      int ns=0;
      if(sl>0.0 && ((buy && g_bid<=sl) || (!buy && g_ask>=sl)))
         ns=2;
      else if(tp>0.0 && ((buy && g_bid>=tp) || (!buy && g_ask<=tp)))
         ns=3;
      if(ns==0)
         continue;
      if(m==RP_M_NORMAL)
        {
         g_pos[i].nSt=ns;
         g_pos[i].nExit=px;
        }
      else if(m==RP_M_AGGR)
        {
         g_pos[i].aSt=ns;
         g_pos[i].aExit=px;
        }
      else
        {
         g_pos[i].vSt=ns;
         g_pos[i].vExit=px;
        }
      EventWrite(g_pos[i].id,ModelName(m)+"_stop_"+(ns==2 ? "sl" : "tp"),"",Px(px),g_pos[i].lots,px,0.0,
                 "what-if level of the "+ModelName(m)+" model, balance not affected");
     }
  }

void RuScnFill(SPos &p)
  {
   if(p.nSt==5)
      p.nSt=1;
   if(p.aSt==5)
      p.aSt=1;
   if(p.vSt==5)
      p.vSt=1;
  }

//--- called when a position is fully closed (before the journal row is written)
void RuOnClose(SPos &p,double px,string reason)
  {
   int traded=RuTradedModel(p);
   //--- the traded model takes the real result; the other two closed together with the trade
   for(int m=0; m<RP_NMODEL; m++)
     {
      int st=(m==RP_M_NORMAL ? p.nSt : (m==RP_M_AGGR ? p.aSt : p.vSt));
      bool tradedM=(m==traded);
      if(m==RP_M_NORMAL)
        {
         if(tradedM)
           {
            p.nSt=(reason=="TP" ? 3 : (reason=="SL" ? 2 : 4));
            p.nExit=px;
           }
         else if(st==1)
           {
            p.nSt=4;
            p.nExit=px;
           }
        }
      else if(m==RP_M_AGGR)
        {
         if(tradedM)
           {
            p.aSt=(reason=="TP" ? 3 : (reason=="SL" ? 2 : 4));
            p.aExit=px;
           }
         else if(st==1)
           {
            p.aSt=4;
            p.aExit=px;
           }
        }
      else
        {
         if(tradedM)
           {
            p.vSt=(reason=="TP" ? 3 : (reason=="SL" ? 2 : 4));
            p.vExit=px;
           }
         else if(st==1)
           {
            p.vSt=4;
            p.vExit=px;
           }
        }
     }
   //--- stop counter of the window: the one holding the close, else the window of the entry (same NY day)
   datetime t=SimTime();
   int w=RuWinAt(t);
   if(w<0 && p.filled>0 && RuNYDay(p.filled)==RuNYDay(t))
      w=RuWinAt(p.filled);
   if(w<0)
      return;
   RuRoll();
   if(reason=="SL" && p.realized<0.0)
     {
      g_stopCnt[w]++;
      SetErr("Stop counted in "+RuWinName(w)+": "+IntegerToString(g_stopCnt[w])+"/"+IntegerToString(RuLimit()));
     }
   else if(reason=="TP" && p.realized>0.0 && g_stopCnt[w]>0)
      g_stopCnt[w]--;
  }

//--- dotted what-if lines of the models that were not traded (display only)
void RuDrawPosLines(long cid,int i)
  {
   string id=IntegerToString(g_pos[i].id);
   int traded=RuTradedModel(g_pos[i]);
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(m==traded || !g_modelOn[m])
         continue;
      int st=(m==RP_M_NORMAL ? g_pos[i].nSt : (m==RP_M_AGGR ? g_pos[i].aSt : g_pos[i].vSt));
      double sl=(m==RP_M_NORMAL ? g_pos[i].nSL : (m==RP_M_AGGR ? g_pos[i].aSL : g_pos[i].vSL));
      double tp=(m==RP_M_NORMAL ? g_pos[i].nTP : (m==RP_M_AGGR ? g_pos[i].aTP : g_pos[i].vTP));
      if(st!=1 && st!=5)
         continue;
      string tag="#"+id+" "+ModelTag(m);
      if(sl>0.0)
         DrawHLine(cid,"RP_L_"+PSfxL(m)+"S_"+id,sl,ModelColor(m),STYLE_DOT,1,false,tag+" SL (what-if)");
      if(tp>0.0)
         DrawHLine(cid,"RP_L_"+PSfxL(m)+"T_"+id,tp,ModelColor(m),STYLE_DOT,1,false,tag+" TP (what-if)");
     }
  }

//--- first target: the plan target (array + TF) nearest to the entry price, beyond the entry
int RuKindOfArr(int a)
  {
   switch(a)
     {
      case AN_OB:   return ICT_OB;
      case AN_BRK:  return ICT_BREAKER;
      case AN_FVG:  return ICT_FVG;
      case AN_IFVG: return ICT_IFVG;
      case AN_BPR:  return ICT_BPR;
      case AN_EQ:   return ICT_EQ;
      case AN_PDH:  return ICT_PDHL;
      case AN_PWH:  return ICT_PWHL;
      case AN_PMH:  return ICT_PMHL;
      case AN_OG:   return ICT_OG;
      case AN_PDEQ: return ICT_PDZ;
     }
   return -1;
  }

void RuFindTarget1(SPos &p)
  {
   p.tgt1=0.0;
   p.tgt1Txt="";
   bool buy=IsBuyType(p.type);
   double best=DBL_MAX;
   for(int s=0; s<PlanMaxSlots(PG_TARGET); s++)
     {
      if(!PlanSlotOn(PG_TARGET,s))
         continue;
      int i=PIdx(PG_TARGET,s);
      if(g_ps[i].t<0 || g_ps[i].t>=ICT_NTF)
         continue;
      int kind=RuKindOfArr(g_ps[i].a);
      if(kind<0 || !IctCellValid(kind,g_ps[i].t))
         continue;
      bool want[ICT_KINDS];
      for(int k=0; k<ICT_KINDS; k++)
         want[k]=(k==kind);
      MqlRates r[];
      int n=GetReplayRates(IctTf(g_ps[i].t),BarsForTf(g_ps[i].t),r);
      if(n<10)
         continue;
      SIctArray arr[];
      IctDetectAll(r,n,g_ps[i].t,want,g_ictParams,arr);
      int na=ArraySize(arr);
      for(int q=0; q<na; q++)
        {
         if(arr[q].kind!=kind || arr[q].state==ICT_INVALID || arr[q].tEnd>0)
            continue;
         double px=(kind==ICT_PDZ ? arr[q].eq : (buy ? arr[q].lo : arr[q].hi));
         double d=(buy ? px-p.entry : p.entry-px);
         if(d<=0.0 || d>=best)
            continue;
         best=d;
         p.tgt1=NormalizeDouble(px,SymDigits());
         p.tgt1Txt=IctLabel(arr[q]);
        }
     }
  }

double RuFirstTargetPx(const SPos &p)
  {
   return p.tgt1;
  }

int RuNextTargetProb()
  {
   return PlanNextTargetProb();
  }

//--- nearest detected array to a price (for the REVIEW "better entry" line)
string RuNearestArray(double price)
  {
   if(price<=0.0)
      return "-";
   double best=DBL_MAX;
   string lbl="";
   for(int t=0; t<ICT_NTF; t++)
     {
      if(!AnyVisInTf(t))
         continue;
      IctCacheUpdate(t);
      int n=ArraySize(g_ictCache[t].items);
      for(int i=0; i<n; i++)
        {
         if(g_ictCache[t].items[i].state==ICT_INVALID)
            continue;
         double d=IctDistance(g_ictCache[t].items[i],price);
         if(d<best)
           {
            best=d;
            lbl=IctLabel(g_ictCache[t].items[i]);
           }
        }
     }
   if(lbl=="")
      return "-";
   return lbl+" ("+DoubleToString(best/SymPoint(),0)+" pt)";
  }

//--- 3. reminders and automatic execution -----------------------------
bool RuRemDone(string key)
  {
   return (StringFind(g_remDone,"|"+key+"|")>=0);
  }

void RuRemMarkDone(string key)
  {
   if(RuRemDone(key))
      return;
   if(StringLen(g_remDone)>2500)
      g_remDone=StringSubstr(g_remDone,1200);   // keep the newest keys
   if(StringGetCharacter(g_remDone,0)!='|')
      g_remDone="|"+g_remDone;
   g_remDone+=key+"|";
  }

void RuRemClear()
  {
   g_remKey="";
   g_remText="";
   g_remAct=0;
   g_remAct2=0;
   g_remPos=0;
   g_remArg=0.0;
   g_remLbl1="Run";
   g_remLbl2="";
   g_remNew=true;
   g_ruNextMsc=-1;
  }

void RuResetAll()
  {
   g_remDone="|";
   g_stopDay=-1;
   g_stopCnt[0]=0;
   g_stopCnt[1]=0;
   RuRemClear();
   g_newsDay=-1;
   g_cpPick=false;
  }

void RuRemSet(string key,string text,int act,string lbl1,int act2,string lbl2,long posId)
  {
   if(g_ff && InpAutoRun)
     {
      //--- fast-forward: the automatic rules keep working, the reminders are not stacked
      RuRemMarkDone(key);
      return;
     }
   if(!InpReminders)
     {
      //--- reminders off: the note is only written to the panel / the log
      RuRemMarkDone(key);
      SetMsg("Note: "+text);
      return;
     }
   g_remKey=key;
   g_remText=text;
   g_remAct=act;
   g_remAct2=act2;
   g_remLbl1=lbl1;
   g_remLbl2=lbl2;
   g_remPos=posId;
   g_remNew=true;
   SetMsg("Reminder: "+text);
  }

//--- R of the open position i at the current price (favourable move / initial SL distance)
double RuPosRNow(int i)
  {
   bool buy=(g_pos[i].type==RP_BUY);
   return PosR(i,(buy ? g_bid-g_pos[i].entry : g_pos[i].entry-g_ask));
  }

//--- automatic actions: a clear-cut rule runs by itself when InpAutoRun is on
bool RuAuto(string msg)
  {
   if(!g_autoRun)
      return false;
   SetMsg("Auto: "+msg);
   return true;
  }

//--- 50% of the selected position + stop to breakeven (Covering Candle / CP)
void RuHalfAndBE(long id,string why)
  {
   int i=FindPos(id);
   if(i<0)
      return;
   g_selId=id;
   ClosePct(50);
   i=FindPos(id);
   if(i>=0)
      BreakEven();
   SetMsg("Auto: "+why+" -> 50% closed, SL to breakeven");
  }

//--- is the move "sharp" with a specific lower-TF array (spec 7.2)?
//--- sharp = 1R reached within 45 minutes of the fill; array = an enabled target
//--- or reaction array on M5..M15 beyond the entry
bool RuAggrSharp(int i)
  {
   if(g_pos[i].r1Sec>0 && g_pos[i].r1Sec<=45*60)
      return true;
   bool buy=(g_pos[i].type==RP_BUY);
   for(int g=PG_REACT; g<=PG_TARGET; g+=PG_TARGET-PG_REACT)
     {
      for(int s=0; s<PlanMaxSlots(g); s++)
        {
         if(!PlanSlotOn(g,s))
            continue;
         int t=g_ps[PIdx(g,s)].t;
         if(t!=ICT_TF_M5 && t!=ICT_TF_M15)
            continue;
         return true;
        }
     }
   return false;
  }

//--- 4. Covering Candle (spec 7.3) ------------------------------------
bool RuCoverEnabled(int i)
  {
   if(PlanBiasHigh())                       // bias probability High: no covering candle
      return false;
   int tp=RuNextTargetProb();
   if(tp==0)                                // next target High
      return false;
   if(RuPosRNow(i)<2.0)
      return false;
   return true;
  }

//--- spec 7.3.3: the new M5 candle closes against the trade, at or beyond the open of the
//--- previous candle, and the previous candle was in the trade direction (it becomes a block
//--- against the trade)
bool RuCoverBlockOk(bool buy,double cOp,double cCl,double pOp,double pCl)
  {
   bool against=(buy ? (cCl<cOp) : (cCl>cOp));
   bool prevSame=(buy ? (pCl>pOp) : (pCl<pOp));
   bool beyond=(buy ? (cCl<=pOp) : (cCl>=pOp));
   return (against && prevSame && beyond);
  }

//--- spec 7.3.4 case 2: a later M5 candle closes against the trade, crosses the extreme of
//--- the covering candle, closes beyond its close, is not a doji and its body is at least as
//--- large as its largest wick
bool RuCoverCase2Ok(bool buy,double o,double h,double l,double c,double ccHi,double ccLo,double ccClose)
  {
   double body=MathAbs(c-o);
   double upW=h-MathMax(o,c);
   double dnW=MathMin(o,c)-l;
   double wick=MathMax(upW,dnW);
   if(!(h>l))
      return false;                                  // doji
   if(body<wick-1e-12)
      return false;                                  // body smaller than the largest wick
   if(buy)
      return (c<o && l<ccLo && c<ccClose);
   return (c>o && h>ccHi && c>ccClose);
  }

void RuCoverTick(int i)
  {
   if(i<0 || i>=ArraySize(g_pos))
      return;
   if(IsPendingType(g_pos[i].type) || g_pos[i].ccStage>=2)
      return;
   if(!RuCoverEnabled(i))
      return;
   bool buy=(g_pos[i].type==RP_BUY);
   double px=(buy ? g_bid : g_ask);
   double band=MathMax(SymPoint()*2.0,MathAbs(g_pos[i].entry-g_pos[i].initSL)*0.15);
   bool nearTgt=(g_pos[i].tgt1>0.0 && MathAbs(g_pos[i].tgt1-px)<MathAbs(px-g_pos[i].entry));
   if(!nearTgt && MathAbs(px-g_pos[i].entry)>band)
      return;                                // the entry array has not been touched yet
   MqlRates r[];
   int n=GetReplayRates(PERIOD_M5,8,r);
   if(n<3)
      return;
   int last=n-2;                              // the last closed M5 candle
   if(g_pos[i].ccStage==0)
     {
      if(last<1)
         return;
      if(r[last].time<g_pos[i].filled)
         return;                            // only a candle formed after the entry counts
      if(!RuCoverBlockOk(buy,r[last].open,r[last].close,r[last-1].open,r[last-1].close))
         return;
      g_pos[i].ccStage=1;
      g_pos[i].ccHi=r[last].high;
      g_pos[i].ccLo=r[last].low;
      g_pos[i].ccClose=r[last].close;
      g_pos[i].ccBar=r[last].time;
      g_pos[i].ccDir=(r[last].close>=r[last].open ? 1 : -1);
      EventWrite(g_pos[i].id,"cover_candle","",TStrS(g_pos[i].ccBar),g_pos[i].lots,g_pos[i].ccClose,0.0,
                 "covering candle "+Px(g_pos[i].ccLo)+"-"+Px(g_pos[i].ccHi));
      SetMsg("Covering Candle #"+IntegerToString(g_pos[i].id)+" at "+TStr(g_pos[i].ccBar)+" ("+
             Px(g_pos[i].ccLo)+"-"+Px(g_pos[i].ccHi)+") - waiting for hunt or a same-direction candle");
      return;
     }
   //--- stage 1: one of the two cases must happen
   bool hunt=(buy ? (g_bid>g_pos[i].ccHi) : (g_ask<g_pos[i].ccLo));
   bool same=false;
   if(r[last].time>g_pos[i].ccBar)
      same=RuCoverCase2Ok(buy,r[last].open,r[last].high,r[last].low,r[last].close,
                          g_pos[i].ccHi,g_pos[i].ccLo,g_pos[i].ccClose);
   if(!hunt && !same)
      return;
   g_pos[i].ccStage=2;
   EventWrite(g_pos[i].id,"cover_done","",(hunt ? "hunted" : "same-direction candle"),g_pos[i].lots,px,0.0,"");
   if(RuAuto("Covering Candle "+(hunt ? "hunted" : "same-direction candle")+" #"+IntegerToString(g_pos[i].id)))
     {
      RuHalfAndBE(g_pos[i].id,"Covering Candle");
      return;
     }
   RuRemSet("CC|"+IntegerToString(g_pos[i].id),"[Covering Candle] "+(hunt ? "hunted" : "same-direction candle")+
            " on #"+IntegerToString(g_pos[i].id)+": close 50% and move the stop to breakeven",6,"Close 50% + BE",0,"",g_pos[i].id);
  }

//--- "CP here" (spec 7.4): the user says a small CP formed near the target
void RuCPHere()
  {
   int i=FindPos(g_selId);
   if(i<0)
     {
      SetMsg("Select a position first");
      return;
     }
   g_cpPick=true;
   int tp=RuNextTargetProb();
   string t="[CP near target] #"+IntegerToString(g_pos[i].id)+" next target probability "+
            (tp>=0 ? g_lProb[tp] : "unknown");
   if(tp==0)
      RuRemSet("CP|"+IntegerToString(g_pos[i].id),t+": keep the trade and move the stop to breakeven",5,"Move SL to BE",0,"",g_pos[i].id);
   else
      RuRemSet("CP|"+IntegerToString(g_pos[i].id),t+": close 50%",2,"Close 50%",0,"",g_pos[i].id);
  }

//--- find the next reminder / automatic action (state based, so it also works after a fast-forward)
void RuRemFind()
  {
   datetime now=SimTime();
   if(RuWeekend(now))
      return;
   long day=RuNYDay(now);
   int nm=RuNYMin(now);
   string sd=IntegerToString(day);
   int n=ArraySize(g_pos);
   int nOpen=0;
   for(int i=0; i<n; i++)
      if(g_pos[i].sym==g_src && !IsPendingType(g_pos[i].type))
         nOpen++;
   if(nOpen==0)
      return;
   //--- Friday: close before the weekend (auto with InpAutoRun)
   if(RuFriday(now) && nm>=RuParseMin(InpWeekEndNY,15*60+30) && !RuRemDone("WK|"+sd))
     {
      RuRemMarkDone("WK|"+sd);
      if(RuAuto("Friday "+InpWeekEndNY+" NY: close all trades before the weekend"))
        {
         CloseAll();
         return;
        }
      RuRemSet("WK|"+sd,"Friday "+InpWeekEndNY+" NY: close the open trades before the weekend unless the setup is very good",4,"Close ALL",0,"",0);
      return;
     }
   bool biasHigh=PlanBiasHigh();
   int tgtProb=RuNextTargetProb();
   for(int i=0; i<n; i++)
     {
      if(g_pos[i].sym!=g_src || IsPendingType(g_pos[i].type))
         continue;
      string ids=IntegerToString(g_pos[i].id);
      string head="#"+ids+" "+(g_pos[i].type==RP_BUY ? "BUY" : "SELL")+(g_pos[i].scn!="" ? " "+g_pos[i].scn : "");
      double rNow=RuPosRNow(i);
      string rTxt=(rNow>=0.0 ? "+" : "")+D2(rNow)+"R";
      bool sameDay=(RuNYDay(g_pos[i].filled)==day);
      //--- 14:00 NY: first target reached? (nearest plan target to the entry, else the TP line)
      datetime chkT=TzNYToServer(g_tz,(datetime)((long)day*86400+(long)RuParseMin(InpCheckNY,14*60)*60));
      if(nm>=RuParseMin(InpCheckNY,14*60) && g_pos[i].filled<chkT && !RuRemDone("C14|"+ids+"|"+sd))
        {
         double tg=g_pos[i].tgt1;
         string tgName=g_pos[i].tgt1Txt;
         if(tg<=0.0)
           {
            tg=(g_pos[i].tp>0.0 ? g_pos[i].tp : g_pos[i].initTP);
            tgName="TP line";
           }
         bool reached=false;
         if(tg>0.0)
           {
            double need=MathAbs(tg-g_pos[i].entry);
            reached=(g_pos[i].mfe>=need-SymPoint()*0.5);
           }
         RuRemMarkDone("C14|"+ids+"|"+sd);
         string t14=InpCheckNY+" NY check "+head+" ("+rTxt+"): ";
         if(tg>0.0 && reached)
           {
            if(RuAuto(t14+"first target "+tgName+" @ "+Px(tg)+" reached - close the rest of #"+ids))
              {
               CloseWhole(i,"first_target_"+InpCheckNY);
               return;
              }
            RuRemSet("C14|"+ids+"|"+sd,t14+"first target "+tgName+" @ "+Px(tg)+" reached - close the rest",3,"Close trade",0,"",g_pos[i].id);
           }
         else if(tg<=0.0)
            RuRemSet("C14|"+ids+"|"+sd,t14+"no first target known - decide by hand",0,"",0,"",g_pos[i].id);
         else
            RuRemSet("C14|"+ids+"|"+sd,t14+"first target "+tgName+" @ "+Px(tg)+" not reached - the trade stays for tomorrow",0,"",0,"",g_pos[i].id);
         return;
        }
      //--- end of a window, target not reached
      if(sameDay)
        {
         for(int w=0; w<2; w++)
           {
            datetime s1,s2;
            if(!RuWinTimes(w,now,s1,s2))
               continue;
            string key="WE|"+ids+"|"+sd+"|"+IntegerToString(w);
            if(now<s2 || g_pos[i].filled>s2 || RuRemDone(key))
               continue;
            if(now>s2+4*3600)
               continue;           // too old to matter
            string tw=RuWinName(w)+" window ended, "+head+" at "+rTxt+": ";
            if(rNow>=1.0)
              {
               RuRemMarkDone(key);
               if(RuAuto(tw+"R>=1 -> close 50% of #"+ids))
                 {
                  g_selId=g_pos[i].id;
                  ClosePct(50);
                  return;
                 }
               RuRemSet(key,tw+"close 50%",2,"Close 50%",0,"",g_pos[i].id);
              }
            else
              {
               //--- R<1: the structure is the user's call (spec 7.1, open item 11.4)
               if(!RuRemDone(key))
                  RuRemSet(key,tw+"R<1: reversal structure formed = 50%, otherwise 25%",2,"50% (structure)",1,"25%",g_pos[i].id);
              }
            return;
           }
        }
      //--- a trade from an earlier day
      if(!sameDay)
        {
         int s1m=0,e1m=0;
         if(SessParse(NYWinSpec(0),s1m,e1m) && nm>=s1m && !RuRemDone("CO|"+ids+"|"+sd))
           {
            RuRemSet("CO|"+ids+"|"+sd,head+" is from an earlier day ("+rTxt+"): opposite bias + good entry = close it first; same bias = target at the best R:R / first HTF array",0,"",0,"",g_pos[i].id);
            return;
           }
         if(MinRR()>0.0 && rNow>=MinRR() && !RuRemDone("R3|"+ids))
           {
            RuRemMarkDone("R3|"+ids);
            if(RuAuto(head+" reached "+rTxt+" (R:R "+D2(MinRR())+") - close the old trade"))
              {
               CloseWhole(i,"rr_limit");
               return;
              }
            RuRemSet("R3|"+ids,head+" reached "+rTxt+" (min R:R "+D2(MinRR())+"): close the old trade",3,"Close trade",0,"",g_pos[i].id);
            return;
           }
        }
      //--- case 2 of spec 7.1.1: bias non-High and next target High, at the first array and R>=2
      if(!biasHigh && tgtProb==0 && g_pos[i].lots>=g_pos[i].initLots-1e-9)
        {
         bool atArray=(g_pos[i].tgt1>0.0 && g_pos[i].mfe>=MathAbs(g_pos[i].tgt1-g_pos[i].entry)-SymPoint());
         if(atArray && rNow>=2.0 && !RuRemDone("BT|"+ids))
           {
            RuRemSet("BT|"+ids,head+" reached the first target and "+rTxt+": bias is not High, next target is High - close 50%",2,"Close 50%",0,"",g_pos[i].id);
            return;
           }
        }
      //--- spec 7.1.1 case 1: bias High AND the final target High -> hold to the final target
      if(biasHigh && tgtProb==0)
         continue;
      //--- AGGR model: 50% at 2R (sharp move + lower-TF array) or 1R (slow move)
      if(g_pos[i].scn=="AGGR" && g_pos[i].lots>=g_pos[i].initLots-1e-9)
        {
         bool sharp=RuAggrSharp(i);
         if(sharp && rNow>=2.0 && !RuRemDone("A2|"+ids))
           {
            RuRemMarkDone("A2|"+ids);
            if(RuAuto(head+" AGGR at "+rTxt+" (sharp move + M5-M15 array) - close 50%"))
              {
               g_selId=g_pos[i].id;
               ClosePct(50);
               return;
              }
            RuRemSet("A2|"+ids,head+" AGGR at "+rTxt+": sharp move with a low-TF array = close 50%",2,"Close 50%",0,"",g_pos[i].id);
            return;
           }
         if(!sharp && rNow>=1.0 && !RuRemDone("A1|"+ids))
           {
            RuRemMarkDone("A1|"+ids);
            if(RuAuto(head+" AGGR at "+rTxt+" (slow move / no low-TF array) - close 50%"))
              {
               g_selId=g_pos[i].id;
               ClosePct(50);
               return;
              }
            RuRemSet("A1|"+ids,head+" AGGR at "+rTxt+": slow move / no low-TF array = close 50%",2,"Close 50%",0,"",g_pos[i].id);
            return;
           }
        }
     }
  }

//--- the active reminder is no longer valid (its trade is gone)
bool RuRemStillValid()
  {
   if(g_remKey=="")
      return false;
   if(g_remPos==0)
      return (ArraySize(g_pos)>0 || g_remAct!=4);
   return (FindPos(g_remPos)>=0);
  }

void RuRemStep()
  {
   if(g_pickMode || g_idle)
      return;
   RuRoll();
   if(g_remKey!="" && !RuRemStillValid())
     {
      RuRemMarkDone(g_remKey);
      RuRemClear();
     }
   if(g_remKey!="")
      return;
   if(g_simMsc==g_ruNextMsc)
      return;
   g_ruNextMsc=g_simMsc;
   RuRemFind();
  }

//--- Run button (which = 1 or 2) or dismiss (which = 0)
void RuRemRun(int which)
  {
   if(g_remKey=="")
      return;
   string key=g_remKey;
   int act=(which==2 ? g_remAct2 : (which==1 ? g_remAct : 0));
   long pid=g_remPos;
   if(which>0)
     {
      if(act==4)
         CloseAll();
      else if(act==6)
         RuHalfAndBE(pid,"Covering Candle");
      else if(pid>0 && FindPos(pid)>=0)
        {
         g_selId=pid;
         if(act==1)
            ClosePct(25);
         else if(act==2)
            ClosePct(50);
         else if(act==3)
            CloseWhole(FindPos(pid),"reminder");
         else if(act==5)
           {
            int i=FindPos(pid);
            if(i>=0)
               ModifyLevel(i,0,g_pos[i].entry,"breakeven");
           }
        }
     }
   RuRemMarkDone(key);
   RuRemClear();
  }

//+------------------------------------------------------------------+
//| 5. news of the current NY day                                     |
//| Source 1: MT5 economic calendar (needs broker calendar data).      |
//| Source 2: MT5Replay\news.csv  ->  time,currency,importance,title   |
//|   time = server time YYYY.MM.DD HH:MM, importance = 1..3 or        |
//|   yellow/orange/red. Only the schedule is shown, never the result. |
//+------------------------------------------------------------------+
string RuImpName(int imp)
  {
   return (imp>=3 ? "RED" : (imp==2 ? "ORANGE" : "YELLOW"));
  }

bool RuCurrencyWanted(string cur)
  {
   string b=SymbolInfoString(g_src,SYMBOL_CURRENCY_BASE);
   string q=SymbolInfoString(g_src,SYMBOL_CURRENCY_PROFIT);
   if(cur==b || cur==q)
      return true;
   //--- gold and the like: the USD side decides
   return (cur=="USD");
  }

void RuNewsAdd(datetime t,string cur,int imp,string title)
  {
   int n=ArraySize(g_news);
   ArrayResize(g_news,n+1);
   g_news[n].t=t;
   g_news[n].cur=cur;
   g_news[n].imp=imp;
   g_news[n].title=Sanitize(title);
  }

void RuNewsSort()
  {
   int n=ArraySize(g_news);
   for(int i=1; i<n; i++)
     {
      SNews x=g_news[i];
      int j=i-1;
      while(j>=0 && g_news[j].t>x.t)
        {
         g_news[j+1]=g_news[j];
         j--;
        }
      g_news[j+1]=x;
     }
  }

int RuImpFromText(string s)
  {
   StringToUpper(s);
   StringTrimLeft(s);
   StringTrimRight(s);
   if(s=="3" || s=="RED" || s=="HIGH")
      return 3;
   if(s=="2" || s=="ORANGE" || s=="MEDIUM" || s=="MODERATE")
      return 2;
   if(s=="1" || s=="YELLOW" || s=="LOW")
      return 1;
   return 0;
  }

int RuNewsFromCalendar(datetime from,datetime to)
  {
   MqlCalendarValue v[];
   ResetLastError();
   int n=CalendarValueHistory(v,from,to);
   if(n<=0)
      return 0;
   int added=0;
   for(int i=0; i<n; i++)
     {
      MqlCalendarEvent ev;
      if(!CalendarEventById(v[i].event_id,ev))
         continue;
      int imp=(int)ev.importance;
      if(imp<InpNewsLevel || imp<1)
         continue;
      MqlCalendarCountry c;
      if(!CalendarCountryById(ev.country_id,c))
         continue;
      if(!RuCurrencyWanted(c.currency))
         continue;
      RuNewsAdd(v[i].time,c.currency,imp,ev.name);
      added++;
     }
   return added;
  }

int RuNewsFromCsv(datetime from,datetime to)
  {
   int h=FileOpen(RP_FOLDER+"news.csv",FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return -1;
   int added=0;
   while(!FileIsEnding(h))
     {
      string line=FileReadString(h);
      string f[];
      if(StringSplit(line,',',f)<4)
         continue;
      datetime t;
      string err;
      if(!ParseUserTime(f[0],t,err))
         continue;            // header or bad row
      if(t<from || t>=to)
         continue;
      int imp=RuImpFromText(f[2]);
      string cur=f[1];
      StringToUpper(cur);
      StringTrimLeft(cur);
      StringTrimRight(cur);
      if(imp<InpNewsLevel || imp<1 || !RuCurrencyWanted(cur))
         continue;
      string title=f[3];
      for(int k=4; k<ArraySize(f); k++)
         title+=" "+f[k];
      RuNewsAdd(t,cur,imp,title);
      added++;
     }
   FileClose(h);
   return added;
  }

//--- reload the list when the NY day or the symbol changed
void RuNewsEnsure()
  {
   long day=RuNYDay(SimTime());
   if(day==g_newsDay && g_newsSym==g_src)
      return;
   g_newsDay=day;
   g_newsSym=g_src;
   ArrayResize(g_news,0);
   g_newsNote="";
   datetime nyDay=(datetime)(day*86400);
   datetime from=TzNYToServer(g_tz,nyDay);
   datetime to=TzNYToServer(g_tz,(datetime)((long)nyDay+86400));
   int n=RuNewsFromCalendar(from,to);
   string src="MT5 calendar";
   if(n<=0)
     {
      int c=(InpNewsCsv ? RuNewsFromCsv(from,to) : -1);
      if(c>0)
        {
         n=c;
         src="news.csv";
        }
      else if(c==0)
         src="news.csv";
      else
         src="no source";
     }
   RuNewsSort();
   if(n<=0)
      g_newsNote=(src=="no source" ? "No news data (MT5 calendar empty, no news.csv)" : "No news matches the level for this day ("+src+")");
   else
      g_newsNote=IntegerToString(n)+" news today ("+src+")";
   g_newsNew=true;
  }

//--- news inside window w (0 London, 1 New York) of the current day, one line each
int RuNewsInWindow(int w,string &lines[])
  {
   ArrayResize(lines,0);
   RuNewsEnsure();
   datetime s1,s2;
   if(!RuWinTimes(w,SimTime(),s1,s2))
      return 0;
   int n=ArraySize(g_news);
   int k=0;
   for(int i=0; i<n; i++)
     {
      if(g_news[i].t<s1 || g_news[i].t>=s2)
         continue;
      ArrayResize(lines,k+1);
      lines[k]=TimeToString(TzServerToNY(g_tz,g_news[i].t),TIME_MINUTES)+" "+g_news[i].cur+" "+RuImpName(g_news[i].imp)+"  "+g_news[i].title;
      k++;
     }
   return k;
  }

//--- panel lines: a header per window, then its news (max maxLines in total)
int RuNewsPanelLines(string &out[],int maxLines)
  {
   ArrayResize(out,0);
   int k=0;
   int more=0;
   for(int w=0; w<2; w++)
     {
      if(!g_nyWinOn[w])
         continue;              // news appear when the window is switched ON
      string l[];
      int n=RuNewsInWindow(w,l);
      string head=RuWinName(w)+" window "+NYWinSpec(w)+": "+(n==0 ? "no news" : IntegerToString(n)+" news");
      if(k<maxLines)
        {
         ArrayResize(out,k+1);
         out[k++]=head;
        }
      else
         more++;
      for(int i=0; i<n; i++)
        {
         if(k<maxLines)
           {
            ArrayResize(out,k+1);
            out[k++]="  "+l[i];
           }
         else
            more++;
        }
     }
   if(more>0 && k>0)
      out[k-1]="  ... +"+IntegerToString(more)+" more (see news in the window)";
   return k;
  }

string RuNewsText(int w)
  {
   string l[];
   int n=RuNewsInWindow(w,l);
   if(n==0)
      return "none";
   string r="";
   for(int i=0; i<n && i<6; i++)
      r+=(r=="" ? "" : "; ")+l[i];
   return Sanitize(r);
  }

//--- spec 1.6: red news on the replay chart, +/- InpNewsChartMinutes, own switch
void RuNewsDraw()
  {
   long ids[];
   int nc=ReplayCharts(ids);
   for(int c=0; c<nc; c++)
      ObjectsDeleteAll(ids[c],"RP_N_");
   if(!g_newsOnChart)
      return;
   RuNewsEnsure();
   int nmins=(int)MathMax(1,InpNewsChartMinutes);
   int n=ArraySize(g_news);
   int drawn=0;
   for(int i=0; i<n && drawn<40; i++)
     {
      if(g_news[i].imp!=3)                    // only red news is definite (spec 1.6.5)
         continue;
      datetime t0=g_news[i].t;
      datetime t1=(datetime)((long)t0-(long)nmins*60);
      datetime t2=(datetime)((long)t0+(long)nmins*60);
      string nm="RP_N_"+IntegerToString(i);
      for(int c=0; c<nc; c++)
        {
         double top=ChartGetDouble(ids[c],CHART_PRICE_MAX,0);
         string v[3]= {nm+"_a",nm+"_b",nm+"_c"};
         datetime tt[3]= {t1,t0,t2};
         for(int k=0; k<3; k++)
           {
            ObjectCreate(ids[c],v[k],OBJ_VLINE,0,tt[k],0);
            ObjectSetInteger(ids[c],v[k],OBJPROP_COLOR,InpColNewsRed);
            ObjectSetInteger(ids[c],v[k],OBJPROP_STYLE,(k==1 ? STYLE_SOLID : STYLE_DOT));
            ObjectSetInteger(ids[c],v[k],OBJPROP_WIDTH,1);
            ObjectSetInteger(ids[c],v[k],OBJPROP_BACK,true);
            ObjectSetInteger(ids[c],v[k],OBJPROP_SELECTABLE,false);
            ObjectSetInteger(ids[c],v[k],OBJPROP_HIDDEN,true);
            ObjectSetString(ids[c],v[k],OBJPROP_TOOLTIP,"RED news "+TimeToString(TzServerToNY(g_tz,t0),TIME_DATE|TIME_MINUTES)+
                            " "+g_news[i].cur+" "+g_news[i].title);
           }
         if(top>0.0)
           {
            DrawLbl(ids[c],nm+"_t",t1,top,TimeToString(TzServerToNY(g_tz,t0),TIME_MINUTES)+" "+g_news[i].cur+" RED",
                    InpColNewsRed,ANCHOR_LEFT_UPPER);
           }
        }
      drawn++;
     }
   for(int c=0; c<nc; c++)
      ChartRedraw(ids[c]);
  }
//+------------------------------------------------------------------+
