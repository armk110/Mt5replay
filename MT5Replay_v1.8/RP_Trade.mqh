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
   double risk=g_balance*g_riskPct*g_riskMult/100.0;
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
      if(g_ps[i].a<0 || g_ps[i].a>=RP_NARR)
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
      if(-mv>g_pos[i].mae)
         g_pos[i].mae=-mv;
      RuScnTick(i);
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
//| trade plan: SL/TP lines first, then CONFIRM                       |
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

//--- v1.7: two scenarios. s = 0 Aggressive (main lines RP_P_EN/SL/TP), s = 1 Conservative (RP_P_EN2/SL2/TP2)
string PSfx(int s)
  {
   return (s==0 ? "" : "2");
  }

string ScnName(int s)
  {
   return (s==0 ? "AGR" : "CON");
  }

bool PlanHas2()
  {
   return (g_planActive && ObjectFind(0,"RP_P_EN2")>=0 && ObjectFind(0,"RP_P_SL2")>=0 && ObjectFind(0,"RP_P_TP2")>=0);
  }

string PlanEntryText()
  {
   return "PLAN "+(g_planDir>0 ? "BUY" : "SELL")+(g_planPending ? " PENDING" : " MARKET");
  }

string PlanEntryText2()
  {
   return "CON "+(g_planDir>0 ? "BUY" : "SELL")+(g_planPending ? " PENDING" : " MARKET");
  }

//--- second (conservative) scenario lines: smaller SL (InpConSLFactor), TP follows at the same R
void Plan2Draw(double en,double slDist)
  {
   int dg=SymDigits();
   double d2=slDist*MathMax(0.05,InpConSLFactor);
   double rr=PlanTargetR();
   g_planTpManual2=false;
   DrawHLine(0,"RP_P_EN2",en,InpPlanConEntry,(g_planPending ? STYLE_SOLID : STYLE_DOT),1,g_planPending,PlanEntryText2());
   DrawHLine(0,"RP_P_SL2",NormalizeDouble(en-g_planDir*d2,dg),InpPlanConSL,STYLE_SOLID,2,true,"CON SL");
   DrawHLine(0,"RP_P_TP2",NormalizeDouble(en+g_planDir*d2*rr,dg),InpPlanConTP,STYLE_SOLID,2,true,"CON TP");
  }

void Plan2Delete()
  {
   ObjectDelete(0,"RP_P_EN2");
   ObjectDelete(0,"RP_P_SL2");
   ObjectDelete(0,"RP_P_TP2");
   ObjectDelete(0,"RP_P_tEN2");
   ObjectDelete(0,"RP_P_tSL2");
   ObjectDelete(0,"RP_P_tTP2");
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
   double rr=PlanTargetR();
   int dg=SymDigits();
   g_planActive=true;
   g_planTpManual=false;   // v1.4: TP sits at InpDefaultTP_R and follows entry/SL until dragged
   DrawHLine(0,"RP_P_EN",en,clrGold,(g_planPending ? STYLE_SOLID : STYLE_DASH),(g_planPending ? 2 : 1),g_planPending,PlanEntryText());
   DrawHLine(0,"RP_P_SL",NormalizeDouble(en-dir*d,dg),clrRed,STYLE_SOLID,2,true,"PLAN SL");
   DrawHLine(0,"RP_P_TP",NormalizeDouble(en+dir*d*rr,dg),clrLimeGreen,STYLE_SOLID,2,true,"PLAN TP");
   if(g_plan2On)
      Plan2Draw(en,d);
   RuPlanDraw();
   PlanUpdate();
   SetMsg("Set SL"+(g_planPending ? " and entry" : "")+(g_plan2On ? " of AGR (red/green) and CON (orange/aqua)" : "")+
          " - TP follows at "+D2(rr)+"R (drag TP to fix it), then CONFIRM");
  }

void PlanStop()
  {
   ObjectsDeleteAll(0,"RP_P_");
   g_planActive=false;
   ChartRedraw(0);
  }

//--- after a timeframe change the plan lines are still on the chart: restore direction / mode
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
   g_planTpManual=(StringFind(ObjectGetString(0,"RP_P_TP",OBJPROP_TEXT),"manual")>=0);
   g_plan2On=PlanHas2();
   if(g_plan2On)
      g_planTpManual2=(StringFind(ObjectGetString(0,"RP_P_TP2",OBJPROP_TEXT),"manual")>=0);
   else
      Plan2Delete();
  }

