//+------------------------------------------------------------------+
//| RP_Draw.mqh - on-chart ICT arrays and sessions / killzones        |
//+------------------------------------------------------------------+

color TfColor(int tfIdx)
  {
   switch(tfIdx)
     {
      case ICT_TF_M1:  return InpColM1;
      case ICT_TF_M5:  return InpColM5;
      case ICT_TF_M15: return InpColM15;
      case ICT_TF_M30: return InpColM30;
      case ICT_TF_H1:  return InpColH1;
      case ICT_TF_H4:  return InpColH4;
      case ICT_TF_D1:  return InpColD1;
      case ICT_TF_W1:  return InpColW1;
      case ICT_TF_MN:  return InpColMN;
     }
   return clrGray;
  }

//--- blend colour a towards b (w = weight of a)
color Blend(color a,color b,double w)
  {
   int ai=(int)a,bi=(int)b;
   int r=(int)MathRound((ai&0xFF)*w+(bi&0xFF)*(1.0-w));
   int g=(int)MathRound(((ai>>8)&0xFF)*w+((bi>>8)&0xFF)*(1.0-w));
   int bl=(int)MathRound(((ai>>16)&0xFF)*w+((bi>>16)&0xFF)*(1.0-w));
   return (color)(r|(g<<8)|(bl<<16));
  }

void DrawRect(long cid,string name,datetime t1,double p1,datetime t2,double p2,color c,bool fill,ENUM_LINE_STYLE st,int width)
  {
   ObjectCreate(cid,name,OBJ_RECTANGLE,0,t1,p1,t2,p2);
   ObjectSetInteger(cid,name,OBJPROP_COLOR,c);
   ObjectSetInteger(cid,name,OBJPROP_FILL,fill);
   ObjectSetInteger(cid,name,OBJPROP_BACK,true);
   ObjectSetInteger(cid,name,OBJPROP_STYLE,st);
   ObjectSetInteger(cid,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,name,OBJPROP_HIDDEN,true);
  }

void DrawSeg(long cid,string name,datetime t1,datetime t2,double p,color c,ENUM_LINE_STYLE st,int width)
  {
   ObjectCreate(cid,name,OBJ_TREND,0,t1,p,t2,p);
   ObjectSetInteger(cid,name,OBJPROP_COLOR,c);
   ObjectSetInteger(cid,name,OBJPROP_STYLE,st);
   ObjectSetInteger(cid,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(cid,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(cid,name,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(cid,name,OBJPROP_BACK,true);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,name,OBJPROP_HIDDEN,true);
  }

void DrawLbl(long cid,string name,datetime t,double p,string text,color c,ENUM_ANCHOR_POINT anchor)
  {
   ObjectCreate(cid,name,OBJ_TEXT,0,t,p);
   ObjectSetString(cid,name,OBJPROP_TEXT,text);
   ObjectSetString(cid,name,OBJPROP_FONT,"Arial Bold");
   ObjectSetInteger(cid,name,OBJPROP_COLOR,c);
   ObjectSetInteger(cid,name,OBJPROP_FONTSIZE,(InpArrayLabelSize<6 ? 6 : InpArrayLabelSize));
   ObjectSetInteger(cid,name,OBJPROP_ANCHOR,anchor);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,name,OBJPROP_HIDDEN,true);
  }

bool AnyVisInTf(int tf)
  {
   for(int k=0; k<ICT_KINDS; k++)
      if(g_vis[k][tf] && IctCellValid(k,tf))
         return true;
   return false;
  }

int BarsForTf(int tf)
  {
   if(tf==ICT_TF_M1)
      return ClampInt(InpIctBarsM1,50,3000);
   if(tf==ICT_TF_M5)
      return ClampInt(InpIctBarsM5,50,3000);
   if(tf<=ICT_TF_H4)
      return InpIctBars;
   if(tf==ICT_TF_D1)
      return (int)MathMin(InpIctBars,250);
   if(tf==ICT_TF_W1)
      return 150;
   return 120;
  }

//--- per-timeframe detection cache (v1.3): a TF is re-scanned only when its forming bar
//--- changed (new bar, new high/low), its enabled types changed, or the replay was reset
struct SIctTfCache
  {
   SIctArray         items[];
   bool              valid;
   long              epoch;
   datetime          barTime;
   double            barHi;
   double            barLo;
   int               nBars;
   string            mask;
  };
SIctTfCache g_ictCache[ICT_NTF];

void IctCacheInvalidate()
  {
   for(int t=0; t<ICT_NTF; t++)
     {
      g_ictCache[t].valid=false;
      ArrayResize(g_ictCache[t].items,0);
     }
  }

//--- returns true when the TF was (re)scanned, false when the cached result was still current
bool IctCacheUpdate(int tf)
  {
   string mask="";
   bool want[ICT_KINDS];
   for(int k=0; k<ICT_KINDS; k++)
     {
      want[k]=(g_vis[k][tf] && IctCellValid(k,tf));
      mask+=(want[k] ? "1" : "0");
     }
   ENUM_TIMEFRAMES ptf=IctTf(tf);
   //--- cheap key: the forming bar of the replay symbol (no history copy needed)
   MqlRates cur[];
   datetime bt=0;
   double bh=0.0,bl=0.0;
   if(CopyRates(g_sym,ptf,0,1,cur)==1)
     {
      bt=cur[0].time;
      bh=cur[0].high;
      bl=cur[0].low;
     }
   if(g_ictCache[tf].valid && g_ictCache[tf].epoch==g_ictEpoch && g_ictCache[tf].mask==mask &&
      g_ictCache[tf].barTime==bt && g_ictCache[tf].barHi==bh && g_ictCache[tf].barLo==bl && bt>0)
      return false;
   ArrayResize(g_ictCache[tf].items,0);
   g_ictCache[tf].valid=true;
   g_ictCache[tf].epoch=g_ictEpoch;
   g_ictCache[tf].mask=mask;
   g_ictCache[tf].barTime=bt;
   g_ictCache[tf].barHi=bh;
   g_ictCache[tf].barLo=bl;
   MqlRates r[];
   int n=GetReplayRates(ptf,BarsForTf(tf),r);
   g_ictCache[tf].nBars=n;
   if(n>=10)
      IctDetectAll(r,n,tf,want,g_ictParams,g_ictCache[tf].items);
   return true;
  }

//--- M1/M5 arrays are drawn only on charts up to InpLowTfArraysMaxChart (they are noise on H4+)
bool TfDrawnOnChart(int tf,long cid)
  {
   if(tf!=ICT_TF_M1 && tf!=ICT_TF_M5)
      return true;
   return (PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(cid))<=PeriodSeconds(InpLowTfArraysMaxChart));
  }

