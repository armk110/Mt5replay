//+------------------------------------------------------------------+
//| RP_ICT.mqh - reusable ICT PD-array detection                      |
//|                                                                  |
//| Self-contained: depends on NOTHING from the replay EA.            |
//| Input is an ascending MqlRates array (index 0 = oldest,           |
//| index n-1 = current/forming bar). A future EA can call            |
//| IctDetectAll() on CopyRates() output and get identical results.   |
//+------------------------------------------------------------------+
#ifndef RP_ICT_MQH
#define RP_ICT_MQH

#define ICT_NTF        9

//--- timeframe column indices (v1.3: M1 and M5 added in front; v1.7: M30 added)
#define ICT_TF_M1      0
#define ICT_TF_M5      1
#define ICT_TF_M15     2
#define ICT_TF_M30     3
#define ICT_TF_H1      4
#define ICT_TF_H4      5
#define ICT_TF_D1      6
#define ICT_TF_W1      7
#define ICT_TF_MN      8
#define ICT_KINDS      11

#define ICT_FVG        0
#define ICT_IFVG       1
#define ICT_OB         2
#define ICT_BREAKER    3
#define ICT_BPR        4
#define ICT_EQ         5
#define ICT_PDHL       6
#define ICT_PWHL       7
#define ICT_PMHL       8
#define ICT_OG         9
#define ICT_PDZ        10

#define ICT_ACTIVE     0
#define ICT_MITIGATED  1
#define ICT_INVALID    2

//--- one detected array
struct SIctArray
  {
   int               kind;     // ICT_*
   int               tfIdx;    // ICT_TF_* : 0..8 = M1,M5,M15,M30,H1,H4,D1,W1,MN
   int               dir;      // +1 bullish/support/low, -1 bearish/resistance/high
   datetime          t1;       // origin time (left edge)
   datetime          tEnd;     // 0 = still extending, else time it was invalidated / swept
   double            hi;
   double            lo;
   double            eq;       // equilibrium (PD zone only)
   int               state;    // ICT_ACTIVE / ICT_MITIGATED / ICT_INVALID
  };

//--- detection parameters
struct SIctParams
  {
   double            minGapAtr;   // min FVG size as fraction of ATR(14)
   double            dispFactor;  // displacement body >= dispFactor * avg body(20)
   double            eqTolAtr;    // EQH/EQL tolerance as fraction of ATR(14)
   int               maxLevels;   // how many previous periods for PDH/PWH/PMH
   int               pdLookback;  // bars for dealing range (premium/discount)
  };

void IctDefaultParams(SIctParams &p)
  {
   p.minGapAtr=0.05;
   p.dispFactor=1.5;
   p.eqTolAtr=0.10;
   p.maxLevels=3;
   p.pdLookback=40;
  }

ENUM_TIMEFRAMES IctTf(int tfIdx)
  {
   switch(tfIdx)
     {
      case ICT_TF_M1:  return PERIOD_M1;
      case ICT_TF_M5:  return PERIOD_M5;
      case ICT_TF_M15: return PERIOD_M15;
      case ICT_TF_M30: return PERIOD_M30;
      case ICT_TF_H1:  return PERIOD_H1;
      case ICT_TF_H4:  return PERIOD_H4;
      case ICT_TF_D1:  return PERIOD_D1;
      case ICT_TF_W1:  return PERIOD_W1;
      case ICT_TF_MN:  return PERIOD_MN1;
     }
   return PERIOD_H1;
  }

string IctTfName(int tfIdx)
  {
   switch(tfIdx)
     {
      case ICT_TF_M1:  return "M1";
      case ICT_TF_M5:  return "M5";
      case ICT_TF_M15: return "M15";
      case ICT_TF_M30: return "M30";
      case ICT_TF_H1:  return "H1";
      case ICT_TF_H4:  return "H4";
      case ICT_TF_D1:  return "D1";
      case ICT_TF_W1:  return "W1";
      case ICT_TF_MN:  return "MN";
     }
   return "?";
  }

