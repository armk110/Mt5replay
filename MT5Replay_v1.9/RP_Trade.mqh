//+------------------------------------------------------------------+
//| RP_Trade.mqh - simulated trading engine                           |
//+------------------------------------------------------------------+

//--- money per 1.0 price move per 1 lot (from the SOURCE symbol)
double MoneyPerPrice()
  {
   double tv=SymbolInfoDouble(g_src,SYMBOL_TRADE_TICK_VALUE);
   double ts=SymbolInfoDouble(g_src,SYMBOL_TRADE_TICK_SIZE);
   if(tv<=0.0 || ts<=0.0)
     {
      double cs=SymbolInfoDouble(g_src,SYMBOL_TRADE_CONTRACT_SIZE);
      return (cs>0.0 ? cs : 100000.0);
     }
   return tv/ts;
  }

int VolDigits(double step)
  {
   int d=0;
   while(d<8 && MathAbs(step-MathRound(step))>1e-9)
     {
      step*=10.0;
      d++;
     }
   return d;
  }

double VolStep()
  {
   double s=SymbolInfoDouble(g_src,SYMBOL_VOLUME_STEP);
   return (s>0.0 ? s : 0.01);
  }

double VolMin()
  {
   double m=SymbolInfoDouble(g_src,SYMBOL_VOLUME_MIN);
   return (m>0.0 ? m : VolStep());
  }

double NormLots(double l)
  {
   double step=VolStep();
   double mn=VolMin();
   double mx=SymbolInfoDouble(g_src,SYMBOL_VOLUME_MAX);
   if(mx<=0.0)
      mx=100.0;
   l=MathFloor(l/step+1e-9)*step;
   if(l<mn)
      l=mn;
   if(l>mx)
      l=mx;
   return NormalizeDouble(l,VolDigits(step));
  }

string LotStr(double l)
  {
   return DoubleToString(l,VolDigits(VolStep()));
  }

//--- lot size from risk % of virtual balance and SL distance (or manual lots)
double CalcLots(double slDist,double &riskMoney)
  {
   double perLot=slDist*MoneyPerPrice()+InpCommissionPerLot;
   if(g_manualMode || slDist<=0.0)
     {
      double l=NormLots(g_manualLots);
      riskMoney=(slDist>0.0 ? l*perLot : 0.0);
      return l;
     }
   double risk=g_balance*g_riskPct/100.0;    // v1.9: every model gets the full panel risk (no split)
   double l=NormLots(risk/perLot);
   riskMoney=l*perLot;
   return l;
  }

double PosPnl(const SPos &p)
  {
   if(IsPendingType(p.type))
      return 0.0;
   bool buy=(p.type==RP_BUY);
   double px=(buy ? g_bid : g_ask);
   double d=(buy ? px-p.entry : p.entry-px);
   return d*MoneyPerPrice()*p.lots;
  }

double Floating()
  {
   double f=0.0;
   int n=ArraySize(g_pos);
   for(int i=0; i<n; i++)
      if(g_pos[i].sym==g_src)
         f+=PosPnl(g_pos[i]);
   return f;
  }

//--- minimum R:R the user wants (input, never below 0)
double MinRR()
  {
   return MathMax(0.0,InpMinRR);
  }

bool RRBelowMin(double rr)
  {
   return (MinRR()>0.0 && rr<MinRR()-0.005);
  }

//--- v1.7: copy the PLAN page into a position (journal text + REVIEW items)
void CaptureTags(SPos &p)
  {
   int ns=ArraySize(g_setupList);
   p.setup=(ns>0 && g_setupIdx<ns ? g_setupList[g_setupIdx] : "");
   p.notes=Sanitize(g_notes);
   p.jBias=PlanBiasText();
   p.jBiasR=PlanGroupText(PG_BIAS);
   p.jReact=PlanGroupText(PG_REACT);
   p.jConf=PlanGroupText(PG_CONF);
   p.jTarget=PlanGroupText(PG_TARGET);
   p.jStop=PlanGroupText(PG_STOP);
   p.jPcPlan=PlanGroupText(PG_PART);
   p.revItems=PlanReviewItems();
   //--- the older journal columns are filled from the plan (bias + reaction arrays)
   p.bias=PlanBiasDirText();
   string types="",tfs="";
   int cnt=0,maxRank=-1;
   p.area="";
   for(int s=0; s<PlanMaxSlots(PG_REACT); s++)
     {
      int i=PIdx(PG_REACT,s);
      if(!PlanSlotOn(PG_REACT,s) || g_ps[i].a>=RP_NARR)
         continue;
      string tf=(g_ps[i].t>=0 && g_ps[i].t<RP_NTFNAMES ? g_tfNames[g_ps[i].t] : "-");
      if(cnt==0)
         p.area=(tf=="-" ? "" : tf);
      types+=(cnt>0 ? "|" : "")+Sanitize(g_arrNames[g_ps[i].a]);
      tfs+=(cnt>0 ? "|" : "")+tf;
      if(g_ps[i].t>maxRank)
         maxRank=g_ps[i].t;
      cnt++;
     }
   p.arrTypes=types;
   p.arrTfs=tfs;
   p.confCount=cnt;
   p.confTfMax=(maxRank>=0 && maxRank<RP_NTFNAMES ? g_tfNames[maxRank] : "");
  }

//--- v1.9 spec 9.10: "Apply plan to selected" is a toggle; every PLAN change is
//--- copied into the selected open position / order while it is ON
void PlanApplyToSelected()
  {
   if(!g_applyPlan)
      return;
   int i=FindPos(g_selId);
   if(i<0)
      return;
   CaptureTags(g_pos[i]);
   EventWrite(g_pos[i].id,"retag","",g_pos[i].arrTypes,g_pos[i].lots,g_pos[i].entry,0.0,
              "plan applied ("+g_pos[i].setup+")");
   SaveAccount();
   SetMsg("Plan applied to #"+IntegerToString(g_pos[i].id));
  }

//--- v1.7: R value of a price move for position i (0 when there is no initial SL)
double PosR(int i,double move)
  {
   double R=(g_pos[i].initSL>0.0 ? MathAbs(g_pos[i].entry-g_pos[i].initSL) : 0.0);
   return (R>0.0 ? move/R : 0.0);
  }

//--- v1.7: the reason strip on the MAIN page (partial close / SL move)
void RsBegin(int kind,long id,string info)
  {
   g_rsKind=kind;
   g_rsId=id;
   g_rsIdx=-1;
   g_rsInfo=info;
   g_rsNew=true;
  }

void RsEnd()
  {
   g_rsKind=0;
   g_rsId=0;
   g_rsIdx=-1;
   g_rsInfo="";
  }

int RsList(string &out[])
  {
   if(g_rsKind==1)
      CopyList(out,g_lPcR);
   else
      CopyList(out,g_lSlMv);
   return ArraySize(out);
  }

string RsReasonText()
  {
   string l[];
   int n=RsList(l);
   if(g_rsIdx<0 || g_rsIdx>=n)
      return "pick a reason";
   return l[g_rsIdx];
  }

//--- the last "(-)" of a log gets the reason
string LogSetLastReason(string s,string reason)
  {
   int pos=-1;
   int k=StringFind(s,"(-)");
   while(k>=0)
     {
      pos=k;
      k=StringFind(s,"(-)",k+1);
     }
   if(pos<0)
      return s;
   return StringSubstr(s,0,pos)+"("+reason+")"+StringSubstr(s,pos+3);
  }

void RsSave()
  {
   string l[];
   int n=RsList(l);
   if(g_rsIdx<0 || g_rsIdx>=n)
     {
      SetErr("Pick a reason first (< > or click the reason button), or x to skip");
      return;
     }
   string reason=Sanitize(l[g_rsIdx]);
   int i=FindPos(g_rsId);
   if(i>=0)
     {
      if(g_rsKind==1)
         g_pos[i].pcLog=LogSetLastReason(g_pos[i].pcLog,reason);
      else
         g_pos[i].slLog=LogSetLastReason(g_pos[i].slLog,reason);
      SaveAccount();
     }
   EventWrite(g_rsId,(g_rsKind==1 ? "partial_reason" : "sl_move_reason"),"",reason,0.0,0.0,0.0,g_rsInfo);
   SetMsg("Reason saved for #"+IntegerToString(g_rsId)+": "+reason);
   RsEnd();
  }

