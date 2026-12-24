//+------------------------------------------------------------------+
//| RP_Extras.mqh - higher/lower TF mini candles and NY day windows   |
//+------------------------------------------------------------------+

//--- timeframe ladder used for "one TF higher / one TF lower"
#define RP_NLADDER 9
ENUM_TIMEFRAMES g_ladder[RP_NLADDER]= {PERIOD_M1,PERIOD_M5,PERIOD_M15,PERIOD_M30,PERIOD_H1,PERIOD_H4,PERIOD_D1,PERIOD_W1,PERIOD_MN1};

//--- index of the ladder step equal to (or just below) tf
int LadderIndex(ENUM_TIMEFRAMES tf)
  {
   int sec=PeriodSeconds(tf);
   int best=0;
   for(int i=0; i<RP_NLADDER; i++)
      if(PeriodSeconds(g_ladder[i])<=sec)
         best=i;
   return best;
  }

//--- higher / lower neighbour of a chart timeframe (PERIOD_CURRENT = none)
ENUM_TIMEFRAMES LadderHigher(ENUM_TIMEFRAMES tf)
  {
   int i=LadderIndex(tf);
   if(PeriodSeconds(g_ladder[i])<PeriodSeconds(tf))
      return (i+1<RP_NLADDER ? g_ladder[i+1] : PERIOD_CURRENT);   // e.g. M20 -> M30
   return (i+1<RP_NLADDER ? g_ladder[i+1] : PERIOD_CURRENT);
  }

ENUM_TIMEFRAMES LadderLower(ENUM_TIMEFRAMES tf)
  {
   int i=LadderIndex(tf);
   if(PeriodSeconds(g_ladder[i])<PeriodSeconds(tf))
      return g_ladder[i];                                 // e.g. M20 -> M15
   return (i>0 ? g_ladder[i-1] : PERIOD_CURRENT);
  }

string LeftText(long sec)
  {
   if(sec<0)
      sec=0;
   if(sec>=86400)
      return IntegerToString(sec/86400)+"d "+IntegerToString((sec%86400)/3600)+"h";
   if(sec>=3600)
      return IntegerToString(sec/3600)+"h "+IntegerToString((sec%3600)/60)+"m";
   return IntegerToString(sec/60)+"m "+IntegerToString(sec%60)+"s";
  }

//--- v1.4: draw the forming candle of tf as a body of nb chart slots starting at tLeft.
//--- The label (TF + time left) is right-aligned to the candle so it never runs past the right edge.
//--- returns the time of the candle's right edge
//--- v1.6: price units per screen pixel of a chart (0 = unknown)
double MiniPricePerPx(long cid)
  {
   double pmax=ChartGetDouble(cid,CHART_PRICE_MAX,0);
   double pmin=ChartGetDouble(cid,CHART_PRICE_MIN,0);
   int h=(int)ChartGetInteger(cid,CHART_HEIGHT_IN_PIXELS,0);
   if(h<=0 || pmax<=pmin)
      return 0.0;
   return (pmax-pmin)/(double)h;
  }

//--- v1.6: one small text line of the mini-candle label
void MiniText(long cid,string name,datetime t,double price,string text,bool bold,ENUM_ANCHOR_POINT anchor)
  {
   ObjectCreate(cid,name,OBJ_TEXT,0,t,price);
   ObjectSetString(cid,name,OBJPROP_TEXT,text);
   ObjectSetString(cid,name,OBJPROP_FONT,(bold ? "Arial Bold" : "Arial"));
   ObjectSetInteger(cid,name,OBJPROP_FONTSIZE,MathMax(5,MathMin(14,InpMiniLabelSize)));
   ObjectSetInteger(cid,name,OBJPROP_COLOR,(bold ? clrWhite : clrSilver));
   ObjectSetInteger(cid,name,OBJPROP_ANCHOR,anchor);
   ObjectSetInteger(cid,name,OBJPROP_BACK,false);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,name,OBJPROP_HIDDEN,true);
  }