string IctKindName(int kind)
  {
   switch(kind)
     {
      case ICT_FVG:     return "FVG";
      case ICT_IFVG:    return "IFVG";
      case ICT_OB:      return "OB";
      case ICT_BREAKER: return "Breaker";
      case ICT_BPR:     return "BPR";
      case ICT_EQ:      return "EQH/EQL";
      case ICT_PDHL:    return "PDH/PDL";
      case ICT_PWHL:    return "PWH/PWL";
      case ICT_PMHL:    return "PMH/PML";
      case ICT_OG:      return "NDOG/NWOG";
      case ICT_PDZ:     return "PD/EQ";
     }
   return "?";
  }

//--- which (kind, timeframe) combinations make sense
bool IctCellValid(int kind,int tfIdx)
  {
   if(kind==ICT_PDHL) return (tfIdx==ICT_TF_D1);
   if(kind==ICT_PWHL) return (tfIdx==ICT_TF_W1);
   if(kind==ICT_PMHL) return (tfIdx==ICT_TF_MN);
   if(kind==ICT_OG)   return (tfIdx==ICT_TF_D1 || tfIdx==ICT_TF_W1);
   return (tfIdx>=0 && tfIdx<ICT_NTF);
  }

string IctLabel(const SIctArray &a)
  {
   string t=IctTfName(a.tfIdx)+" ";
   switch(a.kind)
     {
      case ICT_FVG:     return t+(a.dir>0 ? "FVG+" : "FVG-");
      case ICT_IFVG:    return t+(a.dir>0 ? "IFVG+" : "IFVG-");
      case ICT_OB:      return t+(a.dir>0 ? "OB+" : "OB-");
      case ICT_BREAKER: return t+(a.dir>0 ? "BRK+" : "BRK-");
      case ICT_BPR:     return t+(a.dir>0 ? "BPR+" : "BPR-");
      case ICT_EQ:      return t+(a.dir<0 ? "EQH" : "EQL");
      case ICT_PDHL:    return (a.dir<0 ? "PDH" : "PDL");
      case ICT_PWHL:    return (a.dir<0 ? "PWH" : "PWL");
      case ICT_PMHL:    return (a.dir<0 ? "PMH" : "PML");
      case ICT_OG:      return (a.tfIdx==ICT_TF_W1 ? "NWOG" : "NDOG");
      case ICT_PDZ:     return t+"EQ";
     }
   return t+"?";
  }

void IctPush(SIctArray &out[],int kind,int tfIdx,int dir,datetime t1,double hi,double lo,int state,datetime tEnd)
  {
   int n=ArraySize(out);
   ArrayResize(out,n+1,256);
   out[n].kind=kind;
   out[n].tfIdx=tfIdx;
   out[n].dir=dir;
   out[n].t1=t1;
   out[n].tEnd=tEnd;
   out[n].hi=hi;
   out[n].lo=lo;
   out[n].eq=(hi+lo)/2.0;
   out[n].state=state;
  }

//--- ATR(period) on closed bars (simple mean of true range)
double IctATR(const MqlRates &r[],int n,int period)
  {
   if(n<period+2)
      return 0.0;
   double s=0.0;
   for(int i=n-2; i>n-2-period; i--)
     {
      double tr=MathMax(r[i].high,r[i-1].close)-MathMin(r[i].low,r[i-1].close);
      s+=tr;
     }
   return s/(double)period;
  }

//--- zone tracking: bullish zone invalid on close below lo, mitigated when low touches hi
int IctTrack(const MqlRates &r[],int n,int from,int dir,double hi,double lo,int &endIdx)
  {
   int state=ICT_ACTIVE;
   endIdx=-1;
   for(int j=from; j<n; j++)
     {
      if(dir>0)
        {
         if(r[j].close<lo)
           {
            endIdx=j;
            return ICT_INVALID;
           }
         if(r[j].low<=hi)
            state=ICT_MITIGATED;
        }
      else
        {
         if(r[j].close>hi)
           {
            endIdx=j;
            return ICT_INVALID;
           }
         if(r[j].high>=lo)
            state=ICT_MITIGATED;
        }
     }
   return state;
  }

