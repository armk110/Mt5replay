//+------------------------------------------------------------------+
//| RP_Analysis.mqh - replay-safe rates + market snapshot for journal |
//+------------------------------------------------------------------+

//--- rates of tf ending at the current replay moment (no future data).
//--- closed bars come from the source symbol (full history), the forming
//--- bar comes from the custom replay symbol.
int GetReplayRates(ENUM_TIMEFRAMES tf,int count,MqlRates &out[])
  {
   ArraySetAsSeries(out,false);
   ArrayResize(out,0);
   datetime sim=SimTime();
   MqlRates cur[];
   int nc=CopyRates(g_sym,tf,0,1,cur);
   if(nc==1 && cur[0].time<=sim)
     {
      MqlRates hist[];
      int nh=CopyRates(g_src,tf,(datetime)((long)cur[0].time-1),count-1,hist);
      if(nh<0)
         nh=0;
      ArrayResize(out,nh+1);
      for(int i=0; i<nh; i++)
         out[i]=hist[i];
      out[nh]=cur[0];
      return nh+1;
     }
   int n=CopyRates(g_src,tf,(datetime)((long)sim-PeriodSeconds(tf)),count,out);
   return (n<0 ? 0 : n);
  }

string EmaBias(const MqlRates &r[],int n,int period)
  {
   if(n<period+10)
      return "NA";
   double a=2.0/(period+1.0);
   double ema=r[0].close;
   double emaPrev=ema;
   for(int i=1; i<=n-2; i++)
     {
      ema=a*r[i].close+(1.0-a)*ema;
      if(i==n-7)
         emaPrev=ema;
     }
   double c=r[n-2].close;
   if(c>ema && ema>emaPrev)
      return "UP";
   if(c<ema && ema<emaPrev)
      return "DOWN";
   return "RANGE";
  }

//--- most recent fractal(2) swings on closed bars; returns count found
int RecentSwings(const MqlRates &r[],int n,bool highs,double &v1,double &v2)
  {
   int found=0;
   v1=0.0;
   v2=0.0;
   for(int i=n-4; i>=2; i--)
     {
      bool sw;
      if(highs)
         sw=(r[i].high>r[i-1].high && r[i].high>r[i-2].high && r[i].high>=r[i+1].high && r[i].high>=r[i+2].high);
      else
         sw=(r[i].low<r[i-1].low && r[i].low<r[i-2].low && r[i].low<=r[i+1].low && r[i].low<=r[i+2].low);
      if(!sw)
         continue;
      double v=(highs ? r[i].high : r[i].low);
      if(found==0)
         v1=v;
      else
         v2=v;
      found++;
      if(found>=2)
         break;
     }
   return found;
  }

string StructBias(const MqlRates &r[],int n)
  {
   double h1,h2,l1,l2;
   if(RecentSwings(r,n,true,h1,h2)<2 || RecentSwings(r,n,false,l1,l2)<2)
      return "NA";
   if(h1>h2 && l1>l2)
      return "BULL";
   if(h1<h2 && l1<l2)
      return "BEAR";
   return "MIXED";
  }

double Rsi(const MqlRates &r[],int n,int period)
  {
   if(n<period*3)
      return 50.0;
   double g=0.0,l=0.0;
   int start=(int)MathMax(1,n-1-period*8);
   for(int i=start; i<start+period; i++)
     {
      double d=r[i].close-r[i-1].close;
      if(d>0)
         g+=d;
      else
         l-=d;
     }
   g/=period;
   l/=period;
   for(int i=start+period; i<=n-2; i++)
     {
      double d=r[i].close-r[i-1].close;
      g=(g*(period-1)+(d>0 ? d : 0.0))/period;
      l=(l*(period-1)+(d<0 ? -d : 0.0))/period;
     }
   if(l<=0.0)
      return 100.0;
   return 100.0-100.0/(1.0+g/l);
  }

//--- names of active sessions (killzones=false) or killzones (true) at sim time
string ActiveWindows(bool killzones)
  {
   datetime ny=TzServerToNY(g_tz,SimTime());
   MqlDateTime dt;
   TimeToStruct(ny,dt);
   int m=dt.hour*60+dt.min;
   string res="";
   for(int i=0; i<RP_NSESS; i++)
     {
      if(g_sess[i].style==SESS_LINE)
         continue;
      bool isKz=(g_sess[i].style!=SESS_FILL);
      if(isKz!=killzones)
         continue;
      if(SessInWindow(m,g_sess[i].startMin,g_sess[i].endMin))
         res+=(res=="" ? "" : "|")+g_sess[i].name;
     }
   return (res=="" ? "none" : res);
  }