//--- detect + draw arrays on every replay chart
void DrawArraysAll()
  {
   long ids[];
   int nc=ReplayCharts(ids);
   for(int c=0; c<nc; c++)
      ObjectsDeleteAll(ids[c],"RP_A_");
   if(!g_drawArrays)
     {
      for(int c=0; c<nc; c++)
         ChartRedraw(ids[c]);
      return;
     }
   SIctArray list[];
   for(int tf=0; tf<ICT_NTF; tf++)
     {
      if(!AnyVisInTf(tf))
         continue;
      IctCacheUpdate(tf);
      int nc0=ArraySize(g_ictCache[tf].items);
      int base0=ArraySize(list);
      ArrayResize(list,base0+nc0);
      for(int j=0; j<nc0; j++)
         list[base0+j]=g_ictCache[tf].items[j];
     }
   int na=ArraySize(list);
   datetime sim=SimTime();
   for(int c=0; c<nc; c++)
     {
      long cid=ids[c];
      color bg=(color)ChartGetInteger(cid,CHART_COLOR_BACKGROUND);
      datetime future=(datetime)((long)sim+(long)PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(cid))*InpExtendBars);
      int shown[ICT_KINDS][ICT_NTF];
      int shownInv[ICT_KINDS][ICT_NTF];
      for(int a=0; a<ICT_KINDS; a++)
         for(int b=0; b<ICT_NTF; b++)
           {
            shown[a][b]=0;
            shownInv[a][b]=0;
           }
      for(int i=na-1; i>=0; i--)
        {
         int k=list[i].kind;
         int tf=list[i].tfIdx;
         if(!TfDrawnOnChart(tf,cid))
            continue;
         bool inv=(list[i].state==ICT_INVALID);
         bool level=(k==ICT_EQ || k==ICT_PDHL || k==ICT_PWHL || k==ICT_PMHL);
         bool keyLevel=(k==ICT_PDHL || k==ICT_PWHL || k==ICT_PMHL);
         //--- mitigated / invalidated arrays are hidden unless "Mitigated: SHOWN"
         //--- (previous day/week/month highs-lows are always kept, swept ones dotted)
         if(!g_showOld && !keyLevel && list[i].state!=ICT_ACTIVE)
            continue;
         if(inv)
           {
            if(shownInv[k][tf]>=InpIctMaxInvalid)
               continue;
            shownInv[k][tf]++;
           }
         else
           {
            if(shown[k][tf]>=g_maxPer)
               continue;
            shown[k][tf]++;
           }
         color base=TfColor(tf);
         string nm="RP_A_"+IntegerToString(i)+"_"+IntegerToString(k)+"_"+IntegerToString(tf);
         datetime t2=(list[i].tEnd>0 ? list[i].tEnd : future);
         string lbl=IctLabel(list[i]);
         if(list[i].state==ICT_MITIGATED)
            lbl+=(list[i].tEnd>0 ? " swept" : " mit");
         if(inv)
            lbl+=" inv";
         if(level)
           {
            color lc=(list[i].tEnd>0 ? Blend(base,bg,0.45) : base);
            DrawSeg(cid,nm,list[i].t1,t2,list[i].hi,lc,(list[i].tEnd>0 ? STYLE_DOT : STYLE_SOLID),(list[i].tEnd>0 ? 1 : 2));
            DrawLbl(cid,nm+"_t",t2,list[i].hi,lbl,lc,(list[i].dir<0 ? ANCHOR_RIGHT_LOWER : ANCHOR_RIGHT_UPPER));
            continue;
           }
         if(k==ICT_PDZ)
           {
            color pc=Blend(base,bg,0.6);
            DrawRect(cid,nm,list[i].t1,list[i].hi,t2,list[i].lo,pc,false,STYLE_DOT,1);
            DrawSeg(cid,nm+"_eq",list[i].t1,t2,list[i].eq,pc,STYLE_DASHDOT,1);
            DrawLbl(cid,nm+"_t",t2,list[i].eq,lbl+" "+IctTfName(tf)+" range",pc,ANCHOR_RIGHT_LOWER);
            continue;
           }
         color fc=base;
         bool fill=true;
         ENUM_LINE_STYLE st=STYLE_SOLID;
         if(inv)
           {
            fc=Blend(base,bg,0.45);
            fill=false;
            st=STYLE_DOT;
           }
         else
            if(list[i].state==ICT_MITIGATED)
               fc=Blend(base,bg,0.16);
            else
               fc=Blend(base,bg,0.40);
         DrawRect(cid,nm,list[i].t1,list[i].hi,t2,list[i].lo,fc,fill,st,1);
         //--- outline in the full TF colour so the box edges are clear
         if(fill)
            DrawRect(cid,nm+"_o",list[i].t1,list[i].hi,t2,list[i].lo,(list[i].state==ICT_MITIGATED ? Blend(base,bg,0.5) : base),false,STYLE_SOLID,1);
         //--- label at the right end (near the current bar), coloured with the TF colour
         DrawLbl(cid,nm+"_t",t2,list[i].hi,lbl,base,ANCHOR_RIGHT_LOWER);
        }
      ChartRedraw(cid);
     }
  }