//--- level tracking: dir -1 = high level (swept when high > level), +1 = low level
int IctTrackLevel(const MqlRates &r[],int n,int from,int dir,double lvl,int &endIdx)
  {
   endIdx=-1;
   for(int j=from; j<n; j++)
     {
      if((dir<0 && r[j].high>lvl) || (dir>0 && r[j].low<lvl))
        {
         endIdx=j;
         return ICT_MITIGATED;
        }
     }
   return ICT_ACTIVE;
  }

//--- FVG, IFVG (inverted FVG) and BPR (balanced price range)
void IctDetectFVG(const MqlRates &r[],int n,int tfIdx,double minSize,bool wantFvg,bool wantIfvg,bool wantBpr,SIctArray &out[])
  {
   int    fIdx[];
   int    fDir[];
   double fHi[];
   double fLo[];
   int    fc=0;
   for(int i=2; i<=n-2; i++)
     {
      int dir=0;
      double hi=0.0,lo=0.0;
      if(r[i].low>r[i-2].high && r[i].low-r[i-2].high>=minSize)
        {
         dir=1;
         lo=r[i-2].high;
         hi=r[i].low;
        }
      else
         if(r[i].high<r[i-2].low && r[i-2].low-r[i].high>=minSize)
           {
            dir=-1;
            hi=r[i-2].low;
            lo=r[i].high;
           }
      if(dir==0)
         continue;
      ArrayResize(fIdx,fc+1,64);
      ArrayResize(fDir,fc+1,64);
      ArrayResize(fHi,fc+1,64);
      ArrayResize(fLo,fc+1,64);
      fIdx[fc]=i;
      fDir[fc]=dir;
      fHi[fc]=hi;
      fLo[fc]=lo;
      fc++;
      int endIdx=-1;
      int st=IctTrack(r,n,i+1,dir,hi,lo,endIdx);
      if(wantFvg)
         IctPush(out,ICT_FVG,tfIdx,dir,r[i-1].time,hi,lo,st,(st==ICT_INVALID ? r[endIdx].time : (datetime)0));
      if(wantIfvg && st==ICT_INVALID)
        {
         int end2=-1;
         int st2=IctTrack(r,n,endIdx+1,-dir,hi,lo,end2);
         IctPush(out,ICT_IFVG,tfIdx,-dir,r[endIdx].time,hi,lo,st2,(st2==ICT_INVALID ? r[end2].time : (datetime)0));
        }
     }
   if(!wantBpr)
      return;
   for(int a=0; a<fc; a++)
     {
      for(int b=a+1; b<fc; b++)
        {
         if(fIdx[b]-fIdx[a]>10)
            break;
         if(fDir[a]==fDir[b])
            continue;
         double hi=MathMin(fHi[a],fHi[b]);
         double lo=MathMax(fLo[a],fLo[b]);
         if(hi<=lo)
            continue;
         int d=fDir[b];
         int e=-1;
         int st=IctTrack(r,n,fIdx[b]+1,d,hi,lo,e);
         IctPush(out,ICT_BPR,tfIdx,d,r[fIdx[b]-1].time,hi,lo,st,(st==ICT_INVALID ? r[e].time : (datetime)0));
        }
     }
  }