string PdText(const SIctArray &a,double price)
  {
   double p=IctPdPercent(a,price);
   string z=(p>55.0 ? "PREM" : (p<45.0 ? "DISC" : "EQ"));
   return z+" "+DoubleToString(p,0);
  }

string SnapshotHeader()
  {
   string h="bias_h1,bias_h4,bias_d1,struct_h1,struct_h4,struct_d1,atr_m15,atr_h1,atr_h4,atr_d1,";
   h+="rsi_m15,rsi_h1,rsi_h4,session,killzone,ny_time,spread_pts,pdh,pdl,dist_pdh_pts,dist_pdl_pts,";
   h+="pwh,pwl,dist_pwh_pts,dist_pwl_pts,pmh,pml,swing_hi_m15,swing_lo_m15,swing_hi_h1,swing_lo_h1,";
   h+="swing_hi_h4,swing_lo_h4,fvg_m15,fvg_h1,fvg_h4,pd_h4,pd_d1,auto_confluence_count,auto_arrays";
   return h;
  }

//--- build all snapshot values at the moment of entry (comma separated, same order as header)
string BuildSnapshot(double price)
  {
   double pt=SymPoint();
   MqlRates rM15[],rH1[],rH4[],rD1[],rW1[],rMN[];
   int nM15=GetReplayRates(PERIOD_M15,300,rM15);
   int nH1=GetReplayRates(PERIOD_H1,300,rH1);
   int nH4=GetReplayRates(PERIOD_H4,300,rH4);
   int nD1=GetReplayRates(PERIOD_D1,300,rD1);
   int nW1=GetReplayRates(PERIOD_W1,150,rW1);
   int nMN=GetReplayRates(PERIOD_MN1,120,rMN);
   double atrM15=IctATR(rM15,nM15,14),atrH1=IctATR(rH1,nH1,14),atrH4=IctATR(rH4,nH4,14),atrD1=IctATR(rD1,nD1,14);
   string v="";
   v+=EmaBias(rH1,nH1,50)+","+EmaBias(rH4,nH4,50)+","+EmaBias(rD1,nD1,50)+",";
   v+=StructBias(rH1,nH1)+","+StructBias(rH4,nH4)+","+StructBias(rD1,nD1)+",";
   v+=Px(atrM15)+","+Px(atrH1)+","+Px(atrH4)+","+Px(atrD1)+",";
   v+=D2(Rsi(rM15,nM15,14))+","+D2(Rsi(rH1,nH1,14))+","+D2(Rsi(rH4,nH4,14))+",";
   v+=ActiveWindows(false)+","+ActiveWindows(true)+","+TimeToString(TzServerToNY(g_tz,SimTime()),TIME_MINUTES)+",";
   v+=DoubleToString((g_ask-g_bid)/pt,0)+",";
   //--- previous day / week / month
   double pdh=(nD1>=2 ? rD1[nD1-2].high : 0.0),pdl=(nD1>=2 ? rD1[nD1-2].low : 0.0);
   double pwh=(nW1>=2 ? rW1[nW1-2].high : 0.0),pwl=(nW1>=2 ? rW1[nW1-2].low : 0.0);
   double pmh=(nMN>=2 ? rMN[nMN-2].high : 0.0),pml=(nMN>=2 ? rMN[nMN-2].low : 0.0);
   v+=Px(pdh)+","+Px(pdl)+","+DoubleToString((pdh-price)/pt,0)+","+DoubleToString((price-pdl)/pt,0)+",";
   v+=Px(pwh)+","+Px(pwl)+","+DoubleToString((pwh-price)/pt,0)+","+DoubleToString((price-pwl)/pt,0)+",";
   v+=Px(pmh)+","+Px(pml)+",";
   //--- swings
   double a1,a2;
   RecentSwings(rM15,nM15,true,a1,a2);  v+=Px(a1)+",";
   RecentSwings(rM15,nM15,false,a1,a2); v+=Px(a1)+",";
   RecentSwings(rH1,nH1,true,a1,a2);    v+=Px(a1)+",";
   RecentSwings(rH1,nH1,false,a1,a2);   v+=Px(a1)+",";
   RecentSwings(rH4,nH4,true,a1,a2);    v+=Px(a1)+",";
   RecentSwings(rH4,nH4,false,a1,a2);   v+=Px(a1)+",";
   //--- ICT arrays: nearest unfilled FVG per TF + auto confluence
   bool want[ICT_KINDS];
   for(int k=0; k<ICT_KINDS; k++)
      want[k]=true;
   SIctArray arr[];
   //--- snapshot keeps its v1 layout (M15..MN); M1/M5 are chart-only arrays
   IctDetectAll(rM15,nM15,ICT_TF_M15,want,g_ictParams,arr);
   IctDetectAll(rH1,nH1,ICT_TF_H1,want,g_ictParams,arr);
   IctDetectAll(rH4,nH4,ICT_TF_H4,want,g_ictParams,arr);
   IctDetectAll(rD1,nD1,ICT_TF_D1,want,g_ictParams,arr);
   IctDetectAll(rW1,nW1,ICT_TF_W1,want,g_ictParams,arr);
   IctDetectAll(rMN,nMN,ICT_TF_MN,want,g_ictParams,arr);
   double atrs[ICT_NTF];
   atrs[ICT_TF_M1]=atrM15;
   atrs[ICT_TF_M5]=atrM15;
   atrs[ICT_TF_M15]=atrM15;
   atrs[ICT_TF_M30]=atrM15;
   atrs[ICT_TF_H1]=atrH1;
   atrs[ICT_TF_H4]=atrH4;
   atrs[ICT_TF_D1]=atrD1;
   atrs[ICT_TF_W1]=atrH4;
   atrs[ICT_TF_MN]=atrH4;
   int na=ArraySize(arr);
   //--- v1.7: explicit list (M30 sits between M15 and H1 but is not part of the v1 snapshot)
   int snapTf[3]= {ICT_TF_M15,ICT_TF_H1,ICT_TF_H4};
   for(int q=0; q<3; q++)
     {
      int tf=snapTf[q];
      int best=-1;
      double bestD=DBL_MAX;
      for(int i=0; i<na; i++)
        {
         if(arr[i].kind!=ICT_FVG || arr[i].tfIdx!=tf || arr[i].state==ICT_INVALID)
            continue;
         double d=IctDistance(arr[i],price);
         if(d<bestD)
           {
            bestD=d;
            best=i;
           }
        }
      if(best<0)
         v+="NONE,";
      else
         v+=(arr[best].dir>0 ? "BULL " : "BEAR ")+Px(arr[best].lo)+"-"+Px(arr[best].hi)+" d="+DoubleToString(bestD/pt,0)+",";
     }
   string pdH4="NA",pdD1="NA";
   int conf=0;
   string list="";
   for(int i=0; i<na; i++)
     {
      if(arr[i].kind==ICT_PDZ)
        {
         if(arr[i].tfIdx==ICT_TF_H4)
            pdH4=PdText(arr[i],price);
         if(arr[i].tfIdx==ICT_TF_D1)
            pdD1=PdText(arr[i],price);
        }
      if(arr[i].state==ICT_INVALID || arr[i].tEnd>0)
         continue;                        // invalidated zones / swept levels
      if(arr[i].kind==ICT_PDZ && arr[i].tfIdx<ICT_TF_H4)
         continue;                        // EQ only from H4 and higher dealing ranges
      bool level=(arr[i].kind==ICT_PDHL || arr[i].kind==ICT_PWHL || arr[i].kind==ICT_PMHL || arr[i].kind==ICT_OG);
      double atr=(level ? atrH4 : atrs[arr[i].tfIdx]);
      double tol=atr*InpConfTolATR;
      if(tol<=0.0)
         continue;
      if(arr[i].kind!=ICT_PDZ && arr[i].tfIdx>ICT_TF_D1 && !level)
         continue;                        // zones only from M15..D1
      if(IctDistance(arr[i],price)<=tol)
        {
         conf++;
         list+=(list=="" ? "" : "|")+IctLabel(arr[i]);
        }
     }
   v+=pdH4+","+pdD1+","+IntegerToString(conf)+","+(list=="" ? "none" : list);
   return v;
  }
//+------------------------------------------------------------------+
