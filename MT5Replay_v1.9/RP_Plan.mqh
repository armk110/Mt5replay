//+------------------------------------------------------------------+
//| RP_Plan.mqh - v1.9 trade plan: prioritized items with an ON/OFF    |
//| flag, option lists, group defaults, journal text and state         |
//|                                                                   |
//| Every group holds up to 16 items (Stops: 3). An item that is       |
//| switched OFF stays in the list (spec 9.1.4 / 9.1.8): "x" and       |
//| "Clear" only disable, Defaults restores the group default.         |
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

//--- prototypes (so the include order inside this file does not matter)
void   CopyList(string &out[],const string &src[]);
void   BuildList(string &out[],const string &base[],string extra);
void   PlanInitLists();
int    PIdx(int g,int s);
int    PlanMaxSlots(int g);
string PlanGroupWord(int g);
string PlanGroupShort(int g);
void   PlanTfRange(int g,int &lo,int &hi);
int    PlanList(int g,int f,int a,string &out[]);
int    PlanListOffset(int g,int f);
int    PlanGetField(int g,int s,int f);
bool   PlanSlotOn(int g,int s);
void   SlotClear(int i);
void   SlotSet(int g,int s,int a,int t,int p,int b,int c,int d,int en);
void   SlotDefaults(int g,int s);
void   PlanClearGroup(int g);
void   PlanWipeGroup(int g);
void   PlanDefaults(int g);
void   PlanLoadDefaults();
void   PlanSetField(int g,int s,int f,int v);
int    PlanCount(int g);
int    PlanOnCount(int g);
void   PlanCompact(int g);
void   PlanSlotUp(int g,int s);
void   PlanSlotDel(int g,int s);
void   PlanClearAll();
int    PlanAdd(int g);
void   PlanCycle(int g,int s,int f);
string PlanArrayMaskText(int mask);
string PlanFieldValue(int g,int s,int f);
string PlanFieldEmpty(int g,int f);
string PlanFieldName(int g,int f);
string PJ(int g,int s,int f);
string PlanItemText(int g,int s);
string PlanGroupText(int g);
string PlanBiasDirText();
string PlanProbText(int p);
string PlanBiasText();
int    PlanBiasProb();
bool   PlanBiasHigh();
int    PlanNextTargetProb();
int    PlanTargetCountOn();
int    PlanPartialCountOn();
bool   PlanDefaultStopOn();
string PlanItemLabel(int g,int s);
string PlanReviewItems();
string PlanSave();
void   PlanLoad(string v);
void   PlanSanitizeAll();
int    TfFrom8(long o);
void   PlanFromV16(string val);
string PlanTip(int g,int a);

//--- fixed option lists
string g_lProb[3]= {"High","Med","Low"};
string g_lProfile[3]= {"Normal","AGGR","V-AGGR"};     // v1.9: AGR -> AGGR, CON removed (spec 4.1 / 9.5.3)
string g_lTKind[2]= {"Firm","Low-prob"};
string g_lTiming[5]= {"In NY window","Out of window","Same day","Next day","Later days"};
string g_lStopT[3]= {"Lower-TF stop","Main pivot stop","Moved stop"};
string g_lPct[9]= {"10%","20%","30%","40%","50%","60%","70%","80%","90%"};
string g_lPR[11]= {"0.5R","1R","1.5R","2R","2.5R","3R","4R","5R","6R","8R","10R"};
string g_lOutcome[4]= {"FAILED","PART>FAIL+REV","AS PLANNED","HUNT>PLAN"};
string g_lOutcomeLong[4]= {"Fully failed","Partial success, then failed + reverse","Fully as planned","Stop hunted, then as planned"};

//--- v1.9: the six bias reasons (spec 3 / 9.3). The order of g_baseBiasR is the
//--- index used by the detail lists below, so the extra input items are appended.
#define BR_HTF      0
#define BR_SHARP    1
#define BR_LASTLEG  2
#define BR_DRIVE    3
#define BR_TM       4
#define BR_PATH     5