//--- simple OB: last opposite candle before a displacement candle that closes beyond it.
//--- Breaker: an OB that was closed through (polarity flips).
void IctDetectOB(const MqlRates &r[],int n,int tfIdx,double dispFactor,bool wantOb,bool wantBrk,SIctArray &out[])
  {
   int lastK=-1;
   for(int i=21; i<=n-2; i++)
     {
      double avg=0.0;
      for(int k=i-20; k<i; k++)
         avg+=MathAbs(r[k].close-r[k].open);
      avg/=20.0;
      double body=MathAbs(r[i].close-r[i].open);
      if(avg<=0.0 || body<dispFactor*avg)
         continue;
      int dir=(r[i].close>r[i].open ? 1 : -1);
      int kk=-1;
      for(int k=i-1; k>=i-3 && k>=0; k--)
        {
         if(dir>0 && r[k].close<r[k].open)
           {
            kk=k;
            break;
           }
         if(dir<0 && r[k].close>r[k].open)
           {
            kk=k;
            break;
           }
        }
      if(kk<0 || kk==lastK)
         continue;
      if(dir>0 && r[i].close<=r[kk].high)
         continue;
      if(dir<0 && r[i].close>=r[kk].low)
         continue;
      lastK=kk;
      double hi=r[kk].high;
      double lo=r[kk].low;
      int e=-1;
      int st=IctTrack(r,n,i+1,dir,hi,lo,e);
      if(wantOb)
         IctPush(out,ICT_OB,tfIdx,dir,r[kk].time,hi,lo,st,(st==ICT_INVALID ? r[e].time : (datetime)0));
      if(wantBrk && st==ICT_INVALID)
        {
         int e2=-1;
         int st2=IctTrack(r,n,e+1,-dir,hi,lo,e2);
         IctPush(out,ICT_BREAKER,tfIdx,-dir,r[e].time,hi,lo,st2,(st2==ICT_INVALID ? r[e2].time : (datetime)0));
        }
     }
  }

//--- equal highs / equal lows from consecutive fractal swings
void IctDetectEQ(const MqlRates &r[],int n,int tfIdx,double tol,SIctArray &out[])
  {
   int prevH=-1;
   int prevL=-1;
   for(int i=2; i<=n-3; i++)
     {
      bool sh=(r[i].high>r[i-1].high && r[i].high>r[i-2].high && r[i].high>=r[i+1].high && r[i].high>=r[i+2].high);
      bool sl=(r[i].low<r[i-1].low && r[i].low<r[i-2].low && r[i].low<=r[i+1].low && r[i].low<=r[i+2].low);
      if(sh)
        {
         if(prevH>=0 && MathAbs(r[i].high-r[prevH].high)<=tol)
           {
            double lvl=MathMax(r[i].high,r[prevH].high);
            int e=-1;
            int st=IctTrackLevel(r,n,i+1,-1,lvl,e);
            IctPush(out,ICT_EQ,tfIdx,-1,r[prevH].time,lvl,lvl,st,(e>=0 ? r[e].time : (datetime)0));
           }
         prevH=i;
        }
      if(sl)
        {
         if(prevL>=0 && MathAbs(r[i].low-r[prevL].low)<=tol)
           {
            double lvl=MathMin(r[i].low,r[prevL].low);
            int e=-1;
            int st=IctTrackLevel(r,n,i+1,1,lvl,e);
            IctPush(out,ICT_EQ,tfIdx,1,r[prevL].time,lvl,lvl,st,(e>=0 ? r[e].time : (datetime)0));
           }
         prevL=i;
        }
     }
  }

//--- previous period high/low (rates must be D1, W1 or MN1)
void IctDetectLevels(const MqlRates &r[],int n,int tfIdx,int kind,int maxLevels,SIctArray &out[])
  {
   int first=(int)MathMax(0,n-1-maxLevels);
   for(int i=first; i<=n-2; i++)
     {
      int e=-1;
      int st=IctTrackLevel(r,n,i+1,-1,r[i].high,e);
      IctPush(out,kind,tfIdx,-1,r[i].time,r[i].high,r[i].high,st,(e>=0 ? r[e].time : (datetime)0));
      e=-1;
      st=IctTrackLevel(r,n,i+1,1,r[i].low,e);
      IctPush(out,kind,tfIdx,1,r[i].time,r[i].low,r[i].low,st,(e>=0 ? r[e].time : (datetime)0));
     }
  }

