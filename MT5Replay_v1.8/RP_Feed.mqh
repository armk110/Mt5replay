//+------------------------------------------------------------------+
//| RP_Feed.mqh - custom symbol, history loading and tick feeding     |
//+------------------------------------------------------------------+

//--- find the broker symbol for a base name (handles suffixes like m, .r, -ECN)
string ResolveSource(string base)
  {
   bool isCustom=false;
   if(InpSymbolSuffix!="")
     {
      string n=base+InpSymbolSuffix;
      if(SymbolExist(n,isCustom) && !isCustom)
         return n;
     }
   if(SymbolExist(base,isCustom) && !isCustom)
      return base;
   int total=SymbolsTotal(false);
   for(int i=0; i<total; i++)
     {
      string n=SymbolName(i,false);
      if(StringFind(n,base)!=0)
         continue;
      if(StringLen(n)>StringLen(base)+6)
         continue;
      if(StringFind(n,RP_SUFFIX)>=0)
         continue;
      if(SymbolExist(n,isCustom) && isCustom)
         continue;
      return n;
     }
   return "";
  }

string BaseOf(string sym)
  {
   if(StringFind(sym,"EURUSD")==0) return "EURUSD";
   if(StringFind(sym,"GBPUSD")==0) return "GBPUSD";
   if(StringFind(sym,"XAUUSD")==0) return "XAUUSD";
   return "";
  }

bool IsReplaySymbol(string s)
  {
   int L=StringLen(s);
   int l=StringLen(RP_SUFFIX);
   return (L>l && StringSubstr(s,L-l)==RP_SUFFIX);
  }

string SourceOfReplay(string s)
  {
   return StringSubstr(s,0,StringLen(s)-StringLen(RP_SUFFIX));
  }

//--- create (or reuse) the custom replay symbol, copying specs from the source
bool EnsureCustom(string src,string &rp)
  {
   rp=src+RP_SUFFIX;
   bool isCustom=false;
   SymbolSelect(src,true);
   if(!SymbolExist(rp,isCustom))
     {
      ResetLastError();
      if(!CustomSymbolCreate(rp,"Replay",src))
        {
         SetMsg("CustomSymbolCreate("+rp+") failed, error "+IntegerToString(GetLastError()));
         return false;
        }
      //--- make sure the key specs match even on older builds
      CustomSymbolSetInteger(rp,SYMBOL_DIGITS,SymbolInfoInteger(src,SYMBOL_DIGITS));
      CustomSymbolSetDouble(rp,SYMBOL_POINT,SymbolInfoDouble(src,SYMBOL_POINT));
      CustomSymbolSetDouble(rp,SYMBOL_TRADE_TICK_SIZE,SymbolInfoDouble(src,SYMBOL_TRADE_TICK_SIZE));
      CustomSymbolSetDouble(rp,SYMBOL_TRADE_CONTRACT_SIZE,SymbolInfoDouble(src,SYMBOL_TRADE_CONTRACT_SIZE));
     }
   else
      if(!isCustom)
        {
         SetMsg(rp+" exists and is not a custom symbol");
         return false;
        }
   if(!SymbolSelect(rp,true))
     {
      SetMsg("SymbolSelect("+rp+") failed");
      return false;
     }
   return true;
  }

//--- CopyRates with retries (history may still be downloading)
int CopyRatesRetry(string sym,ENUM_TIMEFRAMES tf,datetime from,datetime to,MqlRates &r[],int attempts=15)
  {
   int n=-1;
   for(int a=0; a<attempts; a++)
     {
      ResetLastError();
      n=CopyRates(sym,tf,from,to,r);
      if(n>0)
         return n;
      Sleep(200);
     }
   return n;
  }

void UpdateDefaultSpread()
  {
   if(InpDefaultSpreadPts>0)
      g_defSpread=InpDefaultSpreadPts;
   else
     {
      g_defSpread=(double)SymbolInfoInteger(g_src,SYMBOL_SPREAD);
      if(g_defSpread<=0)
         g_defSpread=10;
     }
  }