string g_baseBiasR[6]= {"HTF Reaction Array","Sharp Candle","Last Leg PDA / Internal Liquidity",
                        "3 Drives / 2 Drives","TM in Bias Direction","Path Clearance"
                       };
string g_baseConf[3]= {"BOS","MSS","CHoCH"};
string g_baseStopR[6]= {"Beyond swing","Array invalidation","Beyond OB","Beyond FVG","Beyond liquidity","ATR buffer"};
string g_basePcR[7]= {"At target array","At reaction array","Opposite confirm","NY window end","Day end","Liquidity taken","Reduce risk"};
string g_baseSlMv[6]= {"Breakeven","New BOS/MSS","Lock profit","Beyond new swing","Array reaction","Time / window end"};

//--- detail lists (the PF_D field of a bias reason)
string g_lSharpDet[3]= {"Cover >75% + close beyond open","Cover >75%, no close beyond open","Cover <75%"};
string g_lLastLegDet[2]= {"In bias direction: target placement","Against daily bias: better entry"};
string g_lDriveDet[2]= {"3-drive complete","2-drive (no 3rd drive possible)"};
string g_lTmDet[2]= {"Both pivots same TF","Hunted pivot on lower TF"};
string g_lPathDet[3]= {"3-drive: liq taken, swing, main liq","CP: order liq taken, new swing","CP: order liq taken, no new swing"};

//--- the array names of the Reaction / Target / Planned-partial groups
#define AN_OB      0
#define AN_BRK     1
#define AN_MIT     2
#define AN_FVG     3
#define AN_IFVG    4
#define AN_BPR     5
#define AN_VOID    6
#define AN_REJ     7
#define AN_PROP    8
#define AN_OLDHL   9
#define AN_EQ      10
#define AN_PDH     11
#define AN_PWH     12
#define AN_PMH     13
#define AN_OG      14
#define AN_PDEQ    15

#define RP_ARRMASK_DEF ((1<<AN_OB)|(1<<AN_FVG)|(1<<AN_OLDHL)|(1<<AN_PDEQ)|(1<<AN_REJ)|(1<<AN_PDH)|(1<<AN_EQ))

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
  }

int PIdx(int g,int s)
  {
   return g*PG_MAXS+s;
  }