//--- v1.4: R multiple of the automatic plan TP (panel "TP R" field, default InpDefaultTP_R)
double PlanTargetR()
  {
   if(g_rr>0.0)
      return g_rr;
   return (InpDefaultTP_R>0.0 ? InpDefaultTP_R : 3.0);
  }

//--- the TP line of scenario s was dragged by hand (or released back to automatic)
void PlanSetTpManualS(int s,bool manual)
  {
   if(s==0)
      g_planTpManual=manual;
   else
      g_planTpManual2=manual;
   string nm="RP_P_TP"+PSfx(s);
   if(ObjectFind(0,nm)>=0)
     {
      string t=(s==0 ? "PLAN TP" : "CON TP")+string(manual ? " manual" : "");
      ObjectSetString(0,nm,OBJPROP_TEXT,t);
      ObjectSetString(0,nm,OBJPROP_TOOLTIP,t);
     }
  }

void PlanSetTpManual(bool manual)
  {
   PlanSetTpManualS(0,manual);
   if(!manual && PlanHas2())
      PlanSetTpManualS(1,false);
  }

//--- keep an automatic TP at PlanTargetR() x the current entry-SL distance
void PlanAutoTPS(int s)
  {
   string sf=PSfx(s);
   bool manual=(s==0 ? g_planTpManual : g_planTpManual2);
   if(!g_planActive || manual || ObjectFind(0,"RP_P_TP"+sf)<0)
      return;
   double en=(g_planPending ? ObjectGetDouble(0,"RP_P_EN"+sf,OBJPROP_PRICE) : (g_planDir>0 ? g_ask : g_bid));
   double sl=ObjectGetDouble(0,"RP_P_SL"+sf,OBJPROP_PRICE);
   double slD=(g_planDir>0 ? en-sl : sl-en);
   if(slD<=0.0)
      return;                  // SL on the wrong side: leave TP, PlanCalc reports the problem
   double tp=NormalizeDouble(en+g_planDir*slD*PlanTargetR(),SymDigits());
   ObjectSetDouble(0,"RP_P_TP"+sf,OBJPROP_PRICE,tp);
  }

bool PlanGetS(int s,double &en,double &sl,double &tp)
  {
   string sf=PSfx(s);
   if(!g_planActive || ObjectFind(0,"RP_P_EN"+sf)<0 || ObjectFind(0,"RP_P_SL"+sf)<0 || ObjectFind(0,"RP_P_TP"+sf)<0)
      return false;
   en=ObjectGetDouble(0,"RP_P_EN"+sf,OBJPROP_PRICE);
   sl=ObjectGetDouble(0,"RP_P_SL"+sf,OBJPROP_PRICE);
   tp=ObjectGetDouble(0,"RP_P_TP"+sf,OBJPROP_PRICE);
   return true;
  }

