//+------------------------------------------------------------------+
//| RP_Plan.mqh - v1.7 trade plan: prioritized items, option lists,   |
//| journal text and state (de)serialization                          |
//+------------------------------------------------------------------+
//--- slot fields
#define PF_A 0      // main choice
#define PF_T 1      // timeframe
#define PF_P 2      // probability High / Medium / Low
#define PF_B 3
#define PF_C 4
#define PF_D 5
#define PK_PER_PAGE 27

bool   g_rsNew=false;          // a reason strip was just opened: the panel must be rebuilt

//--- fixed option lists
string g_lProb[3]= {"High","Med","Low"};
string g_lProfile[2]= {"AGR","CON"};
string g_lTKind[2]= {"Firm","Low-prob"};
string g_lTiming[5]= {"In NY window","Out of window","Same day","Next day","Later days"};
string g_lStopT[3]= {"Lower-TF stop","Main pivot stop","Moved stop"};
string g_lPct[9]= {"10%","20%","30%","40%","50%","60%","70%","80%","90%"};
string g_lPR[11]= {"0.5R","1R","1.5R","2R","2.5R","3R","4R","5R","6R","8R","10R"};
string g_lOutcome[4]= {"FAILED","PART>FAIL+REV","AS PLANNED","HUNT>PLAN"};
string g_lOutcomeLong[4]= {"Fully failed","Partial success, then failed + reverse","Fully as planned","Stop hunted, then as planned"};
string g_lCoverDet[15];
string g_lDriveDet[2]= {"3-drive complete","2-drive (no 3rd drive possible)"};
string g_lTmDet[2]= {"Both pivots same TF","Hunted pivot on lower TF"};
string g_lPathDet[3]= {"3-drive: liq taken, swing, main liq","CP: order liq taken, new swing","CP: order liq taken, no new swing"};
//--- base lists, extended by the "extra" inputs
string g_baseBiasR[7]= {"HTF array reaction",">75% cover sharp move","No 75% cover sharp move","Return to last-leg PDA","Drive complete (3/2)","TM","Path clearing"};
string g_baseConf[3]= {"BOS","MSS","CHoCH"};
string g_baseStopR[6]= {"Beyond swing","Array invalidation","Beyond OB","Beyond FVG","Beyond liquidity","ATR buffer"};
string g_basePcR[7]= {"At target array","At reaction array","Opposite confirm","NY window end","Day end","Liquidity taken","Reduce risk"};
string g_baseSlMv[6]= {"Breakeven","New BOS/MSS","Lock profit","Beyond new swing","Array reaction","Time / window end"};

//--- bias reason indices with their own detail lists
#define BR_COVER   1
#define BR_NOCOVER 2
#define BR_DRIVE   4
#define BR_TM      5
#define BR_PATH    6

void CopyList(string &out[],const string &src[])
  {
   int n=ArraySize(src);
   ArrayResize(out,n);
   for(int i=0; i<n; i++)
      out[i]=src[i];
  }

//--- base list + comma separated extra items (user's own reasons from the inputs)
void BuildList(string &out[],const string &base[],string extra)
  {
   CopyList(out,base);
   string parts[];
   int k=StringSplit(extra,',',parts);
   for(int i=0; i<k; i++)
     {
      string t=Sanitize(parts[i]);
      StringTrimLeft(t);
      StringTrimRight(t);
      if(t=="")
         continue;
      int n=ArraySize(out);
      ArrayResize(out,n+1);
      out[n]=t;
     }
  }

void PlanInitLists()
  {
   BuildList(g_lBiasR,g_baseBiasR,InpBiasReasonsExtra);
   BuildList(g_lConf,g_baseConf,InpConfirmExtra);
   BuildList(g_lStopR,g_baseStopR,InpStopReasonsExtra);
   BuildList(g_lPcR,g_basePcR,InpPartialReasonsExtra);
   BuildList(g_lSlMv,g_baseSlMv,InpStopReasonsExtra);
   string cl[3]= {"close > open","close > close","no close"};
   for(int c=0; c<5; c++)
      for(int k=0; k<3; k++)
         g_lCoverDet[c*3+k]=IntegerToString(c+1)+" candle"+(c>0 ? "s" : "")+", "+cl[k];
  }

int PIdx(int g,int s)
  {
   return g*PG_MAXS+s;
  }

