//+------------------------------------------------------------------+
//| RP_Journal.mqh - trade journal CSV and events CSV (v1.9)          |
//+------------------------------------------------------------------+
//--- forward declarations (used before their definition below)
int    JournalCountFields(string s);
string SnapshotNA();

//--- the last byte of a CSV is not a line break: a previous write was cut short,
//--- a new row would be glued to the broken one
bool TailTorn(string path)
  {
   int h=FileOpen(path,FILE_READ|FILE_BIN|FILE_SHARE_READ|FILE_SHARE_WRITE|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return false;
   bool torn=true;
   ulong sz=(ulong)FileSize(h);
   if(sz==0)
      torn=false;
   else
     {
      uchar b[1];
      if(FileSeek(h,(long)sz-1,SEEK_SET) && FileReadArray(h,b,0,1)==1)
         torn=(b[0]!='\n');
     }
   FileClose(h);
   return torn;
  }

//+------------------------------------------------------------------+
int OpenAppend(string file,string header)
  {
   //--- checked before the handle is open, so the file is never opened twice at once
   bool torn=TailTorn(RP_FOLDER+file);
   int flags=FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE|FileFlagsCommon();
   int h=FileOpen(RP_FOLDER+file,flags);
   if(h==INVALID_HANDLE)
     {
      Print("[Replay] cannot open ",file," error ",GetLastError());
      return INVALID_HANDLE;
     }
   FileSeek(h,0,SEEK_END);                // FileOpen leaves the pointer at the start
   if(FileSize(h)==0)
      FileWriteString(h,header+"\r\n");
   else
      if(torn)
         FileWriteString(h,"\r\n");      // close the broken line first, nothing is overwritten
   FileSeek(h,0,SEEK_END);
   return h;
  }

string JournalHeader()
  {
   string h="id,symbol,direction,order_type_initial,placed_time,open_time,close_time,entry,initial_sl,initial_tp,";
   h+="final_sl,final_tp,lots,risk_pct,risk_money,commission,pnl_money,planned_rr,result_R,mae_R,mfe_R,duration_min,";
   h+="close_reason,close_price,balance_after,partials,setup,area_tf,bias_tag,array_types,array_timeframes,";
   h+="confluence_count,confluence_tf_max,notes,";
   //--- plan columns, items in priority order (";" between items, "|" between fields):
   //---   bias = dir|TF|probability   bias_reasons = reason|TF|prob|detail   reaction_arrays = array|TF|prob
   //---   confirmations = type|profile|TF|prob   targets = array|TF|prob|kind|timing
   //---   stops = type|TF|prob|reason   partials_plan = reason|TF|prob|arrays|pct|R
   h+="bias,bias_probability,bias_reasons,reaction_arrays,confirmations,targets,stops,partials_plan,model,other_models,";
   h+="partial_log,sl_moves,min_rr,rr_ok,";
   //--- entry situation: London / New York window, stops already counted there, its news, first target
   h+="session,stops_in_session,news_in_session,first_target_px,first_target,";
   //--- spec 6.2.1 / 6.2.2 / 10.3: the three models, recorded for every trade.
   //--- The models that were not traded never touch the balance.
   h+="normal_entry,normal_sl,normal_tp,normal_result,normal_exit,normal_R,normal_traded,";
   h+="aggr_entry,aggr_sl,aggr_tp,aggr_result,aggr_exit,aggr_R,aggr_traded,";
   h+="vaggr_entry,vaggr_sl,vaggr_tp,vaggr_result,vaggr_exit,vaggr_R,vaggr_traded,";
   //--- spec 3.2 / 10.3
   h+="sharp_tf,sharp_time,sharp_ohlc,sharp_origin,sharp_cover_pct,sharp_state,sharp_cross,sharp_entry,";
   h+="better_entry_px,better_entry_time,better_entry_R,better_entry_array,";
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

//--- journal value: never empty, never a comma
string JV(string v)
  {
   StringReplace(v,",",";");
   return (v=="" ? "-" : v);
  }

//--- quoted journal value: commas are allowed (inside the quotes), the quote itself is not
string JQ(string v)
  {
   StringReplace(v,"\"","'");
   StringReplace(v,"\r"," ");
   StringReplace(v,"\n"," ");
   return v;
  }

//--- one model block of the journal: entry, SL, TP, result, exit, R, traded
string JournalModel(const SPos &p,int m)
  {
   double en=(m==RP_M_NORMAL ? p.nEn : (m==RP_M_AGGR ? p.aEn : p.vEn));
   double sl=(m==RP_M_NORMAL ? p.nSL : (m==RP_M_AGGR ? p.aSL : p.vSL));
   double tp=(m==RP_M_NORMAL ? p.nTP : (m==RP_M_AGGR ? p.aTP : p.vTP));
   int st=(m==RP_M_NORMAL ? p.nSt : (m==RP_M_AGGR ? p.aSt : p.vSt));
   double ex=(m==RP_M_NORMAL ? p.nExit : (m==RP_M_AGGR ? p.aExit : p.vExit));
   bool tr=(m==RP_M_NORMAL ? p.nTraded : (m==RP_M_AGGR ? p.aTraded : p.vTraded));
   string s=(en>0.0 ? Px(en) : "NA")+","+(sl>0.0 ? Px(sl) : "NA")+","+(tp>0.0 ? Px(tp) : "NA")+",";
   s+=RuScnResult(st)+","+(ex>0.0 ? Px(ex) : "NA")+","+
      (sl>0.0 && ex>0.0 ? D2(RuScnRAt(p,en,sl,ex)) : "NA")+",";
   s+=(tr ? "yes" : "no")+",";
   return s;
  }

//--- one journal.csv row; split from the writer so the self-test can build a row
//--- without touching the file and compare its column count with the header
string JournalRow(const SPos &p,datetime closeTime,double closePrice,string reason)
  {
   double R=(p.initSL>0.0 ? MathAbs(p.entry-p.initSL) : 0.0);
   bool hasR=(R>0.0 && p.filled>0);
   bool hasRes=(hasR && p.riskMoney>0.0);
   double resR=(hasRes ? p.realized/p.riskMoney : 0.0);
   string orig=(p.placed!=p.filled ? "pending" : "market");
   string s="";
   s+=IntegerToString(p.id)+","+p.sym+","+(p.type==RP_BUY ? "BUY" : "SELL")+","+orig+",";
   s+=TStrS(p.placed)+","+TStrS(p.filled)+","+TStrS(closeTime)+",";
   s+=Px(p.entry)+","+Px(p.initSL)+","+Px(p.initTP)+","+Px(p.sl)+","+Px(p.tp)+",";
   s+=LotStr(p.initLots)+","+D2(p.riskPct)+","+Mn(p.riskMoney)+","+Mn(p.comm)+","+Mn(p.realized)+",";
   s+=(p.plannedRR>0.0 ? D2(p.plannedRR) : "NA")+",";
   //--- an order that never filled has no R, no MAE and no MFE
   s+=(hasRes ? D2(resR) : "NA")+","+(hasR ? D2(p.mae/R) : "NA")+","+(hasR ? D2(p.mfe/R) : "NA")+",";
   s+=DoubleToString((p.filled>0 ? ((double)closeTime-(double)p.filled)/60.0 : 0.0),1)+",";
   s+=reason+","+Px(closePrice)+","+Mn(g_balance)+","+p.partials+",";
   s+=Sanitize(p.setup)+","+p.area+","+p.bias+","+p.arrTypes+","+p.arrTfs+",";
   s+=IntegerToString(p.confCount)+","+p.confTfMax+",\""+JQ(p.notes)+"\",";
   s+=JV(p.jBias)+","+JV(PlanProbText(g_bProb))+","+JV(p.jBiasR)+","+JV(p.jReact)+","+JV(p.jConf)+","+JV(p.jTarget)+","+JV(p.jStop)+","+JV(p.jPcPlan)+",";
   s+=JV(p.scn)+","+JV(p.altScn)+","+JV(p.pcLog)+","+JV(p.slLog)+",";
   s+=D2(MinRR())+","+(p.plannedRR>0.0 ? (RRBelowMin(p.plannedRR) ? "NO" : "YES") : "NA")+",";
   s+=JV(p.xWin)+","+IntegerToString(p.xStops)+","+JV(p.xNews)+","+(p.tgt1>0.0 ? Px(p.tgt1) : "NA")+","+JV(p.tgt1Txt)+",";
   s+=JournalModel(p,RP_M_NORMAL);
   s+=JournalModel(p,RP_M_AGGR);
   s+=JournalModel(p,RP_M_VAGGR);
   //--- sharp candle of the plan (spec 3.2)
   s+=JV(g_shTopTf)+","+JV(g_shTopTime)+","+JV(g_shTopOhlc)+","+JV(g_shTopOrigin)+","+
      (g_shTopState>0 ? D2(g_shTopCover) : "NA")+","+(g_shTopState>0 ? "S"+IntegerToString(g_shTopState) : "NA")+","+
      JV(g_shTopCross)+","+JV(g_shTopEntry)+",";
   //--- better entry point (spec 10.3)
   s+=(p.worstPx>0.0 ? Px(p.worstPx) : "NA")+","+(p.worstT>0 ? TStrS(p.worstT) : "NA")+","+
      (p.worstPx>0.0 && p.initSL>0.0 ? D2(ReviewBetterR(p)) : "NA")+","+RuNearestArray(p.worstPx)+",";
   s+=(p.snap!="" ? p.snap : SnapshotNA());
   return s;
  }

//--- number of CSV columns of one line (commas outside quotes + 1, "" escapes one quote)
int JournalCountFields(string s)
  {
   int n=1;
   bool q=false;
   int len=StringLen(s);
   for(int i=0; i<len; i++)
     {
      ushort c=StringGetCharacter(s,i);
      if(c=='"')
        {
         if(q && i+1<len && StringGetCharacter(s,i+1)=='"')
           {
            i++;
            continue;
           }
         q=!q;
         continue;
        }
      if(c==',' && !q)
         n++;
     }
   return n;
  }

//--- placeholder snapshot with exactly the columns of SnapshotHeader(), used when a position
//--- has no snapshot (an order that never filled): the journal row keeps its layout
string SnapshotNA()
  {
   int n=JournalCountFields(SnapshotHeader());
   string s="";
   for(int i=0; i<n; i++)
      s+=(i>0 ? "," : "")+"NA";
   return s;
  }

void JournalWriteTrade(const SPos &p,datetime closeTime,double closePrice,string reason)
  {
   JournalRotateIfOld("journal.csv",JournalHeader());
   int h=OpenAppend("journal.csv",JournalHeader());
   if(h==INVALID_HANDLE)
      return;
   FileWriteString(h,JournalRow(p,closeTime,closePrice,reason)+"\r\n");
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