//--- load real ticks [fromMsc, toMsc) into g_buf
int LoadRealTicks(long fromMsc,long toMsc)
  {
   MqlTick t[];
   int n=CopyTicksRange(g_src,t,COPY_TICKS_INFO,(ulong)fromMsc,(ulong)(toMsc-1));
   if(n<=0)
      return 0;
   ArrayResize(g_buf,n);
   int k=0;
   for(int i=0; i<n; i++)
     {
      if(t[i].bid<=0.0 || t[i].ask<=0.0)
         continue;
      if(t[i].time_msc<fromMsc)
         continue;
      g_buf[k]=t[i];
      g_buf[k].flags=TICK_FLAG_BID|TICK_FLAG_ASK;
      k++;
     }
   return k;
  }

//--- build synthetic ticks from M1 OHLC (O-L-H-C for bull bars, O-H-L-C for bear bars)
int LoadSynthTicks(long fromMsc,long toMsc)
  {
   MqlRates r[];
   long f=fromMsc/1000;
   f-=f%60;
   int n=CopyRates(g_src,PERIOD_M1,(datetime)f,(datetime)((toMsc-1)/1000),r);
   if(n<=0)
      return 0;
   int K=(int)MathMax(InpSynthTicksPerBar,4);
   ArrayResize(g_buf,n*(K+6));
   int k=0;
   double pt=SymPoint();
   int dg=SymDigits();
   for(int i=0; i<n; i++)
     {
      double p[4];
      bool bull=(r[i].close>=r[i].open);
      p[0]=r[i].open;
      p[1]=(bull ? r[i].low : r[i].high);
      p[2]=(bull ? r[i].high : r[i].low);
      p[3]=r[i].close;
      double seg[3];
      double tot=0.0;
      for(int s=0; s<3; s++)
        {
         seg[s]=MathAbs(p[s+1]-p[s]);
         tot+=seg[s];
        }
      int steps[3];
      int total=1;
      for(int s=0; s<3; s++)
        {
         if(tot>0.0)
            steps[s]=(int)MathMax(1.0,MathRound((K-1)*seg[s]/tot));
         else
            steps[s]=1;
         total+=steps[s];
        }
      double sp=(r[i].spread>0 ? (double)r[i].spread : g_defSpread);
      long base=(long)r[i].time*1000;
      double dtStep=59000.0/(double)(total-1);
      int idx=0;
      //--- first point
      long msc=base;
      if(msc>=fromMsc)
        {
         g_buf[k].time=(datetime)(msc/1000);
         g_buf[k].time_msc=msc;
         g_buf[k].bid=NormalizeDouble(p[0],dg);
         g_buf[k].ask=NormalizeDouble(p[0]+sp*pt,dg);
         g_buf[k].last=0.0;
         g_buf[k].volume=0;
         g_buf[k].volume_real=0.0;
         g_buf[k].flags=TICK_FLAG_BID|TICK_FLAG_ASK;
         k++;
        }
      for(int s=0; s<3; s++)
        {
         for(int j=1; j<=steps[s]; j++)
           {
            idx++;
            double price=p[s]+(p[s+1]-p[s])*(double)j/(double)steps[s];
            msc=base+(long)MathRound(idx*dtStep);
            if(msc<fromMsc)
               continue;
            g_buf[k].time=(datetime)(msc/1000);
            g_buf[k].time_msc=msc;
            g_buf[k].bid=NormalizeDouble(price,dg);
            g_buf[k].ask=NormalizeDouble(price+sp*pt,dg);
            g_buf[k].last=0.0;
            g_buf[k].volume=0;
            g_buf[k].volume_real=0.0;
            g_buf[k].flags=TICK_FLAG_BID|TICK_FLAG_ASK;
            k++;
           }
        }
     }
   return k;
  }

//--- load the next window of ticks starting at fromMsc, skipping empty periods
bool LoadWindow(long fromMsc)
  {
   g_bufN=0;
   g_bufPos=0;
   long nowMsc=(long)TimeCurrent()*1000;
   long cur=fromMsc;
   for(int attempt=0; attempt<24*8; attempt++)
     {
      if(cur>nowMsc)
        {
         g_endOfData=true;
         g_bufEndMsc=cur;
         return false;
        }
      long to=cur+(long)InpWindowMinutes*60000;
      int n=0;
      if(InpUseRealTicks && g_realOk)
         n=LoadRealTicks(cur,to);
      if(n<=0)
        {
         n=LoadSynthTicks(cur,to);
         if(n>0 && InpUseRealTicks && g_realOk)
           {
            g_realMiss++;
            if(g_realMiss>=3)
              {
               g_realOk=false;
               SetMsg("No real ticks for this period - using synthetic M1 ticks");
              }
           }
        }
      else
         g_realMiss=0;
      cur=to;
      if(n>0)
        {
         g_bufN=n;
         g_bufEndMsc=to;
         return true;
        }
     }
   g_bufEndMsc=cur;
   return false;
  }