//--- infer pending type
int PendingType(int dir,double entry)
  {
   if(dir>0)
      return (entry<g_ask ? RP_BUY_LIMIT : RP_BUY_STOP);
   return (entry>g_bid ? RP_SELL_LIMIT : RP_SELL_STOP);
  }

//--- level validity check. which: 0=SL 1=TP
bool ValidLevel(int type,double entry,int which,double price)
  {
   if(price<=0.0)
      return true;
   bool buy=IsBuyType(type);
   double ref=entry;
   if(!IsPendingType(type))
      ref=(buy ? g_bid : g_ask);
   if(which==0)
      return (buy ? price<ref : price>ref);
   return (buy ? price>ref : price<ref);
  }

//--- open market order (pending=false) or place pending (pending=true)
bool OpenOrder(int dir,bool pending,double entry,double sl,double tp,string scn="",string alt="")
  {
   if(g_pickMode)
     {
      SetMsg("Finish pick mode first");
      return false;
     }
   //--- v1.8: stops per NY window
   string ruWarn="";
   if(!RuTradeAllowed(ruWarn))
     {
      SetErr(ruWarn);
      return false;
     }
   int dg=SymDigits();
   int type;
   if(!pending)
     {
      type=(dir>0 ? RP_BUY : RP_SELL);
      entry=(dir>0 ? g_ask : g_bid);
     }
   else
      type=PendingType(dir,entry);
   entry=NormalizeDouble(entry,dg);
   sl=(sl>0.0 ? NormalizeDouble(sl,dg) : 0.0);
   tp=(tp>0.0 ? NormalizeDouble(tp,dg) : 0.0);
   if(!ValidLevel(type,entry,0,sl) || !ValidLevel(type,entry,1,tp))
     {
      SetErr("Invalid SL/TP for "+TypeName(type));
      return false;
     }
   if(sl<=0.0 && !g_manualMode)
     {
      SetMsg("Risk mode needs a stop loss (or switch to manual lots)");
      return false;
     }
   double slDist=(sl>0.0 ? MathAbs(entry-sl) : 0.0);
   double riskMoney=0.0;
   double lots=CalcLots(slDist,riskMoney);
   SPos p;
   p.id=g_nextId++;
   p.sym=g_src;
   p.type=type;
   p.lots=lots;
   p.initLots=lots;
   p.entry=entry;
   p.sl=sl;
   p.tp=tp;
   p.initSL=sl;
   p.initTP=tp;
   p.placed=SimTime();
   p.filled=(pending ? (datetime)0 : SimTime());
   p.riskMoney=riskMoney;
   p.riskPct=(g_balance>0.0 ? riskMoney/g_balance*100.0 : 0.0);
   p.mae=0.0;
   p.mfe=0.0;
   p.realized=0.0;
   p.comm=0.0;
   p.partials="";
   p.snap="";
   p.plannedRR=(sl>0.0 && tp>0.0 && MathAbs(entry-sl)>0.0 ? MathAbs(tp-entry)/MathAbs(entry-sl) : 0.0);
   CaptureTags(p);
   p.scn=scn;
   p.altScn=Sanitize(alt);
   p.pcLog="";
   p.slLog="";
   p.aSL=0.0;
   p.aTP=0.0;
   p.aSt=0;
   p.aExit=0.0;
   p.vSL=0.0;
   p.vTP=0.0;
   p.vSt=0;
   p.vExit=0.0;
   p.xWin="-";
   p.xStops=0;
   p.xNews="-";
   p.tgt1=0.0;
   p.tgt1Txt="";
   if(!pending)
     {
      FlushBatch();
      p.snap=BuildSnapshot(entry);
     }
   RuInitPos(p,!pending);
   int n=ArraySize(g_pos);
   ArrayResize(g_pos,n+1);
   g_pos[n]=p;
   g_selId=p.id;
   EventWrite(p.id,(pending ? "place" : "open"),"",Px(entry),p.lots,entry,0.0,
              TypeName(type)+(scn!="" ? " "+scn : "")+" SL="+Px(sl)+" TP="+Px(tp)+" risk="+Mn(riskMoney)+" plannedRR="+D2(p.plannedRR));
   if(p.plannedRR>0.0 && RRBelowMin(p.plannedRR))
      SetErr("#"+IntegerToString(p.id)+" opened with R "+D2(p.plannedRR)+" < min "+D2(MinRR())+" (not blocked)");
   else
      SetMsg("#"+IntegerToString(p.id)+" "+TypeName(type)+" "+LotStr(lots)+" @ "+Px(entry)+"  risk "+Mn(riskMoney)+" ("+D2(p.riskPct)+"%)  TP "+D2(p.plannedRR)+"R");
   if(ruWarn!="")
      SetErr("#"+IntegerToString(p.id)+" opened. WARNING: "+ruWarn);
   TradeLinesRedraw();
   SaveAccount();
   return true;
  }

void FillPending(int i,double price)
  {
   int newType=(IsBuyType(g_pos[i].type) ? RP_BUY : RP_SELL);
   string old=TypeName(g_pos[i].type);
   g_pos[i].type=newType;
   g_pos[i].entry=price;
   g_pos[i].filled=SimTime();
   g_pos[i].mae=0.0;
   g_pos[i].mfe=0.0;
   RuScnFill(g_pos[i]);
   FlushBatch();
   g_pos[i].snap=BuildSnapshot(price);
   EventWrite(g_pos[i].id,"fill",old,Px(price),g_pos[i].lots,price,0.0,"");
   SetMsg("#"+IntegerToString(g_pos[i].id)+" "+old+" filled @ "+Px(price));
   TradeLinesRedraw();
   SaveAccount();
  }

void RemovePos(int i)
  {
   int n=ArraySize(g_pos);
   long id=g_pos[i].id;
   for(int k=i; k<n-1; k++)
      g_pos[k]=g_pos[k+1];
   ArrayResize(g_pos,n-1);
   if(g_selId==id)
      g_selId=(n-1>0 ? g_pos[n-2].id : 0);
  }

//--- close 'lots' of position i at 'price'
void ClosePart(int i,double lots,double price,string reason)
  {
   if(i<0 || i>=ArraySize(g_pos) || IsPendingType(g_pos[i].type))
      return;
   double step=VolStep();
   lots=MathMin(NormalizeDouble(MathFloor(lots/step+1e-9)*step,VolDigits(step)),g_pos[i].lots);
   if(lots<=0.0)
     {
      SetMsg("Close volume below lot step");
      return;
     }
   bool full=(g_pos[i].lots-lots<VolMin()-1e-9);
   if(full)
      lots=g_pos[i].lots;
   bool buy=(g_pos[i].type==RP_BUY);
   double pnl=(buy ? price-g_pos[i].entry : g_pos[i].entry-price)*MoneyPerPrice()*lots;
   double comm=InpCommissionPerLot*lots;
   g_balance+=pnl-comm;
   g_pos[i].realized+=pnl-comm;
   g_pos[i].comm+=comm;
   g_pos[i].lots=NormalizeDouble(g_pos[i].lots-lots,VolDigits(step));
   g_pos[i].partials+=(g_pos[i].partials=="" ? "" : ";")+TStr(SimTime())+" "+LotStr(lots)+"@"+Px(price)+"="+Mn(pnl-comm)+"("+reason+")";
   if(!full)
     {
      //--- v1.7: partial-close log (share of the initial size + R at the close price); reason via the strip
      double pct=(g_pos[i].initLots>0.0 ? lots/g_pos[i].initLots*100.0 : 0.0);
      double rNow=PosR(i,(buy ? price-g_pos[i].entry : g_pos[i].entry-price));
      g_pos[i].pcLog+=(g_pos[i].pcLog=="" ? "" : ";")+DoubleToString(pct,0)+"%@"+(rNow>=0.0 ? "+" : "")+D2(rNow)+"R "+
                      TimeToString(SimTime(),TIME_MINUTES)+"(-)";
      RsBegin(1,g_pos[i].id,"Why? #"+IntegerToString(g_pos[i].id)+" "+DoubleToString(pct,0)+"%");
     }
   EventWrite(g_pos[i].id,(full ? "close" : "partial"),"",Px(price),lots,price,pnl-comm,reason);
   SetMsg("#"+IntegerToString(g_pos[i].id)+" "+(full ? "closed " : "partial ")+LotStr(lots)+" @ "+Px(price)+" P/L "+Mn(pnl-comm)+" ("+reason+")");
   if(full)
     {
      RuOnClose(g_pos[i],price,reason);
      JournalWriteTrade(g_pos[i],SimTime(),price,reason);
      ReviewAddClosed(g_pos[i],SimTime(),price,reason);
      if(g_rsKind!=0 && g_rsId==g_pos[i].id && g_rsKind==2)
         RsEnd();
      RemovePos(i);
     }
   TradeLinesRedraw();
   SaveAccount();
  }

