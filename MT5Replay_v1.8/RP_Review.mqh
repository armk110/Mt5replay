//+------------------------------------------------------------------+
//| RP_Review.mqh - v1.7 post-trade review and after-close tracking   |
//|                                                                  |
//| Every fully closed trade is kept in g_closed (closed.txt).        |
//| After the close the EA keeps measuring how far price moved in the |
//| trade's direction (in R of the initial stop) until:               |
//|  - price touches the trade's stop level (trades closed by TP,     |
//|    by hand or by CLOSE ALL), or                                   |
//|  - the time limit: InpAfterCloseNY (17:00) New York time of the   |
//|    next weekday, or                                               |
//|  - the replay is moved back before the close time.                |
//| Trades closed by their SL/BE have no stop left to touch: they are |
//| tracked until the time limit, and the review also says whether   |
//| price reached the trade's TP after the stop-out ("hunted").       |
//| review.csv is rewritten (one row per closed trade) on every change|
//+------------------------------------------------------------------+
struct SClosed
  {
   long              id;
   string            sym;
   int               dir;       // 1 buy, -1 sell
   datetime          closeT;
   double            closePx;
   double            rDist;     // initial SL distance (price); 0 = unknown -> no R values
   double            stopPx;    // tracking ends when price touches it (0 = time limit only)
   double            tpPx;      // TP at close (0 = none)
   double            resR;      // result in R
   string            reason;    // close reason
   bool              trk;       // still tracking
   datetime          deadline;
   double            maxFav;    // max favourable move after the close (price)
   bool              tpAfter;   // price reached the TP level after the close
   string            trkEnd;    // why tracking ended
   string            items;     // REVIEW items, "~" separated
   string            outc;      // one char per item: '-' or '0'..'3' (g_lOutcome)
   double            xr;        // extra R typed by the user
   bool              xrUser;    // the typed value replaces the automatic one
   string            scn;       // AGR / CON / ""
  };
SClosed g_closed[];

//--- end of after-close tracking: InpAfterCloseNY on the next weekday (New York time)
datetime ReviewDeadline(datetime closeT)
  {
   int sm=17*60;
   string p[];
   if(StringSplit(InpAfterCloseNY,':',p)==2)
      sm=(int)StringToInteger(p[0])*60+(int)StringToInteger(p[1]);
   datetime ny=TzServerToNY(g_tz,closeT);
   long day=(long)ny-((long)ny%86400);
   long cand=day+86400+(long)sm*60;
   for(int i=0; i<4; i++)
     {
      MqlDateTime dt;
      TimeToStruct((datetime)cand,dt);
      if(dt.day_of_week==0 || dt.day_of_week==6)
         cand+=86400;
      else
         break;
     }
   return TzNYToServer(g_tz,(datetime)cand);
  }

int ReviewItemCount(const SClosed &c)
  {
   string it[];
   return StringSplit(c.items,'~',it);
  }

string ReviewItemName(const SClosed &c,int k)
  {
   string it[];
   int n=StringSplit(c.items,'~',it);
   return (k>=0 && k<n ? it[k] : "");
  }

//--- outcome index of item k (-1 = not set)
int ReviewOutcome(const SClosed &c,int k)
  {
   if(k<0 || k>=StringLen(c.outc))
      return -1;
   int ch=(int)StringGetCharacter(c.outc,k)-'0';
   return (ch>=0 && ch<4 ? ch : -1);
  }

void ReviewSetOutcome(int i,int k,int v)
  {
   if(i<0 || i>=ArraySize(g_closed))
      return;
   int n=ReviewItemCount(g_closed[i]);
   string o=g_closed[i].outc;
   while(StringLen(o)<n)
      o+="-";
   if(k<0 || k>=n)
      return;
   string ch=(v<0 ? "-" : IntegerToString(v));
   g_closed[i].outc=StringSubstr(o,0,k)+ch+StringSubstr(o,k+1);
  }

double ReviewAutoR(const SClosed &c)
  {
   return (c.rDist>0.0 ? c.maxFav/c.rDist : 0.0);
  }

double ReviewExtraR(const SClosed &c)
  {
   return (c.xrUser ? c.xr : ReviewAutoR(c));
  }

