//+------------------------------------------------------------------+
//| RP_Journal.mqh - trade journal CSV and events CSV                 |
//+------------------------------------------------------------------+

int OpenAppend(string file,string header)
  {
   int flags=FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FileFlagsCommon();
   int h=FileOpen(RP_FOLDER+file,flags);
   if(h==INVALID_HANDLE)
     {
      Print("[Replay] cannot open ",file," error ",GetLastError());
      return INVALID_HANDLE;
     }
   if(FileSize(h)==0)
      FileWriteString(h,header+"\r\n");
   FileSeek(h,0,SEEK_END);
   return h;
  }

string JournalHeader()
  {
   string h="id,symbol,direction,order_type_initial,placed_time,open_time,close_time,entry,initial_sl,initial_tp,";
   h+="final_sl,final_tp,lots,risk_pct,risk_money,commission,pnl_money,planned_rr,result_R,mae_R,mfe_R,duration_min,";
   h+="close_reason,close_price,balance_after,partials,setup,area_tf,bias_tag,array_types,array_timeframes,";
   h+="confluence_count,confluence_tf_max,notes,";
   //--- v1.7: plan columns. Items in priority order, ";" between items, "|" between fields:
   //---   bias = dir|TF   bias_reasons = reason|TF|prob|detail   reaction_arrays = array|TF|prob
   //---   confirmations = type|profile|TF|prob   targets = array|TF|prob|kind|timing
   //---   stops = type|TF|prob|reason   partials_plan = reason|TF|prob|array|pct|R
   h+="bias,bias_reasons,reaction_arrays,confirmations,targets,stops,partials_plan,scenario,other_scenario,";
   h+="partial_log,sl_moves,min_rr,rr_ok,";
   //--- v1.8: NY window of the entry, stops already counted there, news of the window, first target,
   //--- and the two what-if stop scenarios (price levels, how they ended, R measured with their own stop)
   h+="ny_window,stops_in_window,news_in_window,first_target_px,first_target,";
   h+="aggr_sl,aggr_tp,aggr_result,aggr_exit,aggr_R,vaggr_sl,vaggr_tp,vaggr_result,vaggr_exit,vaggr_R,";
   h+=SnapshotHeader();
   return h;
  }

