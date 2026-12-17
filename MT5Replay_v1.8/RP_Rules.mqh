//+------------------------------------------------------------------+
//| RP_Rules.mqh - v1.8 trading rules                                 |
//|  1. stops per NY trading window (a target takes one away)         |
//|  2. aggressive / very aggressive stop scenarios (lines + CSV)     |
//|  3. management reminders with Run buttons                         |
//|  4. news list of the NY windows                                   |
//+------------------------------------------------------------------+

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

//--- server start / end of NY window w (0/1) on the NY day of serverT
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

//--- which NY window (0/1) holds server time t; -1 = none (also on weekend days)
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
   string s="Stops W1 "+IntegerToString(g_stopCnt[0])+"/"+IntegerToString(RuLimit())+"  W2 "+IntegerToString(g_stopCnt[1])+"/"+IntegerToString(RuLimit());
   int w=RuWinAt(SimTime());
   if(w>=0)
      s+="  now W"+IntegerToString(w+1)+(RuBlocked(w) ? " BLOCKED" : " ok");
   else
      s+="  (outside windows)";
   return s;
  }

//--- may a new trade be opened now? msg explains; false = refused
bool RuTradeAllowed(string &msg)
  {
   msg="";
   int w=RuWinAt(SimTime());
   if(w<0 || !RuBlocked(w))
      return true;
   msg="NY window "+IntegerToString(w+1)+" ("+NYWinSpec(w)+") already has "+IntegerToString(g_stopCnt[w])+" stops - no new trade until the next window";
   return !InpStopLimitBlock;
  }

//--- 2. stop scenarios -----------------------------------------------
string RuId(int s)      { return (s==0 ? "XA" : "XV"); }
string RuTag(int s)     { return (s==0 ? "AGGR-STOP" : "V-AGGR-STOP"); }
color  RuCol(int s)     { return (s==0 ? InpColAggr : InpColVAggr); }
bool   RuShow(int s)    { return (s==0 ? g_showAgr : g_showVag); }
double RuFactor(int s)  { return MathMax(0.02,(s==0 ? InpAggrFactor : InpVAggrFactor)); }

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

//--- R of a scenario: its own stop distance is 1R
double RuScnR(const SPos &p,double sl,double exitPx)
  {
   double d=MathAbs(p.entry-sl);
   if(d<=0.0 || exitPx<=0.0)
      return 0.0;
   return (IsBuyType(p.type) ? exitPx-p.entry : p.entry-exitPx)/d;
  }

//--- the lines of the plan are copied into the next order (OpenOrder reads and clears them)
void RuSetExtra(bool on)
  {
   g_xaSL=0.0;
   g_xaTP=0.0;
   g_xvSL=0.0;
   g_xvTP=0.0;
   if(!on || !g_planActive)
      return;
   for(int s=0; s<2; s++)
     {
      string id=RuId(s);
      if(!RuShow(s) || ObjectFind(0,"RP_P_"+id+"S")<0 || ObjectFind(0,"RP_P_"+id+"T")<0)
         continue;
      double sl=ObjectGetDouble(0,"RP_P_"+id+"S",OBJPROP_PRICE);
      double tp=ObjectGetDouble(0,"RP_P_"+id+"T",OBJPROP_PRICE);
      if(s==0)
        {
         g_xaSL=sl;
         g_xaTP=tp;
        }
      else
        {
         g_xvSL=sl;
         g_xvTP=tp;
        }
     }
  }

void RuScnStart(SPos &p,bool filled)
  {
   p.aSt=(p.aSL>0.0 ? (filled ? 1 : 5) : 0);
   p.vSt=(p.vSL>0.0 ? (filled ? 1 : 5) : 0);
  }

void RuScnFill(SPos &p)
  {
   if(p.aSt==5)
      p.aSt=1;
   if(p.vSt==5)
      p.vSt=1;
  }

string RuNewsText(int w);
void RuFindTarget1(SPos &p);