//--- called from ClosePart when a position is fully closed
void ReviewAddClosed(const SPos &p,datetime t,double px,string reason)
  {
   SClosed c;
   c.id=p.id;
   c.sym=p.sym;
   c.dir=(p.type==RP_BUY ? 1 : -1);
   c.closeT=t;
   c.closePx=px;
   c.rDist=(p.initSL>0.0 ? MathAbs(p.entry-p.initSL) : 0.0);
   bool byStop=(reason=="SL" || reason=="BE");
   c.stopPx=(byStop ? 0.0 : (p.sl>0.0 ? p.sl : p.initSL));
   c.tpPx=(p.tp>0.0 ? p.tp : p.initTP);
   c.resR=(p.riskMoney>0.0 ? p.realized/p.riskMoney : 0.0);
   c.reason=reason;
   c.trk=(c.rDist>0.0);
   c.deadline=ReviewDeadline(t);
   c.maxFav=0.0;
   c.tpAfter=false;
   c.trkEnd=(c.trk ? "" : "no initial SL - no R");
   c.items=(p.revItems=="" ? "Overall (whole trade)" : p.revItems);
   c.outc="";
   int n=ReviewItemCount(c);
   for(int k=0; k<n; k++)
      c.outc+="-";
   c.xr=0.0;
   c.xrUser=false;
   c.scn=p.scn;
   int m=ArraySize(g_closed);
   ArrayResize(g_closed,m+1);
   g_closed[m]=c;
   g_revSel=-1;          // the REVIEW page shows the newest trade
   g_revPage=0;
   ClosedSave();
   ReviewWriteCsv();
  }

//--- every replay tick: after-close excursion of the trades still being tracked
void ReviewOnTick()
  {
   int n=ArraySize(g_closed);
   if(n==0)
      return;
   bool changed=false;
   datetime now=SimTime();
   for(int i=0; i<n; i++)
     {
      if(!g_closed[i].trk || g_closed[i].sym!=g_src)
         continue;
      if(now<g_closed[i].closeT)
        {
         g_closed[i].trk=false;
         g_closed[i].trkEnd="replay moved back";
         changed=true;
         continue;
        }
      int d=g_closed[i].dir;
      double fav=(d>0 ? g_bid-g_closed[i].closePx : g_closed[i].closePx-g_ask);
      if(fav>g_closed[i].maxFav)
         g_closed[i].maxFav=fav;
      double tp=g_closed[i].tpPx;
      if(tp>0.0 && !g_closed[i].tpAfter && ((d>0 && g_bid>=tp) || (d<0 && g_ask<=tp)))
        {
         g_closed[i].tpAfter=true;
         changed=true;
        }
      double sp=g_closed[i].stopPx;
      if(sp>0.0 && ((d>0 && g_bid<=sp) || (d<0 && g_ask>=sp)))
        {
         g_closed[i].trk=false;
         g_closed[i].trkEnd="stop level touched "+TStr(now);
         changed=true;
         continue;
        }
      if(now>=g_closed[i].deadline)
        {
         g_closed[i].trk=false;
         g_closed[i].trkEnd="time limit "+TStr(g_closed[i].deadline);
         changed=true;
        }
     }
   if(changed)
     {
      ClosedSave();
      ReviewWriteCsv();
     }
  }

string ReviewBool(bool b)
  {
   return (b ? "1" : "0");
  }