//+------------------------------------------------------------------+
//| v1.4: long higher-TF history (D1/W1/MN) left of the replay start  |
//+------------------------------------------------------------------+
//--- A custom symbol only stores M1 bars; MT5 builds every other timeframe from them.
//--- Loading 6 years of real M1 would be slow (and most brokers keep less M1 history),
//--- so the part older than the M1 window is written as ONE M1 bar per source H1 bar
//--- (and one per source D1 bar where H1 is missing). H1/H4/D1/W1/MN built from these
//--- bars have the correct OHLC; M1..M30 show only one bar per hour in that old part.
//--- Only bars that closed before the M1 window are used, so nothing from the future leaks.
int BuildHTFHistory(datetime m1First,MqlRates &out[])
  {
   ArrayResize(out,0);
   int years=InpHistoryYearsHTF;
   if(years<=0)
      return 0;
   if(years>15)
      years=15;
   datetime fromOld=(datetime)((long)m1First-(long)years*366*86400);
   if(fromOld>=m1First)
      return 0;
   MqlRates h1[],d1[];
   int nh=CopyRatesRetry(g_src,PERIOD_H1,fromOld,(datetime)((long)m1First-1),h1,5);
   if(nh<0)
      nh=0;
   datetime h1First=(nh>0 ? h1[0].time : m1First);
   int nd=0;
   if((long)h1First-(long)fromOld>7*86400)
     {
      nd=CopyRatesRetry(g_src,PERIOD_D1,fromOld,(datetime)((long)h1First-1),d1,5);
      if(nd<0)
         nd=0;
     }
   ArrayResize(out,nh+nd);
   int k=0;
   for(int i=0; i<nd; i++)
     {
      if((long)d1[i].time+86400>(long)h1First)
         break;
      out[k]=d1[i];
      k++;
     }
   for(int i=0; i<nh; i++)
     {
      if((long)h1[i].time+3600>(long)m1First)
         break;
      out[k]=h1[i];
      k++;
     }
   ArrayResize(out,k);
   return k;
  }

//--- write [older HTF bars] + [M1 bars] into the custom symbol (history already deleted)
bool WriteHistory(const MqlRates &m1[],int n,datetime to,int &nOld,datetime &oldFirst)
  {
   nOld=0;
   oldFirst=0;
   if(n<=0)
      return false;
   MqlRates old[];
   nOld=BuildHTFHistory(m1[0].time,old);
   if(nOld>0)
      oldFirst=old[0].time;
   MqlRates all[];
   ArrayResize(all,nOld+n);
   for(int i=0; i<nOld; i++)
      all[i]=old[i];
   for(int i=0; i<n; i++)
      all[nOld+i]=m1[i];
   ResetLastError();
   int rep=CustomRatesReplace(g_sym,all[0].time,to,all);
   if(rep<0)
     {
      SetMsg("CustomRatesReplace failed, error "+IntegerToString(GetLastError()));
      return false;
     }
   return true;
  }

//--- text for the panel: how far back the higher timeframes go
string HistNote(int nOld,datetime oldFirst)
  {
   if(InpHistoryYearsHTF<=0)
      return "";
   if(nOld<=0)
      return ", no older H1/D1 at broker";
   return ", HTF since "+TimeToString(oldFirst,TIME_DATE);
  }