//--- called from OpenOrder for the new position
void RuInitPos(SPos &p,bool filledNow)
  {
   bool buy=IsBuyType(p.type);
   p.aSL=g_xaSL;
   p.aTP=g_xaTP;
   p.vSL=g_xvSL;
   p.vTP=g_xvTP;
   p.aExit=0.0;
   p.vExit=0.0;
   g_xaSL=0.0;
   g_xaTP=0.0;
   g_xvSL=0.0;
   g_xvTP=0.0;
   //--- an SL on the wrong side of the entry (or a TP) is dropped
   if(p.aSL>0.0 && (buy ? p.aSL>=p.entry : p.aSL<=p.entry))
      p.aSL=0.0;
   if(p.vSL>0.0 && (buy ? p.vSL>=p.entry : p.vSL<=p.entry))
      p.vSL=0.0;
   if(p.aTP>0.0 && (buy ? p.aTP<=p.entry : p.aTP>=p.entry))
      p.aTP=0.0;
   if(p.vTP>0.0 && (buy ? p.vTP<=p.entry : p.vTP>=p.entry))
      p.vTP=0.0;
   RuScnStart(p,filledNow);
   RuRoll();
   int w=RuWinAt(SimTime());
   p.xWin=(w>=0 ? "W"+IntegerToString(w+1) : "-");
   p.xStops=(w>=0 ? g_stopCnt[w] : 0);
   p.xNews=(w>=0 ? RuNewsText(w) : "-");
   RuFindTarget1(p);
  }

//--- every tick: what-if SL/TP of the two extra stop scenarios (the balance is never touched)
void RuScnTick(int i)
  {
   if(IsPendingType(g_pos[i].type))
      return;
   bool buy=(g_pos[i].type==RP_BUY);
   double px=(buy ? g_bid : g_ask);
   for(int s=0; s<2; s++)
     {
      int st=(s==0 ? g_pos[i].aSt : g_pos[i].vSt);
      if(st!=1)
         continue;
      double sl=(s==0 ? g_pos[i].aSL : g_pos[i].vSL);
      double tp=(s==0 ? g_pos[i].aTP : g_pos[i].vTP);
      int ns=0;
      if(sl>0.0 && ((buy && g_bid<=sl) || (!buy && g_ask>=sl)))
         ns=2;
      else if(tp>0.0 && ((buy && g_bid>=tp) || (!buy && g_ask<=tp)))
         ns=3;
      if(ns==0)
         continue;
      if(s==0)
        {
         g_pos[i].aSt=ns;
         g_pos[i].aExit=px;
        }
      else
        {
         g_pos[i].vSt=ns;
         g_pos[i].vExit=px;
        }
      EventWrite(g_pos[i].id,(s==0 ? "stopA_" : "stopV_")+(ns==2 ? "sl" : "tp"),"",Px(px),g_pos[i].lots,px,0.0,
                 "what-if stop scenario, balance not affected");
     }
  }

//--- called when a position is fully closed (before the journal row is written)
void RuOnClose(SPos &p,double px,string reason)
  {
   if(p.aSt==1)
     {
      p.aSt=4;
      p.aExit=px;
     }
   if(p.vSt==1)
     {
      p.vSt=4;
      p.vExit=px;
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
      SetErr("Stop counted in NY window "+IntegerToString(w+1)+": "+IntegerToString(g_stopCnt[w])+"/"+IntegerToString(RuLimit()));
     }
   else if(reason=="TP" && p.realized>0.0 && g_stopCnt[w]>0)
      g_stopCnt[w]--;
  }

//--- chart lines of the plan (dotted, own colours). Entry follows the main entry.
void RuPlanDrawS(int s)
  {
   string id=RuId(s);
   string nm="RP_P_"+id;
   ObjectDelete(0,nm+"E");
   ObjectDelete(0,nm+"S");
   ObjectDelete(0,nm+"T");
   ObjectDelete(0,"RP_P_t"+id+"E");
   ObjectDelete(0,"RP_P_t"+id+"S");
   ObjectDelete(0,"RP_P_t"+id+"T");
   if(!g_planActive || !RuShow(s) || ObjectFind(0,"RP_P_EN")<0 || ObjectFind(0,"RP_P_SL")<0 || ObjectFind(0,"RP_P_TP")<0)
      return;
   double en=ObjectGetDouble(0,"RP_P_EN",OBJPROP_PRICE);
   double sl0=ObjectGetDouble(0,"RP_P_SL",OBJPROP_PRICE);
   double tp0=ObjectGetDouble(0,"RP_P_TP",OBJPROP_PRICE);
   double d=MathAbs(en-sl0);
   if(d<=0.0)
      return;
   int dg=SymDigits();
   DrawHLine(0,nm+"E",en,RuCol(s),STYLE_DOT,1,false,RuTag(s)+" entry");
   DrawHLine(0,nm+"S",NormalizeDouble(en-g_planDir*d*RuFactor(s),dg),RuCol(s),STYLE_DOT,2,true,RuTag(s)+" SL");
   DrawHLine(0,nm+"T",NormalizeDouble(tp0,dg),RuCol(s),STYLE_DOT,2,true,RuTag(s)+" TP");
  }

void RuPlanDraw()
  {
   RuPlanDrawS(0);
   RuPlanDrawS(1);
  }