void ClosedSave()
  {
   int h=FileOpen(RP_FOLDER+"closed.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
     {
      Print("[Replay] cannot save closed.txt, error ",GetLastError());
      return;
     }
   int n=ArraySize(g_closed);
   for(int i=0; i<n; i++)
     {
      string s="CL|"+IntegerToString(g_closed[i].id)+"|"+g_closed[i].sym+"|"+IntegerToString(g_closed[i].dir)+"|"+
               IntegerToString((long)g_closed[i].closeT)+"|"+D8(g_closed[i].closePx)+"|"+D8(g_closed[i].rDist)+"|"+
               D8(g_closed[i].stopPx)+"|"+D8(g_closed[i].tpPx)+"|"+D8(g_closed[i].resR)+"|"+g_closed[i].reason+"|"+
               ReviewBool(g_closed[i].trk)+"|"+IntegerToString((long)g_closed[i].deadline)+"|"+D8(g_closed[i].maxFav)+"|"+
               ReviewBool(g_closed[i].tpAfter)+"|"+g_closed[i].trkEnd+"|"+g_closed[i].items+"|"+g_closed[i].outc+"|"+
               D8(g_closed[i].xr)+"|"+ReviewBool(g_closed[i].xrUser)+"|"+g_closed[i].scn+"|END";
      FileWriteString(h,s+"\r\n");
     }
   FileClose(h);
  }

void ClosedLoad()
  {
   ArrayResize(g_closed,0);
   int h=FileOpen(RP_FOLDER+"closed.txt",FILE_READ|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return;
   while(!FileIsEnding(h))
     {
      string line=FileReadString(h);
      string f[];
      int k=StringSplit(line,'|',f);
      if(k<22 || f[0]!="CL")
         continue;
      SClosed c;
      c.id=StringToInteger(f[1]);
      c.sym=f[2];
      c.dir=(int)StringToInteger(f[3]);
      c.closeT=(datetime)StringToInteger(f[4]);
      c.closePx=StringToDouble(f[5]);
      c.rDist=StringToDouble(f[6]);
      c.stopPx=StringToDouble(f[7]);
      c.tpPx=StringToDouble(f[8]);
      c.resR=StringToDouble(f[9]);
      c.reason=f[10];
      c.trk=(f[11]=="1");
      c.deadline=(datetime)StringToInteger(f[12]);
      c.maxFav=StringToDouble(f[13]);
      c.tpAfter=(f[14]=="1");
      c.trkEnd=f[15];
      c.items=f[16];
      c.outc=f[17];
      c.xr=StringToDouble(f[18]);
      c.xrUser=(f[19]=="1");
      c.scn=f[20];
      int n=ArraySize(g_closed);
      ArrayResize(g_closed,n+1);
      g_closed[n]=c;
     }
   FileClose(h);
  }

//--- review.csv: one row per closed trade, rewritten on every change (Excel can stay closed)
void ReviewWriteCsv()
  {
   int h=FileOpen(RP_FOLDER+"review.csv",FILE_WRITE|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
     {
      Print("[Replay] cannot write review.csv (open in Excel?), error ",GetLastError());
      return;
     }
   FileWriteString(h,"id,symbol,direction,scenario,close_time,close_reason,result_R,after_close_R_auto,after_close_status,"+
                   "tp_reached_after_close,extra_R_final,extra_R_source,overall,item_results\r\n");
   int n=ArraySize(g_closed);
   for(int i=0; i<n; i++)
     {
      int ov=ReviewOutcome(g_closed[i],0);
      string items="";
      int ni=ReviewItemCount(g_closed[i]);
      for(int k=1; k<ni; k++)
        {
         int o=ReviewOutcome(g_closed[i],k);
         items+=(items=="" ? "" : ";")+ReviewItemName(g_closed[i],k)+"="+(o>=0 ? g_lOutcome[o] : "-");
        }
      bool hasR=(g_closed[i].rDist>0.0);
      string s=IntegerToString(g_closed[i].id)+","+g_closed[i].sym+","+(g_closed[i].dir>0 ? "BUY" : "SELL")+","+
               (g_closed[i].scn=="" ? "-" : g_closed[i].scn)+","+TStrS(g_closed[i].closeT)+","+g_closed[i].reason+","+
               (hasR ? D2(g_closed[i].resR) : "NA")+","+(hasR ? D2(ReviewAutoR(g_closed[i])) : "NA")+","+
               (g_closed[i].trk ? "tracking" : Sanitize(g_closed[i].trkEnd))+","+
               (g_closed[i].tpPx>0.0 ? (g_closed[i].tpAfter ? "YES" : "NO") : "NA")+","+
               (hasR || g_closed[i].xrUser ? D2(ReviewExtraR(g_closed[i])) : "NA")+","+(g_closed[i].xrUser ? "user" : "auto")+","+
               (ov>=0 ? g_lOutcome[ov] : "-")+","+(items=="" ? "-" : items);
      FileWriteString(h,s+"\r\n");
     }
   FileClose(h);
  }

//--- REVIEW page helpers
int ReviewSelIdx()
  {
   int n=ArraySize(g_closed);
   if(n==0)
      return -1;
   if(g_revSel<0 || g_revSel>=n)
      return n-1;
   return g_revSel;
  }

string ReviewTitle(int i)
  {
   if(i<0 || i>=ArraySize(g_closed))
      return "";
   string r=(g_closed[i].rDist>0.0 ? (g_closed[i].resR>=0.0 ? "+" : "")+D2(g_closed[i].resR)+"R" : "R n/a");
   return "#"+IntegerToString(g_closed[i].id)+" "+(g_closed[i].dir>0 ? "BUY" : "SELL")+(g_closed[i].scn!="" ? " "+g_closed[i].scn : "")+
          "  "+r+"  "+g_closed[i].reason+"  "+TimeToString(g_closed[i].closeT,TIME_DATE|TIME_MINUTES)+
          "  ("+IntegerToString(i+1)+"/"+IntegerToString(ArraySize(g_closed))+")";
  }

string ReviewAutoText(int i)
  {
   if(i<0 || i>=ArraySize(g_closed))
      return "";
   if(g_closed[i].rDist<=0.0)
      return "After close: no initial SL, no R values";
   string s="After close: +"+D2(ReviewAutoR(g_closed[i]))+"R";
   s+=(g_closed[i].trk ? " (tracking until "+TimeToString(g_closed[i].deadline,TIME_DATE|TIME_MINUTES)+")" : " ("+g_closed[i].trkEnd+")");
   if(g_closed[i].tpPx>0.0)
      s+="  TP reached after: "+(g_closed[i].tpAfter ? "YES" : "no");
   return s;
  }

void ReviewSetXR(string txt)
  {
   int i=ReviewSelIdx();
   if(i<0)
      return;
   StringTrimLeft(txt);
   StringTrimRight(txt);
   StringToLower(txt);
   if(txt=="" || txt=="auto")
      g_closed[i].xrUser=false;
   else
     {
      g_closed[i].xr=StringToDouble(txt);
      g_closed[i].xrUser=true;
     }
   ClosedSave();
   ReviewWriteCsv();
  }
//+------------------------------------------------------------------+