void CancelPending(int i,string reason)
  {
   EventWrite(g_pos[i].id,"cancel",TypeName(g_pos[i].type),"",g_pos[i].lots,g_pos[i].entry,0.0,reason);
   //--- spec 6.2.2: every model must be journaled, including "not filled"
   if(g_pos[i].nSt==0 || g_pos[i].nSt==5)
      g_pos[i].nSt=5;
   if(g_pos[i].aSt==0 || g_pos[i].aSt==5)
      g_pos[i].aSt=5;
   if(g_pos[i].vSt==0 || g_pos[i].vSt==5)
      g_pos[i].vSt=5;
   JournalWriteTrade(g_pos[i],SimTime(),g_pos[i].entry,"not filled ("+reason+")");
   SetMsg("#"+IntegerToString(g_pos[i].id)+" cancelled");
   RemovePos(i);
   TradeLinesRedraw();
   SaveAccount();
  }

void CloseWhole(int i,string reason)
  {
   if(IsPendingType(g_pos[i].type))
      CancelPending(i,reason);
   else
      ClosePart(i,g_pos[i].lots,(g_pos[i].type==RP_BUY ? g_bid : g_ask),reason);
  }

void CloseAll()
  {
   for(int i=ArraySize(g_pos)-1; i>=0; i--)
      if(g_pos[i].sym==g_src)
         CloseWhole(i,"close_all");
  }

void ClosePct(double pct)
  {
   int i=FindPos(g_selId);
   if(i<0)
     {
      SetMsg("No position selected");
      return;
     }
   if(IsPendingType(g_pos[i].type))
     {
      SetMsg("Partial close needs a filled position");
      return;
     }
   double lots=g_pos[i].lots*pct/100.0;
   ClosePart(i,lots,(g_pos[i].type==RP_BUY ? g_bid : g_ask),"partial_"+DoubleToString(pct,0)+"%");
  }

//--- modify SL (0), TP (1) or pending entry (2)
bool ModifyLevel(int i,int which,double price,string source)
  {
   int dg=SymDigits();
   price=(price>0.0 ? NormalizeDouble(price,dg) : 0.0);
   if(which==2)
     {
      if(!IsPendingType(g_pos[i].type))
         return false;
      int dir=(IsBuyType(g_pos[i].type) ? 1 : -1);
      int nt=PendingType(dir,price);
      if(!ValidLevel(nt,price,0,g_pos[i].sl) || !ValidLevel(nt,price,1,g_pos[i].tp))
        {
         SetMsg("Entry would cross SL/TP - rejected");
         return false;
        }
      string old=Px(g_pos[i].entry);
      g_pos[i].entry=price;
      g_pos[i].type=nt;
      EventWrite(g_pos[i].id,"entry_move",old,Px(price),g_pos[i].lots,price,0.0,TypeName(nt)+" "+source);
     }
   else
     {
      if(!ValidLevel(g_pos[i].type,g_pos[i].entry,which,price))
        {
         SetMsg((which==0 ? "SL" : "TP")+string(" on wrong side of price - rejected"));
         return false;
        }
      string old=Px(which==0 ? g_pos[i].sl : g_pos[i].tp);
      //--- v1.7: SL moves by hand are logged in R (+ = towards profit); reason via the strip
      if(which==0 && g_pos[i].sl>0.0 && price>0.0 && (source=="drag" || source=="breakeven"))
        {
         bool b=IsBuyType(g_pos[i].type);
         double mvR=PosR(i,(b ? price-g_pos[i].sl : g_pos[i].sl-price));
         string mv=(mvR>=0.0 ? "+" : "")+D2(mvR)+"R";
         g_pos[i].slLog+=(g_pos[i].slLog=="" ? "" : ";")+(source=="breakeven" ? "BE " : "")+mv+" "+TimeToString(SimTime(),TIME_MINUTES)+"(-)";
         RsBegin(2,g_pos[i].id,"Why? #"+IntegerToString(g_pos[i].id)+" SL "+mv);
        }
      if(which==0)
         g_pos[i].sl=price;
      else
         g_pos[i].tp=price;
      EventWrite(g_pos[i].id,(which==0 ? "sl_move" : "tp_move"),old,Px(price),g_pos[i].lots,price,0.0,source);
     }
   g_selId=g_pos[i].id;
   SaveAccount();
   return true;
  }

void BreakEven()
  {
   int i=FindPos(g_selId);
   if(i<0 || IsPendingType(g_pos[i].type))
     {
      SetMsg("Select a filled position for BE");
      return;
     }
   if(ModifyLevel(i,0,g_pos[i].entry,"breakeven"))
      SetMsg("#"+IntegerToString(g_pos[i].id)+" SL -> breakeven");
   TradeLinesRedraw();
  }

void AddMissingSLTP()
  {
   int i=FindPos(g_selId);
   if(i<0)
     {
      SetMsg("No position selected");
      return;
     }
   double d=g_slPts*SymPoint();
   bool buy=IsBuyType(g_pos[i].type);
   double ref=(IsPendingType(g_pos[i].type) ? g_pos[i].entry : (buy ? g_bid : g_ask));
   if(g_pos[i].sl<=0.0)
      ModifyLevel(i,0,(buy ? ref-d : ref+d),"add");
   if(g_pos[i].tp<=0.0)
      ModifyLevel(i,1,(buy ? ref+d*g_rr : ref-d*g_rr),"add");
   TradeLinesRedraw();
  }

//--- evaluate pendings / SL / TP on every replay tick (gap-aware: fills at the tick price)
void EngineOnTick()
  {
   ReviewOnTick();
   //--- the covering candle reads M5 bars: evaluate it at most every 2 simulated seconds
   bool ccNow=(g_simMsc>=g_ccNextMsc);
   if(ccNow)
      g_ccNextMsc=g_simMsc+2000;
   for(int i=ArraySize(g_pos)-1; i>=0; i--)
     {
      if(i>=ArraySize(g_pos))
         continue;
      if(g_pos[i].sym!=g_src)
         continue;
      int type=g_pos[i].type;
      if(IsPendingType(type))
        {
         bool trig=false;
         double fill=0.0;
         if(type==RP_BUY_LIMIT && g_ask<=g_pos[i].entry)
           { trig=true; fill=g_ask; }
         if(type==RP_BUY_STOP && g_ask>=g_pos[i].entry)
           { trig=true; fill=g_ask; }
         if(type==RP_SELL_LIMIT && g_bid>=g_pos[i].entry)
           { trig=true; fill=g_bid; }
         if(type==RP_SELL_STOP && g_bid<=g_pos[i].entry)
           { trig=true; fill=g_bid; }
         if(trig)
            FillPending(i,fill);
         continue;
        }
      bool buy=(type==RP_BUY);
      double px=(buy ? g_bid : g_ask);
      double mv=(buy ? px-g_pos[i].entry : g_pos[i].entry-px);
      if(mv>g_pos[i].mfe)
         g_pos[i].mfe=mv;
      if(g_pos[i].r1Sec==0 && g_pos[i].initSL>0.0 && g_pos[i].mfe>=MathAbs(g_pos[i].entry-g_pos[i].initSL))
         g_pos[i].r1Sec=(int)(SimTime()-g_pos[i].filled);
      if(-mv>g_pos[i].mae)
        {
         g_pos[i].mae=-mv;
         g_pos[i].worstPx=px;          // v1.9: the worst price after the entry
         g_pos[i].worstT=SimTime();
        }
      RuScnTick(i);
      if(ccNow)
         RuCoverTick(i);               // v1.9: covering candle rule (spec 7.3)
      double sl=g_pos[i].sl;
      double tp=g_pos[i].tp;
      if(sl>0.0 && ((buy && g_bid<=sl) || (!buy && g_ask>=sl)))
        {
         ClosePart(i,g_pos[i].lots,px,(MathAbs(sl-g_pos[i].entry)<SymPoint()*0.5 ? "BE" : "SL"));
         continue;
        }
      if(tp>0.0 && ((buy && g_bid>=tp) || (!buy && g_ask<=tp)))
        {
         ClosePart(i,g_pos[i].lots,px,"TP");
         continue;
        }
     }
  }