int PlanMaxSlots(int g)
  {
   return ((g==PG_STOP || g==PG_PART) ? 3 : 4);
  }

string PlanGroupWord(int g)
  {
   switch(g)
     {
      case PG_BIAS:   return "bias reason";
      case PG_REACT:  return "reaction array";
      case PG_CONF:   return "confirmation";
      case PG_TARGET: return "target";
      case PG_STOP:   return "stop";
      case PG_PART:   return "partial close";
     }
   return "item";
  }

string PlanGroupShort(int g)
  {
   switch(g)
     {
      case PG_BIAS:   return "Reason";
      case PG_REACT:  return "React";
      case PG_CONF:   return "Confirm";
      case PG_TARGET: return "Target";
      case PG_STOP:   return "Stop";
      case PG_PART:   return "Partial";
     }
   return "Item";
  }

//--- allowed timeframe range (indices into g_tfNames)
void PlanTfRange(int g,int &lo,int &hi)
  {
   lo=ICT_TF_M1;
   hi=ICT_TF_MN;
   if(g==PG_BIAS)
      lo=ICT_TF_M5;
   if(g==PG_CONF)
      hi=ICT_TF_H1;
   if(g==PG_TARGET)
      lo=ICT_TF_M30;
  }

//--- list of options for a field (count 0 = field not used by this group)
int PlanList(int g,int f,int a,string &out[])
  {
   ArrayResize(out,0);
   if(f==PF_A)
     {
      if(g==PG_BIAS)
         CopyList(out,g_lBiasR);
      else if(g==PG_REACT || g==PG_TARGET)
         CopyList(out,g_arrNames);
      else if(g==PG_CONF)
         CopyList(out,g_lConf);
      else if(g==PG_STOP)
         CopyList(out,g_lStopT);
      else if(g==PG_PART)
         CopyList(out,g_lPcR);
     }
   else if(f==PF_T)
     {
      int lo,hi;
      PlanTfRange(g,lo,hi);
      ArrayResize(out,hi-lo+1);
      for(int i=lo; i<=hi; i++)
         out[i-lo]=g_tfNames[i];
     }
   else if(f==PF_P)
      CopyList(out,g_lProb);
   else if(f==PF_B)
     {
      if(g==PG_CONF)
         CopyList(out,g_lProfile);
      else if(g==PG_TARGET)
         CopyList(out,g_lTKind);
      else if(g==PG_PART)
         CopyList(out,g_arrNames);
     }
   else if(f==PF_C)
     {
      if(g==PG_TARGET)
         CopyList(out,g_lTiming);
      else if(g==PG_STOP)
         CopyList(out,g_lStopR);
      else if(g==PG_PART)
         CopyList(out,g_lPct);
     }
   else if(f==PF_D)
     {
      if(g==PG_BIAS)
        {
         if(a==BR_COVER || a==BR_NOCOVER)
            CopyList(out,g_lCoverDet);
         else if(a==BR_DRIVE)
            CopyList(out,g_lDriveDet);
         else if(a==BR_TM)
            CopyList(out,g_lTmDet);
         else if(a==BR_PATH)
            CopyList(out,g_lPathDet);
        }
      else if(g==PG_PART)
         CopyList(out,g_lPR);
     }
   return ArraySize(out);
  }

//--- stored value of option 0 (TF fields store absolute g_tfNames indices)
int PlanListOffset(int g,int f)
  {
   if(f!=PF_T)
      return 0;
   int lo,hi;
   PlanTfRange(g,lo,hi);
   return lo;
  }

int PlanGetField(int g,int s,int f)
  {
   int i=PIdx(g,s);
   switch(f)
     {
      case PF_A: return g_ps[i].a;
      case PF_T: return g_ps[i].t;
      case PF_P: return g_ps[i].p;
      case PF_B: return g_ps[i].b;
      case PF_C: return g_ps[i].c;
      case PF_D: return g_ps[i].d;
     }
   return -1;
  }

void SlotClear(int i)
  {
   g_ps[i].a=-1;
   g_ps[i].t=-1;
   g_ps[i].p=-1;
   g_ps[i].b=-1;
   g_ps[i].c=-1;
   g_ps[i].d=-1;
  }

//--- defaults of a new slot (two-value fields start at their first value)
void SlotDefaults(int g,int s)
  {
   int i=PIdx(g,s);
   SlotClear(i);
   if(g==PG_CONF || g==PG_TARGET)
      g_ps[i].b=0;          // AGR / Firm
  }