//--- above = label above the candle high (higher TF), else below the low (lower TF)
datetime MiniGroup(long cid,string tag,ENUM_TIMEFRAMES tf,datetime tLeft,int nb,int chartSec,bool above)
  {
   MqlRates r[];
   int n=GetReplayRates(tf,g_miniN+1,r);   // +1: never ask CopyRates for 0 closed bars
   if(n<=0)
      return tLeft;
   int i=n-1;                                // the forming candle
   bool bull=(r[i].close>=r[i].open);
   color c=(bull ? InpMiniBull : InpMiniBear);
   string nm="RP_M_"+tag+"0";
   datetime b1=tLeft;
   datetime b2=(datetime)((long)tLeft+(long)nb*chartSec);
   datetime mid=(datetime)((long)tLeft+(long)(nb/2)*chartSec);
   double top=MathMax(r[i].open,r[i].close);
   double bot=MathMin(r[i].open,r[i].close);
   if(top-bot<SymPoint())
      top=bot+SymPoint();
   //--- wick
   ObjectCreate(cid,nm+"w",OBJ_TREND,0,mid,r[i].high,mid,r[i].low);
   ObjectSetInteger(cid,nm+"w",OBJPROP_COLOR,c);
   ObjectSetInteger(cid,nm+"w",OBJPROP_WIDTH,1);
   ObjectSetInteger(cid,nm+"w",OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(cid,nm+"w",OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(cid,nm+"w",OBJPROP_BACK,false);
   ObjectSetInteger(cid,nm+"w",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,nm+"w",OBJPROP_HIDDEN,true);
   //--- body: the forming candle as a thick outline
   ObjectCreate(cid,nm+"b",OBJ_RECTANGLE,0,b1,top,b2,bot);
   ObjectSetInteger(cid,nm+"b",OBJPROP_COLOR,c);
   ObjectSetInteger(cid,nm+"b",OBJPROP_FILL,false);
   ObjectSetInteger(cid,nm+"b",OBJPROP_WIDTH,2);
   ObjectSetInteger(cid,nm+"b",OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(cid,nm+"b",OBJPROP_BACK,false);
   ObjectSetInteger(cid,nm+"b",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,nm+"b",OBJPROP_HIDDEN,true);
   //--- v1.6 label: two short lines (TF, time left), small font, kept off the candle by a pixel gap:
   //--- higher TF above its high, lower TF below its low. Right-aligned to the candle so the
   //--- text grows away from the other group (no overlap with either candle).
   string l1=TfName(tf);
   string l2=(tf!=PERIOD_MN1 ? LeftText((long)r[i].time+PeriodSeconds(tf)-(long)SimTime()) : "");
   int fs=MathMax(5,MathMin(14,InpMiniLabelSize));
   TextSetFont("Arial",-fs*10,0);
   uint tw=0,th=0;
   if(!TextGetSize("Ag",tw,th) || th==0)
      th=(uint)(fs*2);
   double ppp=MiniPricePerPx(cid);
   double gap=ppp*MathMax(0,InpMiniLabelGapPx);
   double line=ppp*(double)th;
   if(above)
     {
      double p0=r[i].high+gap;
      if(l2!="")
        {
         MiniText(cid,"RP_M_"+tag+"L2",b2,p0,l2,false,ANCHOR_RIGHT_LOWER);
         p0+=line;
        }
      MiniText(cid,"RP_M_"+tag+"L",b2,p0,l1,true,ANCHOR_RIGHT_LOWER);
     }
   else
     {
      double p0=r[i].low-gap;
      MiniText(cid,"RP_M_"+tag+"L",b2,p0,l1,true,ANCHOR_RIGHT_UPPER);
      if(l2!="")
         MiniText(cid,"RP_M_"+tag+"L2",b2,p0-line,l2,false,ANCHOR_RIGHT_UPPER);
     }
   return b2;
  }

//--- time of the right edge of the visible chart area (inside the price scale), 0 = unknown
datetime ChartRightEdgeTime(long cid,int padPx)
  {
   int w=(int)ChartGetInteger(cid,CHART_WIDTH_IN_PIXELS,0);
   int h=(int)ChartGetInteger(cid,CHART_HEIGHT_IN_PIXELS,0);
   if(w<50 || h<20)
      return 0;
   int x=w-1-MathMax(0,padPx);
   if(x<10)
      return 0;
   int sub=0;
   datetime t=0;
   double p=0.0;
   if(!ChartXYToTimePrice(cid,x,h/2,sub,t,p))
      return 0;
   return t;
  }

void MiniDrawChart(long cid)
  {
   ObjectsDeleteAll(cid,"RP_M_");
   if(!g_miniHi && !g_miniLo)
      return;
   ENUM_TIMEFRAMES ctf=(ENUM_TIMEFRAMES)ChartPeriod(cid);
   int chartSec=PeriodSeconds(ctf);
   MqlRates last[];
   if(CopyRates(g_sym,ctf,0,1,last)!=1)
      return;
   ENUM_TIMEFRAMES lo=(g_miniLo ? LadderLower(ctf) : PERIOD_CURRENT);
   ENUM_TIMEFRAMES hi=(g_miniHi ? LadderHigher(ctf) : PERIOD_CURRENT);
   int groups=(lo!=PERIOD_CURRENT ? 1 : 0)+(hi!=PERIOD_CURRENT ? 1 : 0);
   if(groups==0)
      return;
   //--- sizes in chart slots: candle body about 12 px (at least 2 slots), gap about 30 px
   int scale=(int)ChartGetInteger(cid,CHART_SCALE,0);
   int barPx=1;
   for(int k=0; k<scale && k<6; k++)
      barPx*=2;
   int nb=(int)MathMax(2,MathCeil(12.0/barPx));
   if(nb%2==1)
      nb++;
   int gap=(int)MathMax(1,MathCeil(30.0/barPx));
   int need=groups*nb+(groups-1)*gap;
   //--- anchor to the right edge of the visible chart (recomputed on zoom / scroll / resize)
   datetime minLeft=(datetime)((long)last[0].time+(long)2*chartSec);
   datetime tLeft=0;
   datetime tR=ChartRightEdgeTime(cid,InpMiniRightPadPx);
   if(tR>0)
     {
      long slotR=((long)tR/chartSec)*chartSec;   // snap to a chart slot
      tLeft=(datetime)(slotR-(long)need*chartSec);
     }
   //--- right edge unknown, or not enough free space right of the current bar: old placement
   if(tLeft<minLeft)
      tLeft=(datetime)((long)last[0].time+(long)MathMax(2,InpMiniOffsetBars)*chartSec);
   //--- lower TF first (closer to price), then higher TF at the right edge
   datetime t=tLeft;
   if(lo!=PERIOD_CURRENT)
      t=(datetime)((long)MiniGroup(cid,"L",lo,t,nb,chartSec,false)+(long)gap*chartSec);
   if(hi!=PERIOD_CURRENT)
      MiniGroup(cid,"H",hi,t,nb,chartSec,true);
  }

//--- v1.4: true when a replay chart was zoomed, scrolled or resized since the last draw
bool MiniGeometryChanged()
  {
   if(!g_miniHi && !g_miniLo)
      return false;
   long ids[];
   int n=ReplayCharts(ids);
   long sig=0;
   for(int i=0; i<n; i++)
     {
      sig=sig*31+ChartGetInteger(ids[i],CHART_WIDTH_IN_PIXELS,0);
      sig=sig*31+ChartGetInteger(ids[i],CHART_HEIGHT_IN_PIXELS,0);
      sig=sig*31+ChartGetInteger(ids[i],CHART_SCALE,0);
      sig=sig*31+ChartGetInteger(ids[i],CHART_FIRST_VISIBLE_BAR,0);
      sig=sig*31+(long)ChartPeriod(ids[i]);
     }
   if(sig==g_miniSig)
      return false;
   g_miniSig=sig;
   return true;
  }

//--- redraw mini candles when the replay moved (or forced)
void MiniStep(bool force)
  {
   if(!force && g_simMsc==g_lastMiniSim)
      return;
   g_lastMiniSim=g_simMsc;
   long ids[];
   int n=ReplayCharts(ids);
   for(int i=0; i<n; i++)
     {
      MiniDrawChart(ids[i]);
      ChartRedraw(ids[i]);
     }
  }

//--- chart right margin: wider while mini candles are on
void MiniApplyShift()
  {
   long ids[];
   int n=ReplayCharts(ids);
   double pct=((g_miniHi || g_miniLo) ? (double)MathMax(10,MathMin(50,InpMiniShiftPct)) : 10.0);
   for(int i=0; i<n; i++)
     {
      ChartSetInteger(ids[i],CHART_SHIFT,true);
      ChartSetDouble(ids[i],CHART_SHIFT_SIZE,pct);
     }
  }

//+------------------------------------------------------------------+
//| NY windows of the current replay day                              |
//+------------------------------------------------------------------+
string NYWinSpec(int w)  { return (w==0 ? InpNYWin1 : InpNYWin2); }
color  NYWinColor(int w) { return (w==0 ? InpColNYWin1 : InpColNYWin2); }

//--- spec 1.2: the two trading windows are named London and New York
string NYWinName(int w)
  {
   return (w==0 ? "London" : "New York");
  }

string NYWinTitle(int w)
  {
   return NYWinName(w)+" "+NYWinSpec(w);
  }

//--- v1.4: only two vertical dotted lines per window (start / end) for the current NY day.
//--- No box, no range, no text on the chart (the line tooltip still names the window).
void DrawNYWindows()
  {
   long ids[];
   int nc=ReplayCharts(ids);
   for(int c=0; c<nc; c++)
      ObjectsDeleteAll(ids[c],"RP_W_");
   if(!g_nyWinOn[0] && !g_nyWinOn[1])
      return;
   datetime sim=SimTime();
   datetime nyNow=TzServerToNY(g_tz,sim);
   MqlDateTime dt;
   TimeToStruct(nyNow,dt);
   if(dt.day_of_week==0 || dt.day_of_week==6)
      return;                                  // no windows on a weekend day
   datetime nyDay=(datetime)((long)nyNow-((long)nyNow%86400));
   for(int w=0; w<2; w++)
     {
      if(!g_nyWinOn[w])
         continue;
      int sm=0,em=0;
      if(!SessParse(NYWinSpec(w),sm,em) || sm==em)
         continue;
      SSessDef d;
      d.name=NYWinTitle(w);
      d.startMin=sm;
      d.endMin=em;
      d.clr=NYWinColor(w);
      d.style=SESS_BORDER;
      datetime s1,s2;
      SessWindowServer(g_tz,d,nyDay,s1,s2);
      string nm="RP_W_"+IntegerToString(w);
      //--- time markers only: they are drawn all day, also before the window starts
      for(int c=0; c<nc; c++)
        {
         string v[2];
         v[0]=nm+"_vs";
         v[1]=nm+"_ve";
         ObjectCreate(ids[c],v[0],OBJ_VLINE,0,s1,0);
         ObjectCreate(ids[c],v[1],OBJ_VLINE,0,s2,0);
         for(int k=0; k<2; k++)
           {
            ObjectSetInteger(ids[c],v[k],OBJPROP_COLOR,d.clr);
            ObjectSetInteger(ids[c],v[k],OBJPROP_STYLE,InpNYWinStyle);
            ObjectSetInteger(ids[c],v[k],OBJPROP_WIDTH,1);
            ObjectSetInteger(ids[c],v[k],OBJPROP_BACK,true);
            ObjectSetInteger(ids[c],v[k],OBJPROP_SELECTABLE,false);
            ObjectSetInteger(ids[c],v[k],OBJPROP_HIDDEN,true);
            ObjectSetString(ids[c],v[k],OBJPROP_TEXT,"");
            ObjectSetString(ids[c],v[k],OBJPROP_TOOLTIP,d.name+(k==0 ? " start" : " end"));
           }
        }
     }
  }
//+------------------------------------------------------------------+