//+------------------------------------------------------------------+
//| trade lines                                                       |
//+------------------------------------------------------------------+
int ReplayCharts(long &ids[])
  {
   ArrayResize(ids,0);
   int n=0;
   long c=ChartFirst();
   while(c>=0)
     {
      if(ChartSymbol(c)==g_sym)
        {
         ArrayResize(ids,n+1);
         ids[n]=c;
         n++;
        }
      c=ChartNext(c);
     }
   return n;
  }

void DrawHLine(long cid,string name,double price,color c,ENUM_LINE_STYLE st,int width,bool selectable,string text)
  {
   if(ObjectFind(cid,name)<0)
      ObjectCreate(cid,name,OBJ_HLINE,0,0,price);
   ObjectSetDouble(cid,name,OBJPROP_PRICE,price);
   ObjectSetInteger(cid,name,OBJPROP_COLOR,c);
   ObjectSetInteger(cid,name,OBJPROP_STYLE,st);
   ObjectSetInteger(cid,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(cid,name,OBJPROP_BACK,false);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,selectable);
   ObjectSetInteger(cid,name,OBJPROP_SELECTED,selectable);
   ObjectSetInteger(cid,name,OBJPROP_ZORDER,10);
   ObjectSetString(cid,name,OBJPROP_TEXT,text);
   ObjectSetString(cid,name,OBJPROP_TOOLTIP,text);
  }