void PlanSetField(int g,int s,int f,int v)
  {
   int i=PIdx(g,s);
   if(f==PF_A && g_ps[i].a<0 && v>=0)
      SlotDefaults(g,s);
   switch(f)
     {
      case PF_A:
         if(g==PG_BIAS && g_ps[i].a!=v)
            g_ps[i].d=-1;     // the detail list depends on the reason
         g_ps[i].a=v;
         break;
      case PF_T: g_ps[i].t=v; break;
      case PF_P: g_ps[i].p=v; break;
      case PF_B: g_ps[i].b=v; break;
      case PF_C: g_ps[i].c=v; break;
      case PF_D: g_ps[i].d=v; break;
     }
  }

int PlanCount(int g)
  {
   int n=0;
   for(int s=0; s<PlanMaxSlots(g); s++)
      if(g_ps[PIdx(g,s)].a>=0)
         n++;
   return n;
  }

//--- filled slots first, in their order (no gaps)
void PlanCompact(int g)
  {
   int w=0;
   for(int s=0; s<PG_MAXS; s++)
     {
      int i=PIdx(g,s);
      if(s>=PlanMaxSlots(g))
        {
         SlotClear(i);
         continue;
        }
      if(g_ps[i].a<0)
         continue;
      if(w!=s)
        {
         g_ps[PIdx(g,w)]=g_ps[i];
         SlotClear(i);
        }
      w++;
     }
   for(int s=w; s<PG_MAXS; s++)
      SlotClear(PIdx(g,s));
  }

void PlanSlotUp(int g,int s)
  {
   if(s<=0 || s>=PG_MAXS)
      return;
   SPlanSlot tmp=g_ps[PIdx(g,s-1)];
   g_ps[PIdx(g,s-1)]=g_ps[PIdx(g,s)];
   g_ps[PIdx(g,s)]=tmp;
  }

void PlanSlotDel(int g,int s)
  {
   SlotClear(PIdx(g,s));
   PlanCompact(g);
  }

void PlanClearGroup(int g)
  {
   for(int s=0; s<PG_MAXS; s++)
      SlotClear(PIdx(g,s));
  }

void PlanClearAll()
  {
   for(int g=0; g<PG_N; g++)
      PlanClearGroup(g);
   g_bDir=-1;
   g_bTf=-1;
  }

//--- click on a short field: step through its values (and "not set" where allowed)
void PlanCycle(int g,int s,int f)
  {
   string opts[];
   int a=PlanGetField(g,s,PF_A);
   int n=PlanList(g,f,a,opts);
   if(n<=0)
      return;
   int off=PlanListOffset(g,f);
   int v=PlanGetField(g,s,f);
   int k=(v<0 ? -1 : v-off);
   if(n==2 && f!=PF_P)
      k=(k==0 ? 1 : 0);          // AGR <-> CON, Firm <-> Low-prob
   else
     {
      k++;
      if(k>=n)
         k=-1;
     }
   PlanSetField(g,s,f,(k<0 ? -1 : k+off));
  }

//--- text of a field ("" = not set)
string PlanFieldValue(int g,int s,int f)
  {
   int v=PlanGetField(g,s,f);
   if(v<0)
      return "";
   string opts[];
   int n=PlanList(g,f,PlanGetField(g,s,PF_A),opts);
   int k=v-PlanListOffset(g,f);
   if(k<0 || k>=n)
      return "";
   return opts[k];
  }

string PlanFieldEmpty(int g,int f)
  {
   switch(f)
     {
      case PF_A: return PlanGroupWord(g)+" -";
      case PF_T: return "TF -";
      case PF_P: return "prob -";
      case PF_B: return (g==PG_PART ? "array -" : "-");
      case PF_C: return (g==PG_TARGET ? "timing -" : (g==PG_STOP ? "reason -" : (g==PG_PART ? "% -" : "-")));
      case PF_D: return (g==PG_PART ? "at R -" : "detail -");
     }
   return "-";
  }

string PlanFieldName(int g,int f)
  {
   switch(f)
     {
      case PF_A: return PlanGroupWord(g);
      case PF_T: return "timeframe";
      case PF_P: return "probability";
      case PF_B: return (g==PG_CONF ? "profile" : (g==PG_TARGET ? "kind" : "array"));
      case PF_C: return (g==PG_TARGET ? "timing" : (g==PG_STOP ? "stop reason" : "close %"));
      case PF_D: return (g==PG_PART ? "planned R" : "detail");
     }
   return "value";
  }