//+------------------------------------------------------------------+
//| sessions / killzones                                              |
//+------------------------------------------------------------------+
void InitSessions()
  {
   string specs[RP_NSESS];
   specs[0]=InpSessAsia;
   specs[1]=InpSessLondon;
   specs[2]=InpSessNY;
   specs[3]=InpKzAsia;
   specs[4]=InpKzLondon;
   specs[5]=InpKzNYAM;
   specs[6]=InpKzNYLunch;
   specs[7]=InpKzNYPM;
   specs[8]=InpKzLondonClose;
   specs[9]=InpSbLondon;
   specs[10]=InpSbAM;
   specs[11]=InpSbPM;
   specs[12]="00:00-00:00";
   specs[13]="08:30-08:30";
   string names[RP_NSESS]= {"Asia","London","New York","Asian KZ","London KZ","NY AM KZ","NY Lunch","NY PM KZ",
                            "London Close","SB London","SB AM","SB PM","Midnight Open","08:30 Open"
                           };
   color cols[RP_NSESS];
   cols[0]=InpColAsia;
   cols[1]=InpColLondon;
   cols[2]=InpColNY;
   cols[3]=InpColKzAsia;
   cols[4]=InpColKzLondon;
   cols[5]=InpColKzNYAM;
   cols[6]=InpColKzLunch;
   cols[7]=InpColKzNYPM;
   cols[8]=InpColKzLClose;
   cols[9]=InpColSB;
   cols[10]=InpColSB;
   cols[11]=InpColSB;
   cols[12]=InpColMidnight;
   cols[13]=InpCol0830;
   for(int i=0; i<RP_NSESS; i++)
     {
      g_sess[i].name=names[i];
      g_sess[i].clr=cols[i];
      g_sess[i].style=(i<3 ? SESS_FILL : (i<9 ? SESS_BORDER : (i<12 ? SESS_DOTTED : SESS_LINE)));
      int s=0,e=0;
      if(!SessParse(specs[i],s,e))
        {
         Print("[Replay] bad session spec '",specs[i],"' for ",names[i]);
         s=0;
         e=0;
        }
      g_sess[i].startMin=s;
      g_sess[i].endMin=e;
     }
   //--- timezone
   if(InpServerTZMode==0)
      TzAutoDetect(g_tz);
   else
     {
      g_tz.winterOffset=InpServerWinterGMT;
      g_tz.dstMode=(InpServerTZMode==1 ? TZ_DST_US : (InpServerTZMode==2 ? TZ_DST_EU : TZ_DST_NONE));
     }
  }