void DrawText(long cid,string name,datetime t,double price,string text,color c)
  {
   if(ObjectFind(cid,name)<0)
      ObjectCreate(cid,name,OBJ_TEXT,0,t,price);
   ObjectSetInteger(cid,name,OBJPROP_TIME,t);
   ObjectSetDouble(cid,name,OBJPROP_PRICE,price);
   ObjectSetString(cid,name,OBJPROP_TEXT,text);
   ObjectSetInteger(cid,name,OBJPROP_COLOR,c);
   ObjectSetInteger(cid,name,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(cid,name,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
   ObjectSetInteger(cid,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(cid,name,OBJPROP_BACK,false);
  }

void TradeLinesRedrawChart(long cid)
  {
   bool main=(cid==ChartID());
   ObjectsDeleteAll(cid,"RP_L_");
   int n=ArraySize(g_pos);
   for(int i=0; i<n; i++)
     {
      if(g_pos[i].sym!=g_src)
         continue;
      string id=IntegerToString(g_pos[i].id);
      bool pend=IsPendingType(g_pos[i].type);
      bool sel=(g_pos[i].id==g_selId);
      string tag="#"+id+" "+TypeName(g_pos[i].type)+" "+LotStr(g_pos[i].lots);
      DrawHLine(cid,"RP_L_EN_"+id,g_pos[i].entry,(pend ? clrGold : clrDodgerBlue),(pend ? STYLE_DASH : STYLE_SOLID),(sel ? 2 : 1),main && pend,tag+" entry");
      if(g_pos[i].sl>0.0)
         DrawHLine(cid,"RP_L_SL_"+id,g_pos[i].sl,clrRed,STYLE_DASH,(sel ? 2 : 1),main,tag+" SL");
      if(g_pos[i].tp>0.0)
         DrawHLine(cid,"RP_L_TP_"+id,g_pos[i].tp,clrLimeGreen,STYLE_DASH,(sel ? 2 : 1),main,tag+" TP");
      RuDrawPosLines(cid,i);
     }
   UpdateLineLabelsChart(cid);
   ChartRedraw(cid);
  }

void TradeLinesRedraw()
  {
   long ids[];
   int n=ReplayCharts(ids);
   for(int k=0; k<n; k++)
      TradeLinesRedrawChart(ids[k]);
  }

//--- text labels with live money values next to the lines
void UpdateLineLabelsChart(long cid)
  {
   datetime t=SimTime()+PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(cid))*2;
   double mpp=MoneyPerPrice();
   int n=ArraySize(g_pos);
   for(int i=0; i<n; i++)
     {
      if(g_pos[i].sym!=g_src)
         continue;
      string id=IntegerToString(g_pos[i].id);
      bool buy=IsBuyType(g_pos[i].type);
      double R=(g_pos[i].initSL>0.0 ? MathAbs(g_pos[i].entry-g_pos[i].initSL) : 0.0);
      string en="#"+id+" "+TypeName(g_pos[i].type)+" "+LotStr(g_pos[i].lots);
      if(!IsPendingType(g_pos[i].type))
         en+="  P/L "+Mn(PosPnl(g_pos[i]))+(R>0.0 ? " ("+D2((buy ? (g_bid-g_pos[i].entry) : (g_pos[i].entry-g_ask))/R)+"R)" : "");
      double curSL=(g_pos[i].sl>0.0 ? MathAbs(g_pos[i].entry-g_pos[i].sl) : 0.0);
      if(curSL>0.0 && g_pos[i].tp>0.0)
         en+="  RR now "+D2(MathAbs(g_pos[i].tp-g_pos[i].entry)/curSL);
      DrawText(cid,"RP_L_tEN_"+id,t,g_pos[i].entry,en,clrDodgerBlue);
      if(g_pos[i].sl>0.0)
        {
         double m=(buy ? g_pos[i].sl-g_pos[i].entry : g_pos[i].entry-g_pos[i].sl)*mpp*g_pos[i].lots;
         string s="SL "+Mn(m)+(R>0.0 ? " ("+D2((buy ? g_pos[i].sl-g_pos[i].entry : g_pos[i].entry-g_pos[i].sl)/R)+"R)" : "");
         DrawText(cid,"RP_L_tSL_"+id,t,g_pos[i].sl,s,clrRed);
        }
      else
         ObjectDelete(cid,"RP_L_tSL_"+id);
      if(g_pos[i].tp>0.0)
        {
         double m=(buy ? g_pos[i].tp-g_pos[i].entry : g_pos[i].entry-g_pos[i].tp)*mpp*g_pos[i].lots;
         string s="TP +"+Mn(m)+(R>0.0 ? " ("+D2((buy ? g_pos[i].tp-g_pos[i].entry : g_pos[i].entry-g_pos[i].tp)/R)+"R)" : "");
         DrawText(cid,"RP_L_tTP_"+id,t,g_pos[i].tp,s,clrLimeGreen);
        }
      else
         ObjectDelete(cid,"RP_L_tTP_"+id);
     }
  }

//+------------------------------------------------------------------+
//| v1.9 trade plan: three entry models (Normal / AGGR / V-AGGR)      |
//|                                                                  |
//| Each model has its own Entry, SL and TP line and its own MAIN     |
//| button (spec 6.1). The Normal model is the reference plan; AGGR   |
//| and V-AGGR start at InpAggrFactor / InpVAggrFactor x the Normal   |
//| stop distance. Every line can be dragged; a dragged line keeps    |
//| its price ("manual").                                             |
//+------------------------------------------------------------------+
//--- default SL distance (price): ATR mode or the "SL pt" field
double PlanDefaultSLDist()
  {
   if(g_slAtr)
     {
      MqlRates r[];
      int n=GetReplayRates((ENUM_TIMEFRAMES)_Period,20,r);
      double atr=IctATR(r,n,14);
      if(atr>0.0)
         return atr*MathMax(0.1,InpPlanSLAtrMult);
     }
   double d=g_slPts*SymPoint();
   if(d<=0.0)
      d=150*SymPoint();
   return d;
  }

string ModelName(int m)
  {
   return (m==RP_M_NORMAL ? "Normal" : (m==RP_M_AGGR ? "AGGR" : "V-AGGR"));
  }

string ModelTag(int m)
  {
   return (m==RP_M_NORMAL ? "NORMAL" : (m==RP_M_AGGR ? "AGGR" : "V-AGGR"));
  }

color ModelColor(int m)
  {
   return (m==RP_M_NORMAL ? clrDodgerBlue : (m==RP_M_AGGR ? InpColAggr : InpColVAggr));
  }

double ModelFactor(int m)
  {
   if(m==RP_M_AGGR)
      return MathMax(0.02,InpAggrFactor);
   if(m==RP_M_VAGGR)
      return MathMax(0.02,InpVAggrFactor);
   return 1.0;
  }

//--- object suffixes: "" / "XA" / "XV" for the lines, "N" / "XA" / "XV" for the labels
string PSfx(int m)
  {
   return (m==RP_M_NORMAL ? "" : (m==RP_M_AGGR ? "XA" : "XV"));
  }

string PSfxL(int m)
  {
   return (m==RP_M_NORMAL ? "N" : (m==RP_M_AGGR ? "XA" : "XV"));
  }

string PLine(int m,string part)
  {
   return "RP_P_"+PSfx(m)+part;
  }

string PLabelNm(int m,string part)
  {
   return "RP_P_t"+PSfxL(m)+part;
  }

bool PlanActive()
  {
   return (g_planActive && ObjectFind(0,"RP_P_EN")>=0);
  }

//--- the three line sets of one model exist
bool PlanModelHas(int m)
  {
   return (ObjectFind(0,PLine(m,"E"))>=0 && ObjectFind(0,PLine(m,"S"))>=0 && ObjectFind(0,PLine(m,"T"))>=0);
  }

string PlanEntryTextM(int m)
  {
   return ModelTag(m)+" "+(g_planDir>0 ? "BUY" : "SELL")+(g_planPending ? " PENDING" : " MARKET");
  }

//--- create the three lines of model m at the plan defaults
void PlanModelInit(int m,double en,double dist)
  {
   int dg=SymDigits();
   double d=dist*ModelFactor(m);
   double rr=PlanTargetR();
   color cEn=(m==RP_M_NORMAL ? clrGold : ModelColor(m));
   color cSl=(m==RP_M_NORMAL ? clrRed : ModelColor(m));
   color cTp=(m==RP_M_NORMAL ? clrLimeGreen : ModelColor(m));
   ENUM_LINE_STYLE st=(m==RP_M_NORMAL ? STYLE_SOLID : STYLE_DOT);
   DrawHLine(0,PLine(m,"E"),en,cEn,(g_planPending ? STYLE_SOLID : (m==RP_M_NORMAL ? STYLE_DASH : STYLE_DOT)),
             (g_planPending ? 2 : 1),g_planPending,PlanEntryTextM(m));
   DrawHLine(0,PLine(m,"S"),NormalizeDouble(en-g_planDir*d,dg),cSl,st,2,true,ModelTag(m)+" SL");
   DrawHLine(0,PLine(m,"T"),NormalizeDouble(en+g_planDir*d*rr,dg),cTp,st,2,true,ModelTag(m)+" TP");
  }

//--- show / hide a model: the lines stay (the journal needs their levels),
//--- OBJPROP_TIMEFRAMES=OBJ_NO_PERIODS hides them on every timeframe
void PlanModelShow(int m,bool on)
  {
   string nm[3]= {PLine(m,"E"),PLine(m,"S"),PLine(m,"T")};
   string lb[3]= {PLabelNm(m,"E"),PLabelNm(m,"S"),PLabelNm(m,"T")};
   for(int i=0; i<3; i++)
     {
      if(ObjectFind(0,nm[i])>=0)
        {
         ObjectSetInteger(0,nm[i],OBJPROP_TIMEFRAMES,(on ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS));
         ObjectSetInteger(0,nm[i],OBJPROP_SELECTABLE,(on && (i>0 || g_planPending)));
        }
      if(ObjectFind(0,lb[i])>=0)
         ObjectSetInteger(0,lb[i],OBJPROP_TIMEFRAMES,(on ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS));
     }
  }

void PlanModelDelete(int m)
  {
   ObjectDelete(0,PLine(m,"E"));
   ObjectDelete(0,PLine(m,"S"));
   ObjectDelete(0,PLine(m,"T"));
   ObjectDelete(0,PLabelNm(m,"E"));
   ObjectDelete(0,PLabelNm(m,"S"));
   ObjectDelete(0,PLabelNm(m,"T"));
  }

//--- TP R of the plan (panel "TP R" field, default InpDefaultTP_R)
double PlanTargetR()
  {
   if(g_rr>0.0)
      return g_rr;
   return (InpDefaultTP_R>0.0 ? InpDefaultTP_R : 3.0);
  }

bool PlanGetModel(int m,double &en,double &sl,double &tp)
  {
   if(!PlanModelHas(m))
      return false;
   en=ObjectGetDouble(0,PLine(m,"E"),OBJPROP_PRICE);
   sl=ObjectGetDouble(0,PLine(m,"S"),OBJPROP_PRICE);
   tp=ObjectGetDouble(0,PLine(m,"T"),OBJPROP_PRICE);
   return true;
  }

//--- live numbers of model m. returns false + reason when it cannot be confirmed
bool PlanCalcModel(int m,double &en,double &sl,double &tp,double &lots,double &risk,double &rr,string &why)
  {
   why="";
   lots=0.0;
   risk=0.0;
   rr=0.0;
   en=0.0;
   sl=0.0;
   tp=0.0;
   if(!PlanGetModel(m,en,sl,tp))
     {
      why="model lines are not on the chart";
      return false;
     }
   if(!g_planPending)
      en=(g_planDir>0 ? g_ask : g_bid);
   double slD=(g_planDir>0 ? en-sl : sl-en);
   double tpD=(g_planDir>0 ? tp-en : en-tp);
   if(slD>0.0)
      rr=tpD/slD;
   lots=CalcLots(MathMax(slD,0.0),risk);
   if(slD<=0.0)
      why="SL is on the wrong side of the entry";
   else if(tpD<=0.0)
      why="TP is on the wrong side of the entry";
   else if(!g_planPending && ((g_planDir>0 && g_bid<=sl) || (g_planDir<0 && g_ask>=sl)))
      why="price is already beyond the SL";
   return (why=="");
  }

//--- levels of model m for a new order. A model whose lines are not on the chart is
//--- derived from the Normal reference (spec 6.2.1: all three models are recorded)
bool PlanLevels(int m,double &en,double &sl,double &tp)
  {
   if(PlanGetModel(m,en,sl,tp))
     {
      if(!g_planPending)
         en=(g_planDir>0 ? g_ask : g_bid);
      return true;
     }
   double nEn,nSl,nTp;
   if(!PlanGetModel(RP_M_NORMAL,nEn,nSl,nTp))
      return false;
   if(!g_planPending)
      nEn=(g_planDir>0 ? g_ask : g_bid);
   double d=MathAbs(nEn-nSl)*ModelFactor(m);
   en=nEn;
   sl=NormalizeDouble(en-g_planDir*d,SymDigits());
   tp=NormalizeDouble(en+g_planDir*d*PlanTargetR(),SymDigits());
   return true;
  }

//--- the automatic TP of model m stays at PlanTargetR() x its own SL distance
void PlanAutoTPM(int m)
  {
   if(!g_planActive || g_manTP[m] || ObjectFind(0,PLine(m,"T"))<0)
      return;
   double en,sl,tp;
   if(!PlanGetModel(m,en,sl,tp))
      return;
   if(!g_planPending)
      en=(g_planDir>0 ? g_ask : g_bid);
   double slD=(g_planDir>0 ? en-sl : sl-en);
   if(slD<=0.0)
      return;
   ObjectSetDouble(0,PLine(m,"T"),OBJPROP_PRICE,NormalizeDouble(en+g_planDir*slD*PlanTargetR(),SymDigits()));
  }

//--- chart labels of model m
void PlanLabelsM(int m)
  {
   if(ObjectFind(0,PLine(m,"E"))<0)
      return;
   double en=0.0,sl=0.0,tp=0.0,lots=0.0,risk=0.0,rr=0.0;
   string why;
   bool ok=PlanCalcModel(m,en,sl,tp,lots,risk,rr,why);
   if(!ok)
     {
      //--- an OFF model may be invalid at this price: show its levels without R
      PlanLevels(m,en,sl,tp);
      lots=0.0;
      risk=0.0;
      rr=0.0;
     }
   if(!g_planPending && ok)
      ObjectSetDouble(0,PLine(m,"E"),OBJPROP_PRICE,en);
   datetime t=SimTime()+PeriodSeconds((ENUM_TIMEFRAMES)_Period)*2;
   double mpp=MoneyPerPrice();
   double slD=MathAbs(en-sl);
   double tpD=(g_planDir>0 ? tp-en : en-tp);
   color cEn=(m==RP_M_NORMAL ? clrDodgerBlue : ModelColor(m));
   color cSl=(m==RP_M_NORMAL ? clrRed : ModelColor(m));
   color cTp=(m==RP_M_NORMAL ? clrLimeGreen : ModelColor(m));
   string tag=ModelTag(m)+" ";
   string head=tag+(g_planDir>0 ? "BUY " : "SELL ")+(g_planPending ? TypeName(PendingType(g_planDir,en))+" " : "market ")+
               (lots>0.0 ? LotStr(lots)+" lots   risk "+Mn(risk) : "off");
   DrawText(0,PLabelNm(m,"E"),t,en,head,cEn);
   DrawText(0,PLabelNm(m,"S"),t,sl,tag+"SL  -1R"+(risk>0.0 ? "  -"+Mn(risk) : "")+"   "+DoubleToString(slD/SymPoint(),0)+" pt",cSl);
   DrawText(0,PLabelNm(m,"T"),t,tp,tag+"TP  "+(slD>0.0 ? D2(rr)+"R" : "?")+
            (slD>0.0 && lots>0.0 && RRBelowMin(rr) ? " (R<"+DoubleToString(MinRR(),1)+"!)" : "")+
            (g_manTP[m] ? " manual" : " (auto)")+(tpD>0.0 && lots>0.0 ? "  +"+Mn(tpD*mpp*lots) : "")+
            "   "+DoubleToString(MathAbs(tpD)/SymPoint(),0)+" pt",cTp);
   ObjectSetInteger(0,PLabelNm(m,"E"),OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,PLabelNm(m,"S"),OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,PLabelNm(m,"T"),OBJPROP_FONTSIZE,9);
   if(!ok)
      ObjectSetString(0,PLabelNm(m,"E"),OBJPROP_TEXT,tag+"! "+why);
   //--- the labels of a model that is OFF are hidden together with its lines
   PlanModelShow(m,g_modelOn[m]);
  }

//--- move the market entries and refresh the automatic levels (4x/s and on drag)
void PlanUpdate()
  {
   if(!g_planActive)
      return;
   if(ObjectFind(0,"RP_P_EN")<0)
     {
      g_planActive=false;
      return;
     }
   double en0=ObjectGetDouble(0,"RP_P_EN",OBJPROP_PRICE);
   double live=(g_planDir>0 ? g_ask : g_bid);
   if(!g_planPending && !g_manE[RP_M_NORMAL])
     {
      en0=live;
      ObjectSetDouble(0,"RP_P_EN",OBJPROP_PRICE,en0);
     }
   double refDist=MathAbs(en0-ObjectGetDouble(0,"RP_P_SL",OBJPROP_PRICE));
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(!PlanModelHas(m))
         continue;
      if(m>0 && !g_manE[m])
         ObjectSetDouble(0,PLine(m,"E"),OBJPROP_PRICE,(g_planPending ? en0 : live));
      if(m>0 && !g_manSL[m])
        {
         double e=ObjectGetDouble(0,PLine(m,"E"),OBJPROP_PRICE);
         double d=refDist*ModelFactor(m);
         if(d>0.0)
            ObjectSetDouble(0,PLine(m,"S"),OBJPROP_PRICE,NormalizeDouble(e-g_planDir*d,SymDigits()));
        }
      PlanAutoTPM(m);
      PlanLabelsM(m);
     }
   ChartRedraw(0);
  }

string PlanInfoM(int m)
  {
   double en,sl,tp,lots,risk,rr;
   string why;
   string tag=(g_modelOn[m] ? "" : "(off) ");
   if(!PlanCalcModel(m,en,sl,tp,lots,risk,rr,why))
      return tag+ModelName(m)+": "+why;
   return tag+ModelName(m)+" "+LotStr(lots)+" lots risk "+Mn(risk)+" TP "+D2(rr)+"R"+
          (RRBelowMin(rr) ? " R<"+DoubleToString(MinRR(),1)+"!" : "");
  }

string PlanInfo()
  {
   if(!g_planActive)
     {
      double rm=0.0;
      double d=PlanDefaultSLDist();
      double l=CalcLots(d,rm);
      return "Default SL "+DoubleToString(d/SymPoint(),0)+"pt"+(g_slAtr ? " (ATR)" : "")+" -> "+LotStr(l)+" lots, risk "+Mn(rm);
     }
   string r="";
   for(int m=0; m<RP_NMODEL; m++)
      if(g_modelOn[m])
         r+=(r=="" ? "" : " | ")+PlanInfoM(m);
   return (r=="" ? "No model ON - press Normal / AGGR / V-AGGR" : r);
  }

//--- planned R of model m (0 = no valid plan)
double PlanRRModel(int m)
  {
   if(!g_planActive)
      return 0.0;
   double en,sl,tp,lots,risk,rr;
   string why;
   PlanCalcModel(m,en,sl,tp,lots,risk,rr,why);
   return (rr>0.0 ? rr : 0.0);
  }

//--- the lowest R of the models CONFIRM would open (for the warning colour)
double PlanRRMin()
  {
   double r=0.0;
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(!g_modelOn[m])
         continue;
      double x=PlanRRModel(m);
      if(x>0.0 && (r<=0.0 || x<r))
         r=x;
     }
   return r;
  }