//--- journal text of one field: sanitized, "-" when not set
string PJ(int g,int s,int f)
  {
   string t=Sanitize(PlanFieldValue(g,s,f));
   return (t=="" ? "-" : t);
  }

//--- one item: fields joined by "|"
string PlanItemText(int g,int s)
  {
   switch(g)
     {
      case PG_BIAS:   return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P)+"|"+PJ(g,s,PF_D);
      case PG_REACT:  return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P);
      case PG_CONF:   return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_B)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P);
      case PG_TARGET: return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P)+"|"+PJ(g,s,PF_B)+"|"+PJ(g,s,PF_C);
      case PG_STOP:   return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P)+"|"+PJ(g,s,PF_C);
      case PG_PART:   return PJ(g,s,PF_A)+"|"+PJ(g,s,PF_T)+"|"+PJ(g,s,PF_P)+"|"+PJ(g,s,PF_B)+"|"+PJ(g,s,PF_C)+"|"+PJ(g,s,PF_D);
     }
   return "";
  }

//--- whole group in priority order: items joined by ";"
string PlanGroupText(int g)
  {
   string r="";
   for(int s=0; s<PlanMaxSlots(g); s++)
     {
      if(g_ps[PIdx(g,s)].a<0)
         continue;
      r+=(r=="" ? "" : ";")+PlanItemText(g,s);
     }
   return r;
  }

string PlanBiasDirText()
  {
   return (g_bDir==0 ? "Bull" : (g_bDir==1 ? "Bear" : ""));
  }

string PlanBiasText()
  {
   string d=PlanBiasDirText();
   string t=(g_bTf>=0 && g_bTf<RP_NTFNAMES ? g_tfNames[g_bTf] : "");
   if(d=="" && t=="")
      return "";
   return (d=="" ? "-" : d)+"|"+(t=="" ? "-" : t);
  }

//--- short display name of an item for the REVIEW page ("React 1: FVG H1")
string PlanItemLabel(int g,int s)
  {
   string t=PlanFieldValue(g,s,PF_T);
   string m=PlanFieldValue(g,s,PF_A);
   if(g==PG_CONF)
      m+=" "+PlanFieldValue(g,s,PF_B);
   string r=Sanitize(PlanGroupShort(g)+" "+IntegerToString(s+1)+": "+m+(t!="" ? " "+t : ""));
   StringReplace(r,"~","-");
   return r;
  }

//--- REVIEW items of the current plan, "~" separated; item 0 is always the whole trade
string PlanReviewItems()
  {
   string r="Overall (whole trade)";
   string b=PlanBiasDirText();
   if(b!="" || g_bTf>=0)
      r+="~Bias "+(b=="" ? "-" : b)+(g_bTf>=0 && g_bTf<RP_NTFNAMES ? " "+g_tfNames[g_bTf] : "");
   int order[PG_N]= {PG_BIAS,PG_REACT,PG_CONF,PG_TARGET,PG_STOP,PG_PART};
   for(int q=0; q<PG_N; q++)
     {
      int g=order[q];
      for(int s=0; s<PlanMaxSlots(g); s++)
         if(g_ps[PIdx(g,s)].a>=0)
            r+="~"+PlanItemLabel(g,s);
     }
   return r;
  }

//--- state.txt: 24 slots "a,t,p,b,c,d" joined by "/"
string PlanSave()
  {
   string r="";
   for(int i=0; i<PG_N*PG_MAXS; i++)
     {
      if(i>0)
         r+="/";
      r+=IntegerToString(g_ps[i].a)+","+IntegerToString(g_ps[i].t)+","+IntegerToString(g_ps[i].p)+","+
         IntegerToString(g_ps[i].b)+","+IntegerToString(g_ps[i].c)+","+IntegerToString(g_ps[i].d);
     }
   return r;
  }