//--- an existing journal.csv with an older column layout is renamed, so columns never shift
void JournalRotateIfOld(string file,string header)
  {
   string path=RP_FOLDER+file;
   int h=FileOpen(path,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return;
   string first=(FileIsEnding(h) ? "" : FileReadString(h));
   FileClose(h);
   if(first=="" || first==header)
      return;
   MqlDateTime dt;
   TimeToStruct(TimeLocal(),dt);
   string dst=RP_FOLDER+StringFormat("journal_old_%04d%02d%02d_%02d%02d%02d.csv",dt.year,dt.mon,dt.day,dt.hour,dt.min,dt.sec);
   if(FileMove(path,FileFlagsCommon(),dst,FileFlagsCommon()|FILE_REWRITE))
      Print("[Replay] old journal layout renamed to ",dst);
   else
      Print("[Replay] could not rename old journal, error ",GetLastError());
  }

//--- v1.5: account reset = new session. journal.csv and events.csv are renamed to
//--- journal_session_<stamp>.csv / events_session_<stamp>.csv (nothing is deleted);
//--- the next trade or event starts fresh files with headers. returns false if a file could
//--- not be renamed (e.g. open in Excel): its rows then stay in the current file.
bool JournalArchive(string &stamp)
  {
   MqlDateTime dt;
   TimeToStruct(TimeLocal(),dt);
   stamp=StringFormat("%04d%02d%02d_%02d%02d%02d",dt.year,dt.mon,dt.day,dt.hour,dt.min,dt.sec);
   bool ok=true;
   string names[3]= {"journal","events","review"};
   for(int i=0; i<3; i++)
     {
      string src=RP_FOLDER+names[i]+".csv";
      if(!FileIsExist(src,FileFlagsCommon()))
         continue;
      string dst=RP_FOLDER+names[i]+"_session_"+stamp+".csv";
      ResetLastError();
      if(FileMove(src,FileFlagsCommon(),dst,FileFlagsCommon()|FILE_REWRITE))
         Print("[Replay] ",names[i],".csv archived as ",dst);
      else
        {
         Print("[Replay] could not archive ",names[i],".csv (open in another program?), error ",GetLastError());
         ok=false;
        }
     }
   return ok;
  }

//--- v1.7: journal value: never empty, never a comma
string JV(string v)
  {
   StringReplace(v,",",";");
   return (v=="" ? "-" : v);
  }

void JournalWriteTrade(const SPos &p,datetime closeTime,double closePrice,string reason)
  {
   JournalRotateIfOld("journal.csv",JournalHeader());
   int h=OpenAppend("journal.csv",JournalHeader());
   if(h==INVALID_HANDLE)
      return;
   double R=(p.initSL>0.0 ? MathAbs(p.entry-p.initSL) : 0.0);
   double resR=(p.riskMoney>0.0 ? p.realized/p.riskMoney : 0.0);
   string orig=(p.placed!=p.filled ? "pending" : "market");
   string s="";
   s+=IntegerToString(p.id)+","+p.sym+","+(p.type==RP_BUY ? "BUY" : "SELL")+","+orig+",";
   s+=TStrS(p.placed)+","+TStrS(p.filled)+","+TStrS(closeTime)+",";
   s+=Px(p.entry)+","+Px(p.initSL)+","+Px(p.initTP)+","+Px(p.sl)+","+Px(p.tp)+",";
   s+=LotStr(p.initLots)+","+D2(p.riskPct)+","+Mn(p.riskMoney)+","+Mn(p.comm)+","+Mn(p.realized)+",";
   s+=(p.plannedRR>0.0 ? D2(p.plannedRR) : "NA")+",";
   s+=(R>0.0 ? D2(resR) : "NA")+","+(R>0.0 ? D2(p.mae/R) : "NA")+","+(R>0.0 ? D2(p.mfe/R) : "NA")+",";
   s+=DoubleToString(((double)closeTime-(double)p.filled)/60.0,1)+",";
   s+=reason+","+Px(closePrice)+","+Mn(g_balance)+","+p.partials+",";
   s+=Sanitize(p.setup)+","+p.area+","+p.bias+","+p.arrTypes+","+p.arrTfs+",";
   s+=IntegerToString(p.confCount)+","+p.confTfMax+",\""+p.notes+"\",";
   s+=JV(p.jBias)+","+JV(p.jBiasR)+","+JV(p.jReact)+","+JV(p.jConf)+","+JV(p.jTarget)+","+JV(p.jStop)+","+JV(p.jPcPlan)+",";
   s+=JV(p.scn)+","+JV(p.altScn)+","+JV(p.pcLog)+","+JV(p.slLog)+",";
   s+=D2(MinRR())+","+(p.plannedRR>0.0 ? (RRBelowMin(p.plannedRR) ? "NO" : "YES") : "NA")+",";
   s+=JV(p.xWin)+","+IntegerToString(p.xStops)+","+JV(p.xNews)+","+(p.tgt1>0.0 ? Px(p.tgt1) : "NA")+","+JV(p.tgt1Txt)+",";
   s+=(p.aSL>0.0 ? Px(p.aSL) : "NA")+","+(p.aTP>0.0 ? Px(p.aTP) : "NA")+","+RuScnResult(p.aSt)+","+(p.aExit>0.0 ? Px(p.aExit) : "NA")+","+
     (p.aSL>0.0 && p.aExit>0.0 ? D2(RuScnR(p,p.aSL,p.aExit)) : "NA")+",";
   s+=(p.vSL>0.0 ? Px(p.vSL) : "NA")+","+(p.vTP>0.0 ? Px(p.vTP) : "NA")+","+RuScnResult(p.vSt)+","+(p.vExit>0.0 ? Px(p.vExit) : "NA")+","+
     (p.vSL>0.0 && p.vExit>0.0 ? D2(RuScnR(p,p.vSL,p.vExit)) : "NA")+",";
   s+=p.snap;
   FileWriteString(h,s+"\r\n");
   FileClose(h);
  }

//--- one row per SL/TP move, partial, fill, open, close, cancel
void EventWrite(long id,string ev,string oldv,string newv,double lots,double price,double pnl,string note)
  {
   int h=OpenAppend("events.csv","sim_time,id,symbol,event,old,new,lots,price,pnl,balance,note");
   if(h==INVALID_HANDLE)
      return;
   string s=TStrS(SimTime())+","+IntegerToString(id)+","+g_src+","+ev+","+oldv+","+newv+","+
            LotStr(lots)+","+Px(price)+","+Mn(pnl)+","+Mn(g_balance)+","+Sanitize(note);
   FileWriteString(h,s+"\r\n");
   FileClose(h);
  }
//+------------------------------------------------------------------+