//--- one-line description of model m (journal "other_scenario")
string PlanScnText(int m)
  {
   double en,sl,tp,lots,risk,rr;
   string why;
   if(!PlanCalcModel(m,en,sl,tp,lots,risk,rr,why))
      return ModelName(m)+" invalid ("+why+")";
   return ModelName(m)+" entry "+Px(en)+" SL "+Px(sl)+" TP "+Px(tp)+" R "+D2(rr);
  }

//--- which models CONFIRM opens
string PlanOpenText()
  {
   string r="";
   for(int m=0; m<RP_NMODEL; m++)
      if(g_modelOn[m])
         r+=(r=="" ? "" : "+")+ModelName(m);
   return (r=="" ? "" : " ("+r+")");
  }

//--- CONFIRM: one real trade for every model that is ON, each with the full Risk%
void PlanConfirm()
  {
   if(!g_planActive)
     {
      SetErr("No plan - press BUY or SELL first");
      return;
     }
   int nOn=0;
   for(int m=0; m<RP_NMODEL; m++)
      if(g_modelOn[m])
         nOn++;
   if(nOn==0)
     {
      SetErr("Turn on at least one model (Normal / AGGR / V-AGGR)");
      return;
     }
   //--- levels of all three models: the journal records them even for the OFF ones
   double en[RP_NMODEL],sl[RP_NMODEL],tp[RP_NMODEL];
   for(int m=0; m<RP_NMODEL; m++)
     {
      g_modelEn[m]=0.0;
      g_modelSL[m]=0.0;
      g_modelTP[m]=0.0;
      if(PlanLevels(m,en[m],sl[m],tp[m]))
        {
         g_modelEn[m]=en[m];
         g_modelSL[m]=sl[m];
         g_modelTP[m]=tp[m];
        }
     }
   //--- every ON model must be valid before anything opens
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(!g_modelOn[m])
         continue;
      double lots,risk,rr;
      string why;
      if(!PlanCalcModel(m,en[m],sl[m],tp[m],lots,risk,rr,why))
        {
         SetErr("Cannot confirm "+ModelName(m)+": "+why);
         return;
        }
      g_modelLots[m]=lots;
      g_modelRisk[m]=risk;
     }
   int opened=0;
   string lastErr="";
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(!g_modelOn[m])
         continue;
      //--- spec 6.2.2: the journal of each trade carries the plans of the OTHER models
      string alt="";
      for(int q=0; q<RP_NMODEL; q++)
         if(q!=m && g_modelEn[q]>0.0)
            alt+=(alt=="" ? "" : "; ")+PlanScnText(q);
      if(OpenOrder(g_planDir,g_planPending,en[m],sl[m],tp[m],ModelName(m),alt))
         opened++;
      else
         lastErr=g_msg;
     }
   if(opened>0)
     {
      SetMsg("CONFIRM: "+IntegerToString(opened)+" trade(s) opened"+PlanOpenText()+", each with "+D2(g_riskPct)+"% risk");
      PlanStop();
     }
   else
      SetErr("Cannot confirm: "+lastErr);
  }