int PlanMaxSlots(int g)
  {
   return (g==PG_STOP ? PG_MAXSTOP : PG_MAXS);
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

//--- allowed timeframe range (indices into g_tfNames), spec 2 / 9
void PlanTfRange(int g,int &lo,int &hi)
  {
   lo=ICT_TF_M1;
   hi=ICT_TF_MN;
   if(g==PG_BIAS)                 // sharp candle / last leg / TM: M5 up (spec 3.2 - 3.5)
      lo=ICT_TF_M5;
   if(g==PG_REACT)                // reaction arrays M15..MN (spec 2.1)
      lo=ICT_TF_M15;
   if(g==PG_CONF)                 // confirmations M1..H1 (spec 2.3)
      hi=ICT_TF_H1;
   if(g==PG_TARGET)               // targets H1..MN (spec 2.4)
      lo=ICT_TF_H1;
   if(g==PG_PART)                 // planned partials follow the target arrays
      lo=ICT_TF_H1;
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
         CopyList(out,g_arrNames);      // multi-select (bit mask in the b field)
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
         if(a==BR_SHARP)
            CopyList(out,g_lSharpDet);
         else if(a==BR_LASTLEG)
            CopyList(out,g_lLastLegDet);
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

bool PlanSlotOn(int g,int s)
  {
   int i=PIdx(g,s);
   return (g_ps[i].a>=0 && g_ps[i].en!=0);
  }

void SlotClear(int i)
  {
   g_ps[i].a=-1;
   g_ps[i].t=-1;
   g_ps[i].p=-1;
   g_ps[i].b=-1;
   g_ps[i].c=-1;
   g_ps[i].d=-1;
   g_ps[i].en=1;
  }

void SlotSet(int g,int s,int a,int t,int p,int b,int c,int d,int en)
  {
   int i=PIdx(g,s);
   g_ps[i].a=a;
   g_ps[i].t=t;
   g_ps[i].p=p;
   g_ps[i].b=b;
   g_ps[i].c=c;
   g_ps[i].d=d;
   g_ps[i].en=en;
  }

//--- "OB+FVG+OldHL" from a bit mask of array names
string PlanArrayMaskText(int mask)
  {
   string r="";
   for(int i=0; i<RP_NARR; i++)
      if((mask & (1<<i))!=0)
         r+=(r=="" ? "" : "+")+g_arrNames[i];
   return r;
  }

//--- defaults of a new item: the group defaults of spec 9.3 - 9.8
void SlotDefaults(int g,int s)
  {
   SlotClear(PIdx(g,s));
   if(g==PG_BIAS)
      SlotSet(g,s,BR_HTF,ICT_TF_H1,1,-1,-1,-1,1);
   else if(g==PG_REACT)
      SlotSet(g,s,AN_OB,ICT_TF_H1,1,-1,-1,-1,1);
   else if(g==PG_CONF)
      SlotSet(g,s,1,ICT_TF_H1,1,1,-1,-1,1);          // MSS, profile AGGR, H1, Medium
   else if(g==PG_TARGET)
      SlotSet(g,s,AN_OB,ICT_TF_H1,1,0,0,-1,1);       // OB, H1, Medium, Firm, In NY window
   else if(g==PG_STOP)
      SlotSet(g,s,0,ICT_TF_H1,1,-1,4,-1,1);          // Lower-TF stop, H1, Medium, Beyond liquidity
   else if(g==PG_PART)
      SlotSet(g,s,0,ICT_TF_H1,1,RP_ARRMASK_DEF,4,3,1); // At target array, 50%, R=2
  }

//--- Clear: every option of the group is switched OFF, the rows stay (spec 9.1.3 / 9.1.8)
void PlanClearGroup(int g)
  {
   for(int s=0; s<PG_MAXS; s++)
      if(g_ps[PIdx(g,s)].a>=0)
         g_ps[PIdx(g,s)].en=0;
  }

//--- wipe: the group becomes empty (used by Defaults and by "Clear whole plan")
void PlanWipeGroup(int g)
  {
   for(int s=0; s<PG_MAXS; s++)
      SlotClear(PIdx(g,s));
  }

//--- the full default of one group (spec 9.3 - 9.8)
void PlanDefaults(int g)
  {
   PlanWipeGroup(g);
   int ms=PlanMaxSlots(g);
   if(g==PG_BIAS)
     {
      int idx[6]= {BR_HTF,BR_SHARP,BR_LASTLEG,BR_DRIVE,BR_TM,BR_PATH};
      int tfs[6]= {ICT_TF_D1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1,ICT_TF_H1};
      for(int s=0; s<6 && s<ms; s++)
         SlotSet(g,s,idx[s],tfs[s],1,-1,-1,-1,1);
     }
   else if(g==PG_REACT)
     {
      int idx[7]= {AN_OB,AN_FVG,AN_OLDHL,AN_PDEQ,AN_REJ,AN_EQ,AN_PROP};
      for(int s=0; s<7 && s<ms; s++)
         SlotSet(g,s,idx[s],ICT_TF_H1,1,-1,-1,-1,1);
     }
   else if(g==PG_CONF)
     {
      //--- four independent MSS rows, M30 and H1 present but OFF (spec 4.2 / 9.5.1)
      int tfs[4]= {ICT_TF_M5,ICT_TF_M15,ICT_TF_M30,ICT_TF_H1};
      int ons[4]= {1,1,0,0};
      for(int s=0; s<4 && s<ms; s++)
         SlotSet(g,s,1,tfs[s],1,1,-1,-1,ons[s]);
     }
   else if(g==PG_TARGET)
     {
      int idx[7]= {AN_OB,AN_FVG,AN_OLDHL,AN_PDEQ,AN_REJ,AN_PDH,AN_EQ};
      for(int s=0; s<7 && s<ms; s++)
         SlotSet(g,s,idx[s],ICT_TF_H1,1,0,0,-1,1);
     }
   else if(g==PG_STOP)
      SlotSet(g,0,0,ICT_TF_H1,1,-1,4,-1,1);
   else if(g==PG_PART)
      SlotSet(g,0,0,ICT_TF_H1,1,RP_ARRMASK_DEF,4,3,1);
  }

//--- the default plan of an empty PLAN (spec 9.1.1: defaults are ON)
void PlanLoadDefaults()
  {
   for(int g=0; g<PG_N; g++)
      PlanDefaults(g);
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

//--- rows of the group (every item in the list, enabled or not)
int PlanCount(int g)
  {
   int n=0;
   for(int s=0; s<PlanMaxSlots(g); s++)
      if(g_ps[PIdx(g,s)].a>=0)
         n++;
   return n;
  }

//--- enabled items of the group (only these go into the logic and the journal)
int PlanOnCount(int g)
  {
   int n=0;
   for(int s=0; s<PlanMaxSlots(g); s++)
      if(PlanSlotOn(g,s))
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

void PlanClearAll()
  {
   for(int g=0; g<PG_N; g++)
      PlanWipeGroup(g);
   g_bDir=-1;
   g_bTf=-1;
   g_bProb=-1;
  }

//--- add one item with the group default (spec 9.1.5 / 9.1.6)
int PlanAdd(int g)
  {
   int n=PlanCount(g);
   if(n>=PlanMaxSlots(g))
      return -1;
   SlotDefaults(g,n);
   return n;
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
      k=(k==0 ? 1 : 0);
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
   if(g==PG_PART && f==PF_B)
      return PlanArrayMaskText(v);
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

//--- whole group in priority order, enabled items only: items joined by ";"
string PlanGroupText(int g)
  {
   string r="";
   for(int s=0; s<PlanMaxSlots(g); s++)
     {
      if(!PlanSlotOn(g,s))
         continue;
      r+=(r=="" ? "" : ";")+PlanItemText(g,s);
     }
   return r;
  }

string PlanBiasDirText()
  {
   return (g_bDir==0 ? "Bull" : (g_bDir==1 ? "Bear" : ""));
  }

string PlanProbText(int p)
  {
   return (p>=0 && p<3 ? g_lProb[p] : "");
  }

string PlanBiasText()
  {
   string d=PlanBiasDirText();
   string t=(g_bTf>=0 && g_bTf<RP_NTFNAMES ? g_tfNames[g_bTf] : "");
   string p=PlanProbText(g_bProb);
   if(d=="" && t=="" && p=="")
      return "";
   return (d=="" ? "-" : d)+"|"+(t=="" ? "-" : t)+"|"+(p=="" ? "-" : p);
  }

//--- probability of the bias (spec 2.2); -1 = not set
int PlanBiasProb()
  {
   return g_bProb;
  }

bool PlanBiasHigh()
  {
   return (g_bProb==0);
  }

//--- probability of the next (first enabled) target, -1 = unknown
int PlanNextTargetProb()
  {
   for(int s=0; s<PlanMaxSlots(PG_TARGET); s++)
      if(PlanSlotOn(PG_TARGET,s))
         return g_ps[PIdx(PG_TARGET,s)].p;
   return -1;
  }

int PlanTargetCountOn()
  {
   return PlanOnCount(PG_TARGET);
  }

int PlanPartialCountOn()
  {
   return PlanOnCount(PG_PART);
  }

bool PlanDefaultStopOn()
  {
   return (PlanOnCount(PG_STOP)>0);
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
   StringReplace(r,","," ");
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
         if(PlanSlotOn(g,s))
            r+="~"+PlanItemLabel(g,s);
     }
   return r;
  }

//--- state.txt: PG_N*PG_MAXS slots "a,t,p,b,c,d,en" joined by "/"
string PlanSave()
  {
   string r="";
   for(int i=0; i<PG_N*PG_MAXS; i++)
     {
      if(i>0)
         r+="/";
      r+=IntegerToString(g_ps[i].a)+","+IntegerToString(g_ps[i].t)+","+IntegerToString(g_ps[i].p)+","+
         IntegerToString(g_ps[i].b)+","+IntegerToString(g_ps[i].c)+","+IntegerToString(g_ps[i].d)+","+
         IntegerToString(g_ps[i].en);
     }
   return r;
  }

void PlanLoad(string v)
  {
   string sl[];
   int n=StringSplit(v,'/',sl);
   if(n!=PG_N*PG_MAXS)
     {
      //--- a v1.7/v1.8 plan had 4 slots per group: keep the v1.9 defaults instead
      PlanLoadDefaults();
      Print("[Replay] saved plan has ",n," slots, the v1.9 layout needs ",PG_N*PG_MAXS,": defaults loaded");
      return;
     }
   for(int i=0; i<PG_N*PG_MAXS; i++)
      SlotClear(i);
   for(int i=0; i<n && i<PG_N*PG_MAXS; i++)
     {
      string f[];
      int k=StringSplit(sl[i],',',f);
      if(k<6)
         continue;
      g_ps[i].a=(int)StringToInteger(f[0]);
      g_ps[i].t=(int)StringToInteger(f[1]);
      g_ps[i].p=(int)StringToInteger(f[2]);
      g_ps[i].b=(int)StringToInteger(f[3]);
      g_ps[i].c=(int)StringToInteger(f[4]);
      g_ps[i].d=(int)StringToInteger(f[5]);
      g_ps[i].en=(k>=7 ? (int)StringToInteger(f[6]) : 1);   // a v1.8 line has no enabled flag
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
         if(g_ps[i].a<0)
            continue;
         for(int f=PF_A; f<=PF_D; f++)
           {
            int v=PlanGetField(g,s,f);
            if(v<0)
               continue;
            if(g==PG_PART && f==PF_B)
              {
               if(v<0 || v>65535)
                  PlanSetField(g,s,f,RP_ARRMASK_DEF);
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
   if(g_bProb<0 || g_bProb>2)
      g_bProb=-1;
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
      case BR_HTF:     return "Reaction to an array on a very high timeframe (default TF: Daily)";
      case BR_SHARP:   return "Sharp Candle: click the candle on the chart. The EA records its time and OHLC, the coverage within 1-5 next candles of the same TF, the close beyond its open/close (same TF or 1-2 lower) and the origin block/swing. Cover 75% has three states (spec 3.2.1)";
      case BR_LASTLEG: return "Return to the PDA of the last leg (M5-MN, mostly H1-D1) to take internal liquidity. In the bias direction it places the target; against the daily bias it gives a better entry";
      case BR_DRIVE:   return "3-drive completed, or 2-drive where price cannot form drive 3";
      case BR_TM:      return "TM: price comes back on its path, hunts a pivot, returns to the previous path and makes a new high/low in the bias direction. Both pivots on the same TF, or the hunted pivot on a lower TF";
      case BR_PATH:    return "Path clearing: (a) 3-drive - all liquidity before the main one taken, a swing with the trend, then the main liquidity; (b) CP (3+ trending drives whose highs/lows do not separate) - order liquidity taken, new swing or not";
     }
   return "Your own reason (input list)";
  }
//+------------------------------------------------------------------+