//--- reset custom symbol history so that it ends right before 'start'
bool ReplayReset(datetime start)
  {
   g_ictEpoch++;
   g_playing=false;
   g_ff=false;
   g_pickMode=false;
   g_endOfData=false;
   g_realOk=true;
   g_realMiss=0;
   long st=(long)start;
   st-=st%60;
   start=(datetime)st;
   datetime from=(datetime)(st-(long)InpHistoryDays*86400);
   MqlRates r[];
   int n=CopyRatesRetry(g_src,PERIOD_M1,from,(datetime)(st-1),r);
   if(n<=0)
     {
      SetErr("No M1 history for "+g_src+" before "+TStr(start)+" (error "+IntegerToString(GetLastError())+"). Max bars = Unlimited?");
      return false;
     }
   CustomTicksDelete(g_sym,0,LONG_MAX);
   CustomRatesDelete(g_sym,(datetime)0,D'3000.01.01 00:00');
   int nOld=0;
   datetime oldFirst=0;
   if(!WriteHistory(r,n,(datetime)(st-1),nOld,oldFirst))
      return false;
   UpdateDefaultSpread();
   double sp=(r[n-1].spread>0 ? (double)r[n-1].spread : g_defSpread);
   g_bid=r[n-1].close;
   g_ask=NormalizeDouble(g_bid+sp*SymPoint(),SymDigits());
   g_simMsc=st*1000;
   g_batchN=0;
   ArrayResize(g_batch,0,20000);
   LoadWindow(g_simMsc);
   ChartSetInteger(0,CHART_AUTOSCROLL,true);
   ChartNavigate(0,CHART_END,0);
   ChartRedraw(0);
   g_histNote=HistNote(nOld,oldFirst);
   SetMsg("Replay "+g_src+" from "+TStr(start)+" ("+IntegerToString(n)+" M1"+g_histNote+")");
   return true;
  }

//--- click-to-pick: load history up to now so any candle can be clicked
bool PickBegin()
  {
   g_playing=false;
   g_ff=false;
   g_pickPrevMsc=g_simMsc;
   datetime now=TimeCurrent();
   datetime from=(datetime)((long)now-(long)InpPickDays*86400);
   MqlRates r[];
   int n=CopyRatesRetry(g_src,PERIOD_M1,from,now,r);
   if(n<=0)
     {
      SetMsg("Pick mode: no history");
      return false;
     }
   CustomTicksDelete(g_sym,0,LONG_MAX);
   CustomRatesDelete(g_sym,(datetime)0,D'3000.01.01 00:00');
   int nOld=0;
   datetime oldFirst=0;
   WriteHistory(r,n,now,nOld,oldFirst);
   g_pickMode=true;
   ChartSetInteger(0,CHART_AUTOSCROLL,false);
   ChartRedraw(0);
   SetMsg("PICK MODE: scroll and click a candle to start there (press Pick again to cancel)");
   return true;
  }

//--- batch handling
void AddBatch(const MqlTick &tk)
  {
   ArrayResize(g_batch,g_batchN+1,20000);
   g_batch[g_batchN]=tk;
   g_batchN++;
  }

void FlushBatch()
  {
   if(g_batchN<=0)
      return;
   ResetLastError();
   int r=CustomTicksAdd(g_sym,g_batch);
   if(r<0)
     {
      int err=GetLastError();
      int r2=CustomTicksReplace(g_sym,g_batch[0].time_msc,g_batch[g_batchN-1].time_msc,g_batch);
      if(r2<0)
         Print("[Replay] CustomTicksAdd failed, error ",err);
     }
   g_batchN=0;
   ArrayResize(g_batch,0,20000);
  }

//--- start a fast-forward to target time (msc)
void StartFF(long targetMsc)
  {
   if(targetMsc<=g_simMsc)
      return;
   g_playing=false;
   g_ff=true;
   g_ffTarget=targetMsc;
  }

//--- next bar boundary of tf after current sim time
long NextBarMsc(ENUM_TIMEFRAMES tf)
  {
   long sec=PeriodSeconds(tf);
   long t=g_simMsc/1000;
   return ((t/sec)+1)*sec*1000;
  }

//--- next occurrence of hour:00 server time after current sim time
long NextHourMsc(int hour)
  {
   long t=g_simMsc/1000;
   long day=t-(t%86400);
   long cand=day+(long)hour*3600;
   if(cand<=t)
      cand+=86400;
   //--- skip weekend days
   for(int i=0; i<4; i++)
     {
      MqlDateTime dt;
      TimeToStruct((datetime)cand,dt);
      if(dt.day_of_week==0 || dt.day_of_week==6)
         cand+=86400;
      else
         break;
     }
   return cand*1000;
  }