void PlanLoad(string v)
  {
   string sl[];
   int n=StringSplit(v,'/',sl);
   for(int i=0; i<n && i<PG_N*PG_MAXS; i++)
     {
      string f[];
      if(StringSplit(sl[i],',',f)!=6)
         continue;
      g_ps[i].a=(int)StringToInteger(f[0]);
      g_ps[i].t=(int)StringToInteger(f[1]);
      g_ps[i].p=(int)StringToInteger(f[2]);
      g_ps[i].b=(int)StringToInteger(f[3]);
      g_ps[i].c=(int)StringToInteger(f[4]);
      g_ps[i].d=(int)StringToInteger(f[5]);
     }
  }

//--- out-of-range values (lists changed in the inputs, old files) become "not set"
void PlanSanitizeAll()
  {
   for(int g=0; g<PG_N; g++)
     {
      for(int s=0; s<PG_MAXS; s++)
        {
         int i=PIdx(g,s);
         if(s>=PlanMaxSlots(g))
           {
            SlotClear(i);
            continue;
           }
         for(int f=PF_A; f<=PF_D; f++)
           {
            int v=PlanGetField(g,s,f);
            if(v<0)
              {
               if(v!=-1)
                  PlanSetField(g,s,f,-1);
               continue;
              }
            string opts[];
            int cnt=PlanList(g,f,g_ps[i].a,opts);
            int k=v-PlanListOffset(g,f);
            if(k<0 || k>=cnt)
              {
               if(f==PF_A)
                 {
                  SlotClear(i);
                  break;
                 }
               PlanSetField(g,s,f,-1);
              }
           }
        }
      PlanCompact(g);
     }
   if(g_bDir<0 || g_bDir>1)
      g_bDir=-1;
   if(g_bTf<ICT_TF_H1 || g_bTf>ICT_TF_MN)
      g_bTf=-1;
  }

//--- v1.6 "model=" (8-TF indices) -> first slot of each group
int TfFrom8(long o)
  {
   if(o<0 || o>7)
      return -1;
   return (int)(o>=3 ? o+1 : o);
  }

void PlanFromV16(string val)
  {
   string m[];
   if(StringSplit(val,',',m)!=8)
      return;
   PlanClearAll();
   long rx=StringToInteger(m[0]),cf=StringToInteger(m[4]),tg=StringToInteger(m[6]);
   if(rx>=0 && rx<RP_NARR)
     {
      SlotDefaults(PG_REACT,0);
      g_ps[PIdx(PG_REACT,0)].a=(int)rx;
      g_ps[PIdx(PG_REACT,0)].t=TfFrom8(StringToInteger(m[1]));
     }
   g_bDir=(int)StringToInteger(m[2]);
   g_bTf=TfFrom8(StringToInteger(m[3]));
   if(cf>=0 && cf<3)
     {
      SlotDefaults(PG_CONF,0);
      g_ps[PIdx(PG_CONF,0)].a=(int)cf;
      g_ps[PIdx(PG_CONF,0)].t=TfFrom8(StringToInteger(m[5]));
     }
   if(tg>=0 && tg<RP_NARR)
     {
      SlotDefaults(PG_TARGET,0);
      g_ps[PIdx(PG_TARGET,0)].a=(int)tg;
      g_ps[PIdx(PG_TARGET,0)].t=TfFrom8(StringToInteger(m[7]));
     }
  }

//--- tooltip for the main field (the user's own definitions of TM / CP)
string PlanTip(int g,int a)
  {
   if(g!=PG_BIAS)
      return "";
   switch(a)
     {
      case 0:          return "Reaction to an array on a very high timeframe";
      case BR_COVER:   return "Price covered > 75% of the last sharp M15-D1 move within 1-5 candles of the same TF (detail: candles + close beyond that candle's open/close)";
      case BR_NOCOVER: return "Price did NOT cover 75% of the last sharp M15-D1 move within 1-5 candles of the same TF";
      case 3:          return "Return to the PDA of the last leg (M5-MN, mostly H1-D1) to take internal liquidity";
      case BR_DRIVE:   return "3-drive completed, or 2-drive where price cannot form drive 3 (on the higher TF only a candle is visible)";
      case BR_TM:      return "TM: price comes back on its path, hunts a pivot, returns to the previous path and makes a new high/low. Both pivots on the same TF, or the hunted pivot on a lower TF";
      case BR_PATH:    return "Path clearing: (a) 3-drive - all liquidity before the main one taken, a swing with the trend, then the main liquidity; (b) CP (3+ trending drives whose highs/lows do not separate) - order liquidity taken, new swing or not";
     }
   return "Your own reason (input list)";
  }
//+------------------------------------------------------------------+