//--- opening gaps (D1 -> NDOG, W1 -> NWOG): previous close vs new open
void IctDetectOG(const MqlRates &r[],int n,int tfIdx,double minSize,int maxLevels,SIctArray &out[])
  {
   int first=(int)MathMax(1,n-maxLevels-1);
   for(int i=first; i<n; i++)
     {
      double pc=r[i-1].close;
      double op=r[i].open;
      if(MathAbs(op-pc)<minSize)
         continue;
      double hi=MathMax(op,pc);
      double lo=MathMin(op,pc);
      int dir=(op>pc ? 1 : -1);
      int state=ICT_ACTIVE;
      datetime tEnd=0;
      for(int j=i; j<n; j++)
        {
         bool touched=(dir>0 ? r[j].low<=hi : r[j].high>=lo);
         bool filled=(dir>0 ? r[j].low<=lo : r[j].high>=hi);
         if(filled)
           {
            state=ICT_INVALID;
            tEnd=r[j].time;
            break;
           }
         if(touched)
            state=ICT_MITIGATED;
        }
      IctPush(out,ICT_OG,tfIdx,dir,r[i].time,hi,lo,state,tEnd);
     }
  }

//--- dealing range of the last 'look' closed bars -> premium / discount / EQ
void IctDetectPDZ(const MqlRates &r[],int n,int tfIdx,int look,SIctArray &out[])
  {
   int L=(int)MathMin(look,n-2);
   if(L<5)
      return;
   double hi=-DBL_MAX,lo=DBL_MAX;
   for(int i=n-1-L; i<=n-2; i++)
     {
      hi=MathMax(hi,r[i].high);
      lo=MathMin(lo,r[i].low);
     }
   double eq=(hi+lo)/2.0;
   int dir=(r[n-1].close>=eq ? -1 : 1);   // -1 = price in premium, +1 = discount
   IctPush(out,ICT_PDZ,tfIdx,dir,r[n-1-L].time,hi,lo,ICT_ACTIVE,0);
  }

//--- run every wanted detector for one timeframe. want[] has ICT_KINDS entries.
void IctDetectAll(const MqlRates &r[],int n,int tfIdx,const bool &want[],const SIctParams &p,SIctArray &out[])
  {
   if(n<10)
      return;
   double atr=IctATR(r,n,14);
   double minGap=atr*p.minGapAtr;
   if(want[ICT_FVG] || want[ICT_IFVG] || want[ICT_BPR])
      IctDetectFVG(r,n,tfIdx,minGap,want[ICT_FVG],want[ICT_IFVG],want[ICT_BPR],out);
   if(want[ICT_OB] || want[ICT_BREAKER])
      IctDetectOB(r,n,tfIdx,p.dispFactor,want[ICT_OB],want[ICT_BREAKER],out);
   if(want[ICT_EQ] && atr>0.0)
      IctDetectEQ(r,n,tfIdx,atr*p.eqTolAtr,out);
   if(want[ICT_PDHL] && tfIdx==ICT_TF_D1)
      IctDetectLevels(r,n,tfIdx,ICT_PDHL,p.maxLevels,out);
   if(want[ICT_PWHL] && tfIdx==ICT_TF_W1)
      IctDetectLevels(r,n,tfIdx,ICT_PWHL,p.maxLevels,out);
   if(want[ICT_PMHL] && tfIdx==ICT_TF_MN)
      IctDetectLevels(r,n,tfIdx,ICT_PMHL,p.maxLevels,out);
   if(want[ICT_OG] && (tfIdx==ICT_TF_D1 || tfIdx==ICT_TF_W1))
      IctDetectOG(r,n,tfIdx,minGap*0.2,p.maxLevels,out);
   if(want[ICT_PDZ])
      IctDetectPDZ(r,n,tfIdx,p.pdLookback,out);
  }

//--- distance from price to an array (0 if price is inside the zone)
double IctDistance(const SIctArray &a,double price)
  {
   if(a.kind==ICT_PDZ)
      return MathAbs(price-a.eq);
   if(price>=a.lo && price<=a.hi)
      return 0.0;
   return (price>a.hi ? price-a.hi : a.lo-price);
  }

//--- position (0..100) of price inside a dealing range
double IctPdPercent(const SIctArray &a,double price)
  {
   if(a.hi<=a.lo)
      return 50.0;
   return (price-a.lo)/(a.hi-a.lo)*100.0;
  }

#endif
//+------------------------------------------------------------------+