//--- main timer step: feed ticks according to speed / fast-forward
void FeedStep()
  {
   ulong nowMs=GetTickCount64();
   ulong dt=nowMs-g_lastTimerMs;
   g_lastTimerMs=nowMs;
   if(dt>500)
      dt=500;
   if(!(g_playing || g_ff) || g_pickMode)
      return;
   double spd=g_speeds[g_speedIdx];
   bool maxMode=(g_ff || spd<=0.0);
   long target=(maxMode ? LONG_MAX : g_simMsc+(long)((double)dt*spd));
   ulong t0=GetTickCount64();
   int cnt=0;
   while(true)
     {
      if(g_bufPos>=g_bufN)
        {
         if(!LoadWindow(g_bufEndMsc))
           {
            if(g_endOfData)
              {
               g_playing=false;
               g_ff=false;
               SetMsg("End of available data reached");
              }
            break;
           }
        }
      if(g_ff && g_simMsc>=g_ffTarget)
        {
         g_ff=false;
         SetMsg("Reached "+TStr(SimTime()));
         break;
        }
      if(!g_ff && g_buf[g_bufPos].time_msc>target)
        {
         long nextT=g_buf[g_bufPos].time_msc;
         if(!maxMode && nextT-g_simMsc>(long)InpGapSkipSec*1000)
            g_simMsc=nextT-1;           // skip idle gap (weekend, session break)
         else
            if(target>g_simMsc)
               g_simMsc=target;
         break;
        }
      MqlTick tk=g_buf[g_bufPos];
      g_bufPos++;
      g_bid=tk.bid;
      g_ask=tk.ask;
      g_simMsc=tk.time_msc;
      AddBatch(tk);
      EngineOnTick();
      cnt++;
      if((cnt & 255)==0 && GetTickCount64()-t0>150)
         break;
     }
   FlushBatch();
  }
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| start-time input: parsing and validation                          |
//+------------------------------------------------------------------+
//--- accepts 2024.03.15 | 2024.03.15 08:30 | 2024-03-15 | 2024/03/15 | 15.03.2024 | 15/03/2024 08:30[:ss]
//--- v1.4: server time by default; add "NY" at the end (2024.03.15 08:30 NY) for New York time
bool ParseUserTime(string s,datetime &t,string &err)
  {
   t=0;
   err="";
   StringToUpper(s);
   StringTrimLeft(s);
   StringTrimRight(s);
   bool ny=false;
   int L=StringLen(s);
   if(L>=2 && StringSubstr(s,L-2)=="NY")
     {
      ny=true;
      s=StringSubstr(s,0,L-2);
      StringTrimRight(s);
     }
   StringReplace(s,"/",".");
   StringReplace(s,"-",".");
   StringReplace(s,"T"," ");
   StringReplace(s,"\t"," ");
   while(StringReplace(s,"  "," ")>0)
     {
     }
   if(s=="")
     {
      err="Time field is empty. Type YYYY.MM.DD HH:MM";
      return false;
     }
   string dp[],tp[],parts[];
   int np=StringSplit(s,' ',parts);
   if(np<1 || np>2)
     {
      err="Cannot read '"+s+"'. Type YYYY.MM.DD HH:MM";
      return false;
     }
   if(StringSplit(parts[0],'.',dp)!=3)
     {
      err="Date '"+parts[0]+"' needs 3 parts. Type YYYY.MM.DD";
      return false;
     }
   int y=0,m=0,d=0;
   if(StringLen(dp[0])==4)
     {
      y=(int)StringToInteger(dp[0]);
      m=(int)StringToInteger(dp[1]);
      d=(int)StringToInteger(dp[2]);
     }
   else
      if(StringLen(dp[2])==4)
        {
         d=(int)StringToInteger(dp[0]);
         m=(int)StringToInteger(dp[1]);
         y=(int)StringToInteger(dp[2]);
        }
      else
        {
         err="Year must have 4 digits (e.g. 2024.03.15)";
         return false;
        }
   int hh=0,mi=0,ss=0;
   if(np==2 && parts[1]!="")
     {
      int nt=StringSplit(parts[1],':',tp);
      if(nt<2 || nt>3)
        {
         err="Time '"+parts[1]+"' must be HH:MM";
         return false;
        }
      hh=(int)StringToInteger(tp[0]);
      mi=(int)StringToInteger(tp[1]);
      if(nt==3)
         ss=(int)StringToInteger(tp[2]);
     }
   if(y<1990 || y>2100 || m<1 || m>12 || d<1 || d>31 || hh<0 || hh>23 || mi<0 || mi>59 || ss<0 || ss>59)
     {
      err="Invalid date/time '"+s+"'";
      return false;
     }
   MqlDateTime dt;
   dt.year=y;
   dt.mon=m;
   dt.day=d;
   dt.hour=hh;
   dt.min=mi;
   dt.sec=ss;
   dt.day_of_week=0;
   dt.day_of_year=0;
   t=StructToTime(dt);
   //--- reject 31.02 etc. (StructToTime rolls them over)
   MqlDateTime chk;
   TimeToStruct(t,chk);
   if(chk.day!=d || chk.mon!=m)
     {
      err="Date does not exist: "+parts[0];
      t=0;
      return false;
     }
   if(ny)
      t=TzNYToServer(g_tz,t);
   return true;
  }