void DrawSessionsAll()
  {
   long ids[];
   int nc=ReplayCharts(ids);
   for(int c=0; c<nc; c++)
      ObjectsDeleteAll(ids[c],"RP_S_");
   bool any=false;
   for(int i=0; i<RP_NSESS; i++)
      if(g_sessOn[i])
         any=true;
   if(!any)
     {
      for(int c=0; c<nc; c++)
         ChartRedraw(ids[c]);
      return;
     }
   datetime sim=SimTime();
   datetime nyNow=TzServerToNY(g_tz,sim);
   long nyDay0=(long)nyNow-((long)nyNow%86400);
   color bg=(color)ChartGetInteger(0,CHART_COLOR_BACKGROUND);
   for(int d=0; d<InpSessionDays+1; d++)
     {
      datetime nyDay=(datetime)(nyDay0-(long)d*86400);
      for(int i=0; i<RP_NSESS; i++)
        {
         if(!g_sessOn[i])
            continue;
         datetime s1,s2;
         SessWindowServer(g_tz,g_sess[i],nyDay,s1,s2);
         if(s1>sim)
            continue;
         datetime e=(s2<sim ? s2 : sim);
         MqlRates r[];
         int n=CopyRates(g_sym,PERIOD_M1,s1,(datetime)((long)e-1),r);
         if(n<=0)
            continue;
         string nm="RP_S_"+IntegerToString(d)+"_"+IntegerToString(i);
         color c0=g_sess[i].clr;
         if(g_sess[i].style==SESS_LINE)
           {
            double op=r[0].open;
            datetime lineEnd=(s2<sim ? s2 : sim);
            for(int c=0; c<nc; c++)
              {
               DrawSeg(ids[c],nm,s1,lineEnd,op,c0,STYLE_DASH,1);
               DrawLbl(ids[c],nm+"_t",s1,op,g_sess[i].name,c0,ANCHOR_LEFT_LOWER);
              }
            continue;
           }
         double hi=-DBL_MAX,lo=DBL_MAX;
         for(int k=0; k<n; k++)
           {
            hi=MathMax(hi,r[k].high);
            lo=MathMin(lo,r[k].low);
           }
         for(int c=0; c<nc; c++)
           {
            if(g_sess[i].style==SESS_FILL)
               DrawRect(ids[c],nm,s1,hi,s2,lo,Blend(c0,bg,0.22),true,STYLE_SOLID,1);
            else
               DrawRect(ids[c],nm,s1,hi,s2,lo,c0,false,(g_sess[i].style==SESS_DOTTED ? STYLE_DOT : STYLE_SOLID),1);
            DrawLbl(ids[c],nm+"_t",s1,hi,g_sess[i].name,c0,ANCHOR_LEFT_LOWER);
           }
        }
     }
   for(int c=0; c<nc; c++)
      ChartRedraw(ids[c]);
  }

//--- called from the timer: redraw overlays when sim time moved (throttled) or settings changed
void OverlayStep(bool force)
  {
   ulong now=GetTickCount64();
   if(!force && !g_overlayDirty)
     {
      if(g_simMsc==g_lastOverlaySim)
         return;
      if(now-g_lastOverlayMs<(ulong)InpOverlayRefreshMs)
         return;
     }
   g_overlayDirty=false;
   g_lastOverlayMs=now;
   g_lastOverlaySim=g_simMsc;
   DrawSessionsAll();
   DrawNYWindows();
   DrawArraysAll();
   RuNewsDraw();          // v1.9: red news bands on the chart (spec 1.6)
   if(force)
      MiniStep(true);
  }
//+------------------------------------------------------------------+