//--- dotted what-if stop lines of an open (or pending) position, display only
void RuDrawPosLines(long cid,int i)
  {
   string id=IntegerToString(g_pos[i].id);
   for(int s=0; s<2; s++)
     {
      int st=(s==0 ? g_pos[i].aSt : g_pos[i].vSt);
      double sl=(s==0 ? g_pos[i].aSL : g_pos[i].vSL);
      double tp=(s==0 ? g_pos[i].aTP : g_pos[i].vTP);
      if((st!=1 && st!=5) || !RuShow(s))
         continue;
      string tag="#"+id+" "+RuTag(s);
      if(sl>0.0)
         DrawHLine(cid,"RP_L_"+RuId(s)+"S_"+id,sl,RuCol(s),STYLE_DOT,1,false,tag+" SL (what-if)");
      if(tp>0.0)
         DrawHLine(cid,"RP_L_"+RuId(s)+"T_"+id,tp,RuCol(s),STYLE_DOT,1,false,tag+" TP (what-if)");
     }
  }

//--- keep the lines in step with the main plan; a dragged SL / TP stays where it was put
void RuPlanUpdateS(int s)
  {
   string id=RuId(s);
   string nm="RP_P_"+id;
   bool have=(ObjectFind(0,nm+"S")>=0 && ObjectFind(0,nm+"T")>=0);
   if(!RuShow(s) || !have)
     {
      if(RuShow(s) != have)
         RuPlanDrawS(s);
      return;
     }
   if(ObjectFind(0,"RP_P_EN")<0 || ObjectFind(0,"RP_P_SL")<0 || ObjectFind(0,"RP_P_TP")<0)
      return;
   double en=ObjectGetDouble(0,"RP_P_EN",OBJPROP_PRICE);
   double sl0=ObjectGetDouble(0,"RP_P_SL",OBJPROP_PRICE);
   double tp0=ObjectGetDouble(0,"RP_P_TP",OBJPROP_PRICE);
   double d=MathAbs(en-sl0);
   if(d<=0.0)
      return;
   int dg=SymDigits();
   ObjectSetDouble(0,nm+"E",OBJPROP_PRICE,en);
   if(StringFind(ObjectGetString(0,nm+"S",OBJPROP_TEXT),"manual")<0)
      ObjectSetDouble(0,nm+"S",OBJPROP_PRICE,NormalizeDouble(en-g_planDir*d*RuFactor(s),dg));
   if(StringFind(ObjectGetString(0,nm+"T",OBJPROP_TEXT),"manual")<0)
      ObjectSetDouble(0,nm+"T",OBJPROP_PRICE,NormalizeDouble(tp0,dg));
   //--- labels: own distance and the R of the target measured with this stop
   double sl=ObjectGetDouble(0,nm+"S",OBJPROP_PRICE);
   double tp=ObjectGetDouble(0,nm+"T",OBJPROP_PRICE);
   double dist=MathAbs(en-sl);
   datetime t=SimTime()+PeriodSeconds((ENUM_TIMEFRAMES)_Period)*2;
   double rr=(dist>0.0 ? MathAbs(tp-en)/dist : 0.0);
   DrawText(0,"RP_P_t"+id+"S",t,sl,RuTag(s)+"  SL "+DoubleToString(dist/SymPoint(),0)+" pt (x"+DoubleToString(dist/d,2)+")",RuCol(s));
   DrawText(0,"RP_P_t"+id+"T",t,tp,RuTag(s)+"  TP "+D2(rr)+"R",RuCol(s));
  }

void RuPlanUpdate()
  {
   if(!g_planActive)
      return;
   RuPlanUpdateS(0);
   RuPlanUpdateS(1);
  }

//--- a line of the extra scenarios was dragged: it stops following the main plan
void RuOnPlanDrag(string nm)
  {
   string pre=StringSubstr(nm,0,7);
   if(pre!="RP_P_XA" && pre!="RP_P_XV")
      return;
   string last=StringSubstr(nm,StringLen(nm)-1);
   if(last!="S" && last!="T")
      return;
   string t=ObjectGetString(0,nm,OBJPROP_TEXT);
   if(StringFind(t,"manual")<0)
     {
      ObjectSetString(0,nm,OBJPROP_TEXT,t+" manual");
      ObjectSetString(0,nm,OBJPROP_TOOLTIP,t+" manual");
     }
  }