//--- move a requested start into the available history; note explains any change
bool ResolveStart(datetime req,datetime &start,string &note)
  {
   note="";
   start=req;
   datetime now=TimeCurrent();
   if(req>=now)
     {
      note="Start "+TStr(req)+" is in the future (server time now "+TStr(now)+")";
      return false;
     }
   datetime first=(datetime)SeriesInfoInteger(g_src,PERIOD_M1,SERIES_FIRSTDATE);
   datetime srvFirst=(datetime)SeriesInfoInteger(g_src,PERIOD_M1,SERIES_SERVER_FIRSTDATE);
   datetime oldest=(srvFirst>0 && (first<=0 || srvFirst<first) ? srvFirst : first);
   if(oldest>0 && req<oldest+86400)
     {
      start=oldest+86400;
      note="No M1 history before "+TStr(oldest)+" - moved start to "+TStr(start);
     }
   //--- weekend / holiday / gap: move to the next existing M1 bar
   MqlRates r[];
   int n=CopyRatesRetry(g_src,PERIOD_M1,start,(datetime)((long)start+10*86400),r);
   if(n>0 && r[0].time>start+60)
     {
      note=(note=="" ? "" : note+"; ")+"no bars at "+TStr(start)+" (weekend/holiday) - moved to "+TStr(r[0].time);
      start=r[0].time;
     }
   else
      if(n<=0)
        {
         note="No M1 data for "+g_src+" around "+TStr(start)+". Set Tools>Options>Charts>Max bars = Unlimited and scroll an M1 chart of "+g_src+" back to load history";
         return false;
        }
   return true;
  }

//--- restart the replay at a server time (used by Start, backward Go-to and the jump buttons)
//--- v1.5: allowReset=true (Restart here, chart pick) + "Reset on restart" ON also resets the account
bool StartAtTime(datetime req,bool allowReset=false)
  {
   bool doReset=(allowReset && g_resetOnRestart);
   if(CountOpen()>0 && !doReset)
     {
      SetErr("Close all trades/orders before restarting (or use Reset acct)");
      return false;
     }
   datetime st;
   string note;
   if(!ResolveStart(req,st,note))
     {
      SetErr(note);
      return false;
     }
   string resetErr="";
   if(doReset)
     {
      if(!AccountReset("restart at "+TStr(st)))
         return false;
      if(g_msgErr)
         resetErr=g_msg;    // reset done, but the journal could not be archived
     }
   if(!ReplayReset(st))
     {
      g_msgErr=true;   // ReplayReset already set the reason
      return false;
     }
   g_startStr=TStr(st);
   g_ffStr=TStr(st+3600);
   g_overlayDirty=true;
   if(resetErr!="")
      SetErr(resetErr);
   else if(note!="")
      SetErr(note);   // started, but at an adjusted time: keep it visible
   else if(doReset)
      SetMsg("Account reset to "+Mn(g_balance)+" + restarted at "+TStr(st)+" - press PLAY");
   else
      SetMsg("Restarted at "+TStr(st)+" (NY "+TimeToString(TzServerToNY(g_tz,st),TIME_MINUTES)+")"+g_histNote+" - press PLAY");
   return true;
  }

//--- full "Start here" action with clear panel messages
bool StartFromText(string txt)
  {
   datetime req;
   string err;
   if(!ParseUserTime(txt,req,err))
     {
      SetErr(err);
      return false;
     }
   return StartAtTime(req,true);
  }