//--- live numbers of scenario s. returns false + reason when it cannot be confirmed
bool PlanCalcS(int s,double &en,double &sl,double &tp,double &lots,double &risk,double &rr,string &why)
  {
   why="";
   lots=0.0;
   risk=0.0;
   rr=0.0;
   en=0.0;
   sl=0.0;
   tp=0.0;
   if(!PlanGetS(s,en,sl,tp))
     {
      why="no plan";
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

bool PlanCalc(double &en,double &sl,double &tp,double &lots,double &risk,double &rr,string &why)
  {
   return PlanCalcS(0,en,sl,tp,lots,risk,rr,why);
  }

//--- chart labels of scenario s
void PlanLabelsS(int s)
  {
   string sf=PSfx(s);
   double en,sl,tp,lots,risk,rr;
   string why;
   bool ok=PlanCalcS(s,en,sl,tp,lots,risk,rr,why);
   if(ObjectFind(0,"RP_P_EN"+sf)<0)
      return;
   if(!g_planPending)
      ObjectSetDouble(0,"RP_P_EN"+sf,OBJPROP_PRICE,en);
   bool two=PlanHas2();
   string tag=(two ? ScnName(s)+" " : "");
   datetime t=SimTime()+PeriodSeconds((ENUM_TIMEFRAMES)_Period)*2;
   double mpp=MoneyPerPrice();
   double slD=MathAbs(en-sl);
   double tpD=(g_planDir>0 ? tp-en : en-tp);
   bool man=(s==0 ? g_planTpManual : g_planTpManual2);
   color cEn=(s==0 ? clrGold : InpPlanConEntry),cSl=(s==0 ? clrRed : InpPlanConSL),cTp=(s==0 ? clrLimeGreen : InpPlanConTP);
   string head=tag+(g_planDir>0 ? "BUY " : "SELL ")+(g_planPending ? TypeName(PendingType(g_planDir,en))+" " : "market ")+LotStr(lots)+" lots";
   //--- a market CON entry is the same price as the AGR entry: its lots go on its SL label instead
   if(s==0 || g_planPending)
      DrawText(0,"RP_P_tEN"+sf,t,en,head+"   risk "+Mn(risk)+" ("+D2(g_balance>0.0 ? risk/g_balance*100.0 : 0.0)+"%)",cEn);
   else
      ObjectDelete(0,"RP_P_tEN"+sf);
   DrawText(0,"RP_P_tSL"+sf,t,sl,tag+"SL  -1R  -"+Mn(risk)+"   "+DoubleToString(slD/SymPoint(),0)+" pt"+(s==1 ? "   "+LotStr(lots)+" lots" : ""),cSl);
   DrawText(0,"RP_P_tTP"+sf,t,tp,tag+"TP  "+(slD>0.0 ? D2(rr) : "?")+"R"+(slD>0.0 && RRBelowMin(rr) ? " (R<"+DoubleToString(MinRR(),1)+"!)" : "")+
            (man ? "" : " (auto)")+"  +"+Mn(MathMax(tpD,0.0)*mpp*lots)+"   "+DoubleToString(MathAbs(tpD)/SymPoint(),0)+" pt",cTp);
   ObjectSetInteger(0,"RP_P_tEN"+sf,OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,"RP_P_tSL"+sf,OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,"RP_P_tTP"+sf,OBJPROP_FONTSIZE,9);
   if(!ok)
     {
      if(ObjectFind(0,"RP_P_tEN"+sf)>=0)
         ObjectSetString(0,"RP_P_tEN"+sf,OBJPROP_TEXT,head+"   ! "+why);
      else
         ObjectSetString(0,"RP_P_tSL"+sf,OBJPROP_TEXT,tag+"! "+why);
     }
  }

//--- move the market entry lines with price and refresh the labels (called 4x/s and on drag)
void PlanUpdate()
  {
   if(!g_planActive)
      return;
   if(ObjectFind(0,"RP_P_EN")<0)
     {
      g_planActive=false;
      return;
     }
   PlanAutoTPS(0);
   PlanLabelsS(0);
   if(PlanHas2())
     {
      PlanAutoTPS(1);
      PlanLabelsS(1);
     }
   RuPlanUpdate();
   ChartRedraw(0);
  }

string PlanInfoS(int s)
  {
   double en,sl,tp,lots,risk,rr;
   string why;
   if(!PlanCalcS(s,en,sl,tp,lots,risk,rr,why))
      return "! "+why;
   return LotStr(lots)+" lots  risk "+Mn(risk)+"  TP "+D2(rr)+"R"+(RRBelowMin(rr) ? " R<"+DoubleToString(MinRR(),1)+"!" : "");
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
   if(PlanHas2())
      return "AGR "+PlanInfoS(0)+"  |  CON "+PlanInfoS(1);
   return PlanInfoS(0)+(g_planTpManual ? " (manual)" : " (auto)");
  }

//--- planned R of scenario s (0 = no valid plan)
double PlanRRS(int s)
  {
   if(!g_planActive)
      return 0.0;
   double en,sl,tp,lots,risk,rr;
   string why;
   PlanCalcS(s,en,sl,tp,lots,risk,rr,why);
   return (rr>0.0 ? rr : 0.0);
  }

double PlanRR()
  {
   return PlanRRS(0);
  }

//--- the lowest R of the scenarios CONFIRM would open (for the warning colour)
double PlanRRMin()
  {
   double r=PlanRRS(0);
   if(PlanHas2())
     {
      double r2=PlanRRS(1);
      if(g_openScn==1)
         r=r2;
      else if(g_openScn==2 && r2<r)
         r=r2;
     }
   return r;
  }

//--- one-line description of scenario s (journal "other_scenario")
string PlanScnText(int s)
  {
   double en,sl,tp,lots,risk,rr;
   string why;
   if(!PlanCalcS(s,en,sl,tp,lots,risk,rr,why))
      return ScnName(s)+" invalid";
   return ScnName(s)+" entry "+Px(en)+" SL "+Px(sl)+" TP "+Px(tp)+" R "+D2(rr);
  }

//--- which scenario(s) CONFIRM opens: 0 AGR, 1 CON, 2 BOTH (single plan = AGR lines)
int PlanOpenMode()
  {
   return (PlanHas2() ? g_openScn : 0);
  }

string PlanOpenText()
  {
   int m=PlanOpenMode();
   if(!PlanHas2())
      return "";
   return (m==0 ? " AGR" : (m==1 ? " CON" : " BOTH"));
  }

//--- CONFIRM: open the planned trade(s)
void PlanConfirm()
  {
   double en=0.0,sl=0.0,tp=0.0,lots=0.0,risk=0.0,rr=0.0;
   double en2=0.0,sl2=0.0,tp2=0.0,lots2=0.0,risk2=0.0,rr2=0.0;
   string why="",why2="";
   int mode=PlanOpenMode();
   bool two=PlanHas2();
   if(mode!=1 && !PlanCalcS(0,en,sl,tp,lots,risk,rr,why))
     {
      SetErr("Cannot confirm"+(two ? " AGR" : "")+": "+why);
      return;
     }
   if(mode!=0 && !PlanCalcS(1,en2,sl2,tp2,lots2,risk2,rr2,why2))
     {
      SetErr("Cannot confirm CON: "+why2);
      return;
     }
   bool ok=false;
   RuSetExtra(mode!=1);     // v1.8: the dotted AGGR / V-AGGR stop lines go into the AGR (or single) order
   if(mode==0)
      ok=OpenOrder(g_planDir,g_planPending,en,sl,tp,(two ? "AGR" : ""),(two ? PlanScnText(1) : ""));
   else if(mode==1)
      ok=OpenOrder(g_planDir,g_planPending,en2,sl2,tp2,"CON",PlanScnText(0));
   else
     {
      string a0=PlanScnText(0),a1=PlanScnText(1);
      g_riskMult=(InpBothSplitRisk ? 0.5 : 1.0);
      bool ok1=OpenOrder(g_planDir,g_planPending,en,sl,tp,"AGR","BOTH; "+a1);
      bool ok2=OpenOrder(g_planDir,g_planPending,en2,sl2,tp2,"CON","BOTH; "+a0);
      g_riskMult=1.0;
      ok=(ok1 || ok2);
     }
   RuSetExtra(false);
   if(ok)
      PlanStop();
  }

//--- 2nd scenario on/off (during a plan: adds / removes the CON lines)
void PlanToggle2()
  {
   g_plan2On=!g_plan2On;
   if(!g_planActive)
      return;
   if(!g_plan2On)
      Plan2Delete();
   else
     {
      double en=(g_planPending ? ObjectGetDouble(0,"RP_P_EN",OBJPROP_PRICE) : (g_planDir>0 ? g_ask : g_bid));
      double sl=ObjectGetDouble(0,"RP_P_SL",OBJPROP_PRICE);
      double d=MathAbs(en-sl);
      if(d<=0.0)
         d=PlanDefaultSLDist();
      Plan2Draw(en,d);
     }
   PlanUpdate();
  }

//--- toggle pending / market while a plan is open
void PlanSetPending(bool pend)
  {
   g_pendMode=pend;
   if(!g_planActive)
      return;
   g_planPending=pend;
   double en=ObjectGetDouble(0,"RP_P_EN",OBJPROP_PRICE);
   DrawHLine(0,"RP_P_EN",en,clrGold,(pend ? STYLE_SOLID : STYLE_DASH),(pend ? 2 : 1),pend,PlanEntryText());
   if(PlanHas2())
     {
      double en2=ObjectGetDouble(0,"RP_P_EN2",OBJPROP_PRICE);
      DrawHLine(0,"RP_P_EN2",en2,InpPlanConEntry,(pend ? STYLE_SOLID : STYLE_DOT),1,pend,PlanEntryText2());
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
      OpenOrder(dir,false,px,px-dir*d,px+dir*d*rr);
      return;
     }
   PlanStart(dir);
  }
//+------------------------------------------------------------------+