//--- show / hide the lines of one model (its MAIN button)
void PlanSetModelOn(int m,bool on)
  {
   if(m<0 || m>=RP_NMODEL)
      return;
   g_modelOn[m]=on;
   if(g_planActive)
     {
      if(PlanModelHas(m))
         PlanModelShow(m,on);
      PlanUpdate();
     }
  }

void PlanToggleModel(int m)
  {
   PlanSetModelOn(m,!g_modelOn[m]);
  }

//--- a plan line was dragged: it stops following the plan ("manual")
void PlanMarkManual(string nm)
  {
   int m=-1;
   string part="";
   if(nm=="RP_P_EN")
     {
      m=RP_M_NORMAL;
      part="E";
     }
   else if(nm=="RP_P_SL")
     {
      m=RP_M_NORMAL;
      part="S";
     }
   else if(nm=="RP_P_TP")
     {
      m=RP_M_NORMAL;
      part="T";
     }
   else if(StringFind(nm,"RP_P_XA")==0)
     {
      m=RP_M_AGGR;
      part=StringSubstr(nm,StringLen(nm)-1);
     }
   else if(StringFind(nm,"RP_P_XV")==0)
     {
      m=RP_M_VAGGR;
      part=StringSubstr(nm,StringLen(nm)-1);
     }
   else
      return;
   if(part=="E")
      g_manE[m]=true;
   else if(part=="S")
      g_manSL[m]=true;
   else if(part=="T")
      g_manTP[m]=true;
   if(ObjectFind(0,nm)>=0)
     {
      string t=ObjectGetString(0,nm,OBJPROP_TEXT);
      if(StringFind(t,"manual")<0)
        {
         ObjectSetString(0,nm,OBJPROP_TEXT,t+" manual");
         ObjectSetString(0,nm,OBJPROP_TOOLTIP,t+" manual");
        }
     }
  }

//--- the panel "TP R" field came back: every TP follows its own R again
//--- manual=true freezes the TP lines where they are, manual=false makes them automatic
void PlanSetTpManual(bool manual)
  {
   for(int m=0; m<RP_NMODEL; m++)
     {
      g_manTP[m]=manual;
      string nm=PLine(m,"T");
      if(ObjectFind(0,nm)>=0)
        {
         string t=ModelTag(m)+" TP"+(manual ? " manual" : "");
         ObjectSetString(0,nm,OBJPROP_TEXT,t);
         ObjectSetString(0,nm,OBJPROP_TOOLTIP,t);
        }
     }
  }

//--- start a plan for direction dir (1 buy, -1 sell)
void PlanStart(int dir)
  {
   if(g_pickMode)
     {
      SetMsg("Finish pick mode first");
      return;
     }
   ObjectsDeleteAll(0,"RP_P_");
   g_planDir=dir;
   g_planPending=g_pendMode;
   double en=(dir>0 ? g_ask : g_bid);
   double d=PlanDefaultSLDist();
   int dg=SymDigits();
   g_planActive=true;
   for(int m=0; m<RP_NMODEL; m++)
     {
      g_manE[m]=false;
      g_manSL[m]=false;
      g_manTP[m]=false;
     }
   //--- all three line sets exist from the start (the OFF ones are hidden), so the
   //--- journal can always record the three models (spec 6.2.1)
   for(int m=0; m<RP_NMODEL; m++)
     {
      PlanModelInit(m,NormalizeDouble((g_planPending ? en : (dir>0 ? g_ask : g_bid)),dg),d);
      PlanModelShow(m,g_modelOn[m]);
     }
   PlanUpdate();
   SetMsg("Set the SL"+(g_planPending ? " and the entries" : "")+" of the models you want, then CONFIRM"+
          PlanOpenText()+" - TP follows at "+D2(PlanTargetR())+"R (drag a TP to fix it)");
  }

void PlanStop()
  {
   ObjectsDeleteAll(0,"RP_P_");
   g_planActive=false;
   ChartRedraw(0);
  }

//--- after a timeframe change the plan lines are still on the chart: restore the flags
void PlanRestore()
  {
   g_planActive=(ObjectFind(0,"RP_P_EN")>=0 && ObjectFind(0,"RP_P_SL")>=0 && ObjectFind(0,"RP_P_TP")>=0);
   if(!g_planActive)
     {
      ObjectsDeleteAll(0,"RP_P_");
      return;
     }
   string t=ObjectGetString(0,"RP_P_EN",OBJPROP_TEXT);
   g_planDir=(StringFind(t,"SELL")>=0 ? -1 : 1);
   g_planPending=(StringFind(t,"PENDING")>=0);
   for(int m=0; m<RP_NMODEL; m++)
     {
      g_manE[m]=false;
      g_manSL[m]=false;
      g_manTP[m]=false;
      if(!PlanModelHas(m))
         continue;
      g_manE[m]=(StringFind(ObjectGetString(0,PLine(m,"E"),OBJPROP_TEXT),"manual")>=0);
      g_manSL[m]=(StringFind(ObjectGetString(0,PLine(m,"S"),OBJPROP_TEXT),"manual")>=0);
      g_manTP[m]=(StringFind(ObjectGetString(0,PLine(m,"T"),OBJPROP_TEXT),"manual")>=0);
      PlanModelShow(m,g_modelOn[m]);
     }
  }

//--- toggle pending / market while a plan is open
void PlanSetPending(bool pend)
  {
   g_pendMode=pend;
   if(!g_planActive)
      return;
   g_planPending=pend;
   for(int m=0; m<RP_NMODEL; m++)
     {
      if(!PlanModelHas(m))
         continue;
      DrawHLine(0,PLine(m,"E"),ObjectGetDouble(0,PLine(m,"E"),OBJPROP_PRICE),
                (m==RP_M_NORMAL ? clrGold : ModelColor(m)),
                (pend ? STYLE_SOLID : (m==RP_M_NORMAL ? STYLE_DASH : STYLE_DOT)),
                (pend ? 2 : 1),pend,PlanEntryTextM(m));
     }
   PlanUpdate();
  }

//--- BUY / SELL button
void MarketOrder(int dir)
  {
   if(InpOneClickTrade && !g_pendMode)
     {
      double d=PlanDefaultSLDist();
      double px=(dir>0 ? g_ask : g_bid);
      double rr=PlanTargetR();
      for(int m=0; m<RP_NMODEL; m++)
        {
         g_modelEn[m]=0.0;
         g_modelSL[m]=0.0;
         g_modelTP[m]=0.0;
        }
      g_modelEn[RP_M_NORMAL]=px;
      g_modelSL[RP_M_NORMAL]=px-dir*d;
      g_modelTP[RP_M_NORMAL]=px+dir*d*rr;
      OpenOrder(dir,false,px,px-dir*d,px+dir*d*rr,"Normal","");
      return;
     }
   PlanStart(dir);
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| v1.9 sharp candle recorder (spec 3.2)                             |
//|                                                                  |
//| The user clicks the sharp candle on the chart. The EA records the  |
//| timeframe, time and OHLC, how much of the candle the next up to 5  |
//| candles of the same TF covered, whether a close crossed the open   |
//| (or the close) of the sharp candle in the same TF or 1-2 lower    |
//| timeframes, and the origin block / swing the candle left.          |
//| The three Cover 75% states of spec 3.2.1 are stored in the detail  |
//| field of the Sharp Candle bias reason and in the journal.          |
//+------------------------------------------------------------------+
int TfIndexOf(ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_M1:  return ICT_TF_M1;
      case PERIOD_M5:  return ICT_TF_M5;
      case PERIOD_M15: return ICT_TF_M15;
      case PERIOD_M30: return ICT_TF_M30;
      case PERIOD_H1:  return ICT_TF_H1;
      case PERIOD_H4:  return ICT_TF_H4;
      case PERIOD_D1:  return ICT_TF_D1;
      case PERIOD_W1:  return ICT_TF_W1;
      case PERIOD_MN1: return ICT_TF_MN;
     }
   return -1;
  }