//--- first target: the plan target (array + TF) nearest to the entry price, beyond the entry ---------
int RuKindOfArr(int a)
  {
   switch(a)
     {
      case 0:  return ICT_OB;
      case 1:  return ICT_BREAKER;
      case 3:  return ICT_FVG;
      case 4:  return ICT_IFVG;
      case 5:  return ICT_BPR;
      case 10: return ICT_EQ;
      case 11: return ICT_PDHL;
      case 12: return ICT_PWHL;
      case 13: return ICT_PMHL;
      case 14: return ICT_OG;
      case 15: return ICT_PDZ;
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
      int i=PIdx(PG_TARGET,s);
      if(g_ps[i].a<0 || g_ps[i].t<0 || g_ps[i].t>=ICT_NTF)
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

//--- 3. reminders ---------------------------------------------------------------------------------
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
  }

void RuRemSet(string key,string text,int act,string lbl1,int act2,string lbl2,long posId)
  {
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

//--- find the next reminder (state based, so it also works after a fast-forward)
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
   //--- Friday: close before the weekend
   if(RuFriday(now) && nm>=RuParseMin(InpWeekEndNY,15*60+30) && !RuRemDone("WK|"+sd))
     {
      RuRemSet("WK|"+sd,"Friday "+InpWeekEndNY+" NY: close open trades before the weekend unless the setup is very good",4,"Close ALL",0,"",0);
      return;
     }
   for(int i=0; i<n; i++)
     {
      if(g_pos[i].sym!=g_src || IsPendingType(g_pos[i].type))
         continue;
      string ids=IntegerToString(g_pos[i].id);
      string head="#"+ids+" "+(g_pos[i].type==RP_BUY ? "BUY" : "SELL")+(g_pos[i].scn!="" ? " "+g_pos[i].scn : "");
      double rNow=RuPosRNow(i);
      string rTxt=(rNow>=0.0 ? "+" : "")+D2(rNow)+"R";
      bool sameDay=(RuNYDay(g_pos[i].filled)==day);
      //--- 14:00 NY: first target reached? (nearest plan target to the entry, else the TP)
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
         string t14=InpCheckNY+" NY check "+head+" ("+rTxt+"): ";
         if(tg<=0.0)
            RuRemSet("C14|"+ids+"|"+sd,t14+"no first target known - decide by hand",0,"",0,"",g_pos[i].id);
         else if(reached)
            RuRemSet("C14|"+ids+"|"+sd,t14+"first target "+tgName+" @ "+Px(tg)+" reached - close the rest",3,"Close trade",0,"",g_pos[i].id);
         else
            RuRemSet("C14|"+ids+"|"+sd,t14+"first target "+tgName+" @ "+Px(tg)+" not reached - trade stays for tomorrow",0,"",0,"",g_pos[i].id);
         return;
        }
      //--- end of a NY window, target not reached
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
            string tw="NY window "+IntegerToString(w+1)+" ended, "+head+" at "+rTxt+": ";
            if(rNow>=1.0)
               RuRemSet(key,tw+"close 50%",2,"Close 50%",0,"",g_pos[i].id);
            else
               RuRemSet(key,tw+"R<1: reversal structure formed = 50%, otherwise 25%",2,"50% (structure)",1,"25%",g_pos[i].id);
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
            RuRemSet("R3|"+ids,head+" reached "+rTxt+" (min R:R "+D2(MinRR())+"): close the old trade",3,"Close trade",0,"",g_pos[i].id);
            return;
           }
        }
      //--- aggressive trade: 50% at 1R (slow move / no low-TF array) or 2R (sharp move + array)
      if(g_pos[i].scn=="AGR" && g_pos[i].lots>=g_pos[i].initLots-1e-9)
        {
         if(rNow>=2.0 && !RuRemDone("A2|"+ids))
           {
            RuRemSet("A2|"+ids,head+" at "+rTxt+": sharp move with a low-TF array = close 50%",2,"Close 50%",0,"",g_pos[i].id);
            return;
           }
         if(rNow>=1.0 && rNow<2.0 && !RuRemDone("A1|"+ids))
           {
            RuRemSet("A1|"+ids,head+" at "+rTxt+": slow move / no low-TF array = close 50% (at 2R if the move is sharp)",2,"Close 50%",0,"",g_pos[i].id);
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
   if(!InpReminders || g_pickMode || g_ff || g_idle)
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
      else if(pid>0 && FindPos(pid)>=0)
        {
         g_selId=pid;
         if(act==1)
            ClosePct(25);
         else if(act==2)
            ClosePct(50);
         else if(act==3)
            CloseWhole(FindPos(pid),"reminder");
        }
     }
   RuRemMarkDone(key);
   RuRemClear();
  }

//+------------------------------------------------------------------+
//| 4. news of the current NY day                                     |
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

//--- news inside NY window w (0/1) of the current day, one line each: "07:30 USD RED  CPI"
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
      string head="NY window "+IntegerToString(w+1)+" "+NYWinSpec(w)+": "+(n==0 ? "no news" : IntegerToString(n)+" news");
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