//--- close crossed the open (direction bull) of the sharp candle inside [tFrom,tTo] on tf
bool SharpCrossTf(ENUM_TIMEFRAMES tf,datetime tFrom,datetime tTo,bool bull,double openPx,int &bars)
  {
   bars=0;
   if(tf==PERIOD_CURRENT)
      return false;
   MqlRates r[];
   int n=GetReplayRates(tf,300,r);
   for(int i=0; i<n; i++)
     {
      if(r[i].time<tFrom || r[i].time>tTo)
         continue;
      bars++;
      if(bull && r[i].close>openPx)
         return true;
      if(!bull && r[i].close<openPx)
         return true;
     }
   return false;
  }

//--- the swing the sharp candle left (last opposite fractal before it on the same TF)
string SharpOrigin(ENUM_TIMEFRAMES tf,datetime tBar,bool bull)
  {
   MqlRates r[];
   int n=GetReplayRates(tf,400,r);
   int idx=-1;
   for(int i=0; i<n; i++)
      if(r[i].time==tBar)
        {
         idx=i;
         break;
        }
   if(idx<2)
      return "-";
   for(int i=idx-2; i>=2; i--)
     {
      if(bull)
        {
         //--- a swing low the sharp bullish candle left
         if(r[i].low<r[i-1].low && r[i].low<r[i-2].low && r[i].low<=r[i+1].low && r[i].low<=r[i+2].low)
            return "swing low "+Px(r[i].low)+" @ "+TStr(r[i].time);
        }
      else
        {
         if(r[i].high>r[i-1].high && r[i].high>r[i-2].high && r[i].high>=r[i+1].high && r[i].high>=r[i+2].high)
            return "swing high "+Px(r[i].high)+" @ "+TStr(r[i].time);
        }
     }
   //--- no fractal: fall back to the last opposite candle (a simple block)
   for(int i=idx-1; i>=MathMax(0,idx-40); i--)
     {
      if(bull && r[i].close<r[i].open)
         return "block "+Px(r[i].low)+"-"+Px(r[i].high)+" @ "+TStr(r[i].time);
      if(!bull && r[i].close>r[i].open)
         return "block "+Px(r[i].low)+"-"+Px(r[i].high)+" @ "+TStr(r[i].time);
     }
   return "-";
  }

//--- called on a chart click while "Sharp candle: click chart" is armed
void SharpPickAt(datetime t)
  {
   g_sharpPick=false;
   ENUM_TIMEFRAMES tf=(ENUM_TIMEFRAMES)_Period;
   int tfi=TfIndexOf(tf);
   if(tfi<ICT_TF_M1 || tfi>ICT_TF_MN)
     {
      SetErr("Sharp candle: click the candle on a normal timeframe chart (not on a range/renko chart)");
      return;
     }
   MqlRates r[];
   int n=GetReplayRates(tf,400,r);
   int idx=-1;
   for(int i=0; i<n; i++)
      if(r[i].time<=t)
         idx=i;
   if(idx<0 || idx>=n-1)
     {
      SetErr("Sharp candle: no closed candle at that time");
      return;
     }
   MqlRates dc=r[idx];
   bool bull=(dc.close>=dc.open);
   double rng=dc.high-dc.low;
   if(rng<=0.0)
      rng=SymPoint();
   //--- coverage: the deepest retracement into the sharp candle within the next 5 candles
   double cover=0.0;
   int used=0;
   for(int k=idx+1; k<n && k<=idx+5; k++)
     {
      double c=(bull ? (dc.high-r[k].low)/rng : (r[k].high-dc.low)/rng);
      if(c>cover)
         cover=c;
      used++;
     }
   if(cover>1.0)
      cover=1.0;
   if(cover<0.0)
      cover=0.0;
   //--- close beyond the open of the sharp candle: same TF, then 1 and 2 lower TFs
   datetime tFrom=dc.time+PeriodSeconds(tf);
   datetime tTo=(datetime)((long)dc.time+(long)6*PeriodSeconds(tf));
   datetime sim=SimTime();
   if(tTo>sim)
      tTo=sim;
   int bars=0;
   string cross="none";
   if(SharpCrossTf(tf,tFrom,tTo,bull,dc.open,bars))
      cross=TfName(tf);
   else
     {
      int lo1=(tfi>0 ? tfi-1 : -1);
      int lo2=(tfi>1 ? tfi-2 : -1);
      if(lo1>=0 && SharpCrossTf(IctTf(lo1),tFrom,tTo,bull,dc.open,bars))
         cross=IctTfName(lo1);
      else if(lo2>=0 && SharpCrossTf(IctTf(lo2),tFrom,tTo,bull,dc.open,bars))
         cross=IctTfName(lo2);
     }
   bool crossed=(cross!="none");
   //--- the three Cover 75% states (spec 3.2.1)
   int state=(cover>0.75 ? (crossed ? 1 : 2) : 3);
   g_shTopTf=TfName(tf);
   g_shTopTime=TStrS(dc.time);
   g_shTopOhlc="O "+Px(dc.open)+" H "+Px(dc.high)+" L "+Px(dc.low)+" C "+Px(dc.close);
   g_shTopOrigin=SharpOrigin(tf,dc.time,bull);
   g_shTopCover=cover*100.0;
   g_shTopState=state;
   g_shTopCross=cross;
   //--- spec 3.2.2: when no close crossed, the sharp candle is an entry option
   int mainTf=-1;
   for(int s=0; s<PlanMaxSlots(PG_REACT); s++)
      if(PlanSlotOn(PG_REACT,s))
        {
         mainTf=g_ps[PIdx(PG_REACT,s)].t;
         break;
        }
   if(crossed)
      g_shTopEntry="-";
   else
      g_shTopEntry=(mainTf>=0 && tfi>mainTf ? "Normal" : "AGGR");
   //--- store it in the Sharp Candle bias reason (enabled, detail = the state)
   int slot=-1;
   for(int s=0; s<PlanMaxSlots(PG_BIAS); s++)
      if(g_ps[PIdx(PG_BIAS,s)].a==BR_SHARP)
        {
         slot=s;
         break;
        }
   if(slot<0)
      slot=PlanAdd(PG_BIAS);
   if(slot>=0)
     {
      int i=PIdx(PG_BIAS,slot);
      g_ps[i].a=BR_SHARP;
      //--- spec 3.1 allows every timeframe, spec 3.2.1 stores M5 and above: a M1 candle
      //--- keeps M1 in the journal (sharp_tf) and stores M5 in the plan slot
      g_ps[i].t=(tfi>=ICT_TF_M5 ? tfi : ICT_TF_M5);
      if(g_ps[i].p<0)
         g_ps[i].p=1;
      g_ps[i].d=state-1;
      g_ps[i].en=1;
     }
   EventWrite(0,"sharp_candle","",g_shTopTf,g_shTopCover,dc.close,0.0,
              "time "+g_shTopTime+" "+g_shTopOhlc+" state "+IntegerToString(state)+
              " cross "+cross+" origin "+g_shTopOrigin+" entry "+g_shTopEntry);
   SetMsg("Sharp candle "+g_shTopTf+" "+g_shTopTime+"  cover "+D2(cover*100.0)+"%  state "+
          IntegerToString(state)+"/3  close beyond: "+cross+(crossed ? "" : " (entry option "+g_shTopEntry+")"));
  }

string SharpInfoText()
  {
   if(g_shTopState<=0)
      return "Sharp candle: none recorded (press the button, then click the candle)";
   string st=(g_shTopState==1 ? "Cover>75% + close beyond open" : (g_shTopState==2 ? "Cover>75%, no close beyond open" : "Cover<75%"));
   return "Sharp "+g_shTopTf+" "+g_shTopTime+"  cover "+D2(g_shTopCover)+"%  "+st+
          "  cross "+g_shTopCross+"  "+g_shTopOrigin+(g_shTopEntry!="-" ? "  entry "+g_shTopEntry : "");
  }
//+------------------------------------------------------------------+
