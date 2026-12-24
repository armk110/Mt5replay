//+------------------------------------------------------------------+
//| RP_State.mqh - persistence of account, positions and settings     |
//+------------------------------------------------------------------+

string D8(double v) { return DoubleToString(v,8); }

//--- '|' is the field separator of account.txt: lists such as "FVG|OB" are stored as "FVG^OB"
string EncBar(string s)
  {
   StringReplace(s,"|","^");
   return s;
  }

string DecBar(string s)
  {
   StringReplace(s,"^","|");
   return s;
  }

//--- v1.6: saved tag index -> -1 (not set) or a value inside [lo,hi]
int TagClamp(string s,int lo,int hi)
  {
   long v=StringToInteger(s);
   if(v<lo || v>hi)
      return -1;
   return (int)v;
  }

int ClampInt(long v,int lo,int hi)
  {
   if(v<lo)
      return lo;
   if(v>hi)
      return hi;
   return (int)v;
  }

//--- settings and account files are written to a temporary file first and then renamed,
//--- so a crash in the middle of a write never leaves a truncated state or account file
bool SaveTextAtomic(string name,string body)
  {
   string tmp=name+".tmp";
   int h=FileOpen(RP_FOLDER+tmp,FILE_WRITE|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h!=INVALID_HANDLE)
     {
      FileWriteString(h,body);
      FileClose(h);
      ResetLastError();
      if(FileMove(RP_FOLDER+tmp,FileFlagsCommon(),RP_FOLDER+name,FileFlagsCommon()|FILE_REWRITE))
         return true;
      Print("[Replay] cannot replace ",name," error ",GetLastError());
      FileDelete(RP_FOLDER+tmp,FileFlagsCommon());
     }
   //--- fallback: write in place (e.g. the data folder refuses the rename)
   h=FileOpen(RP_FOLDER+name,FILE_WRITE|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
     {
      Print("[Replay] cannot save ",name," error ",GetLastError());
      return false;
     }
   FileWriteString(h,body);
   FileClose(h);
   return true;
  }

void SaveAccount()
  {
   string body="";
   body+=("ACC|"+D8(g_balance)+"|"+IntegerToString(g_nextId)+"|"+IntegerToString(g_selId)+"\r\n");
   int n=ArraySize(g_pos);
   for(int i=0; i<n; i++)
     {
      string s="POS|"+IntegerToString(g_pos[i].id)+"|"+g_pos[i].sym+"|"+IntegerToString(g_pos[i].type)+"|"+
               D8(g_pos[i].lots)+"|"+D8(g_pos[i].initLots)+"|"+D8(g_pos[i].entry)+"|"+D8(g_pos[i].sl)+"|"+
               D8(g_pos[i].tp)+"|"+D8(g_pos[i].initSL)+"|"+D8(g_pos[i].initTP)+"|"+
               IntegerToString((long)g_pos[i].placed)+"|"+IntegerToString((long)g_pos[i].filled)+"|"+
               D8(g_pos[i].riskPct)+"|"+D8(g_pos[i].riskMoney)+"|"+D8(g_pos[i].mae)+"|"+D8(g_pos[i].mfe)+"|"+
               D8(g_pos[i].realized)+"|"+D8(g_pos[i].comm)+"|"+g_pos[i].setup+"|"+g_pos[i].area+"|"+
               g_pos[i].bias+"|"+g_pos[i].notes+"|"+EncBar(g_pos[i].arrTypes)+"|"+EncBar(g_pos[i].arrTfs)+"|"+
               IntegerToString(g_pos[i].confCount)+"|"+g_pos[i].confTfMax+"|"+g_pos[i].partials+"|"+EncBar(g_pos[i].snap)+"|"+
               D8(g_pos[i].plannedRR)+"|"+
               "V17|"+EncBar(g_pos[i].jBias)+"|"+EncBar(g_pos[i].jBiasR)+"|"+EncBar(g_pos[i].jReact)+"|"+
               EncBar(g_pos[i].jConf)+"|"+EncBar(g_pos[i].jTarget)+"|"+EncBar(g_pos[i].jStop)+"|"+
               EncBar(g_pos[i].jPcPlan)+"|"+g_pos[i].scn+"|"+EncBar(g_pos[i].altScn)+"|"+
               EncBar(g_pos[i].pcLog)+"|"+EncBar(g_pos[i].slLog)+"|"+EncBar(g_pos[i].revItems)+"|"+
               "V18|"+D8(g_pos[i].aSL)+"|"+D8(g_pos[i].aTP)+"|"+IntegerToString(g_pos[i].aSt)+"|"+D8(g_pos[i].aExit)+"|"+
               D8(g_pos[i].vSL)+"|"+D8(g_pos[i].vTP)+"|"+IntegerToString(g_pos[i].vSt)+"|"+D8(g_pos[i].vExit)+"|"+
               EncBar(g_pos[i].xWin)+"|"+IntegerToString(g_pos[i].xStops)+"|"+EncBar(g_pos[i].xNews)+"|"+
               D8(g_pos[i].tgt1)+"|"+EncBar(g_pos[i].tgt1Txt)+"|"+
               "V19|"+D8(g_pos[i].nEn)+"|"+D8(g_pos[i].nSL)+"|"+D8(g_pos[i].nTP)+"|"+IntegerToString(g_pos[i].nSt)+"|"+
               D8(g_pos[i].nExit)+"|"+ReviewBool(g_pos[i].nTraded)+"|"+D8(g_pos[i].aEn)+"|"+
               ReviewBool(g_pos[i].aTraded)+"|"+D8(g_pos[i].vEn)+"|"+ReviewBool(g_pos[i].vTraded)+"|"+
               D8(g_pos[i].worstPx)+"|"+IntegerToString((long)g_pos[i].worstT)+"|"+
               IntegerToString(g_pos[i].ccStage)+"|"+D8(g_pos[i].ccHi)+"|"+D8(g_pos[i].ccLo)+"|"+D8(g_pos[i].ccClose)+"|"+
               IntegerToString((long)g_pos[i].ccBar)+"|"+IntegerToString(g_pos[i].ccDir)+"|"+
               IntegerToString(g_pos[i].r1Sec)+"|END";
      body+=(s+"\r\n");
     }
   SaveTextAtomic("account.txt",body);
  }

void LoadAccount()
  {
   ArrayResize(g_pos,0);
   g_balance=InpInitialBalance;
   g_nextId=1;
   g_selId=0;
   if(InpResetAccount)
      return;
   int h=FileOpen(RP_FOLDER+"account.txt",FILE_READ|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return;
   while(!FileIsEnding(h))
     {
      string line=FileReadString(h);
      string f[];
      int k=StringSplit(line,'|',f);
      if(k>=4 && f[0]=="ACC")
        {
         g_balance=StringToDouble(f[1]);
         g_nextId=StringToInteger(f[2]);
         g_selId=StringToInteger(f[3]);
         continue;
        }
      if(k<30 || f[0]!="POS")
         continue;
      SPos p;
      p.id=StringToInteger(f[1]);
      p.sym=f[2];
      p.type=(int)StringToInteger(f[3]);
      p.lots=StringToDouble(f[4]);
      p.initLots=StringToDouble(f[5]);
      p.entry=StringToDouble(f[6]);
      p.sl=StringToDouble(f[7]);
      p.tp=StringToDouble(f[8]);
      p.initSL=StringToDouble(f[9]);
      p.initTP=StringToDouble(f[10]);
      p.placed=(datetime)StringToInteger(f[11]);
      p.filled=(datetime)StringToInteger(f[12]);
      p.riskPct=StringToDouble(f[13]);
      p.riskMoney=StringToDouble(f[14]);
      p.mae=StringToDouble(f[15]);
      p.mfe=StringToDouble(f[16]);
      p.realized=StringToDouble(f[17]);
      p.comm=StringToDouble(f[18]);
      p.setup=f[19];
      p.area=f[20];
      p.bias=f[21];
      p.notes=f[22];
      p.arrTypes=DecBar(f[23]);
      p.arrTfs=DecBar(f[24]);
      p.confCount=(int)StringToInteger(f[25]);
      p.confTfMax=f[26];
      p.partials=f[27];
      p.snap=DecBar(f[28]);   // v1.7: the snapshot's array list ("H1 FVG+|H4 OB-") is stored with "^"
      if(k>=31)
         p.plannedRR=StringToDouble(f[29]);
      else
         p.plannedRR=(p.initSL>0.0 && p.initTP>0.0 && MathAbs(p.entry-p.initSL)>0.0 ? MathAbs(p.initTP-p.entry)/MathAbs(p.entry-p.initSL) : 0.0);
      //--- v1.7 plan fields (f[30] = "V17"); a v1.6 line has 8 entry-model tags instead
      p.jBias="";
      p.jBiasR="";
      p.jReact="";
      p.jConf="";
      p.jTarget="";
      p.jStop="";
      p.jPcPlan="";
      p.scn="";
      p.altScn="";
      p.pcLog="";
      p.slLog="";
      p.revItems="";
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
      p.nEn=0.0;
      p.nSL=0.0;
      p.nTP=0.0;
      p.nSt=0;
      p.nExit=0.0;
      p.nTraded=false;
      p.aEn=0.0;
      p.aTraded=false;
      p.vEn=0.0;
      p.vTraded=false;
      p.worstPx=0.0;
      p.worstT=0;
      p.ccStage=0;
      p.ccHi=0.0;
      p.ccLo=0.0;
      p.ccClose=0.0;
      p.ccBar=0;
      p.ccDir=0;
      p.r1Sec=0;
      if(k>=58 && f[30]=="V17" && f[43]=="V18")
        {
         p.aSL=StringToDouble(f[44]);
         p.aTP=StringToDouble(f[45]);
         p.aSt=(int)StringToInteger(f[46]);
         p.aExit=StringToDouble(f[47]);
         p.vSL=StringToDouble(f[48]);
         p.vTP=StringToDouble(f[49]);
         p.vSt=(int)StringToInteger(f[50]);
         p.vExit=StringToDouble(f[51]);
         p.xWin=DecBar(f[52]);
         p.xStops=(int)StringToInteger(f[53]);
         p.xNews=DecBar(f[54]);
         p.tgt1=StringToDouble(f[55]);
         p.tgt1Txt=DecBar(f[56]);
        }
      //--- v1.9 block: nEn,nSL,nTP,nSt,nExit,nTraded,aEn,aTraded,vEn,vTraded,worstPx,worstT,
      //--- ccStage,ccHi,ccLo,ccClose,ccBar,ccDir
      for(int q=0; q<k-1; q++)
         if(f[q]=="V19")
           {
            if(q+18<k)
              {
               p.nEn=StringToDouble(f[q+1]);
               p.nSL=StringToDouble(f[q+2]);
               p.nTP=StringToDouble(f[q+3]);
               p.nSt=(int)StringToInteger(f[q+4]);
               p.nExit=StringToDouble(f[q+5]);
               p.nTraded=(f[q+6]=="1");
               p.aEn=StringToDouble(f[q+7]);
               p.aTraded=(f[q+8]=="1");
               p.vEn=StringToDouble(f[q+9]);
               p.vTraded=(f[q+10]=="1");
               p.worstPx=StringToDouble(f[q+11]);
               p.worstT=(datetime)StringToInteger(f[q+12]);
               p.ccStage=(int)StringToInteger(f[q+13]);
               p.ccHi=StringToDouble(f[q+14]);
               p.ccLo=StringToDouble(f[q+15]);
               p.ccClose=StringToDouble(f[q+16]);
               p.ccBar=(datetime)StringToInteger(f[q+17]);
               p.ccDir=(int)StringToInteger(f[q+18]);
               if(q+19<k)
                  p.r1Sec=(int)StringToInteger(f[q+19]);
              }
            break;
           }
      if(k>=44 && f[30]=="V17")
        {
         p.jBias=DecBar(f[31]);
         p.jBiasR=DecBar(f[32]);
         p.jReact=DecBar(f[33]);
         p.jConf=DecBar(f[34]);
         p.jTarget=DecBar(f[35]);
         p.jStop=DecBar(f[36]);
         p.jPcPlan=DecBar(f[37]);
         p.scn=f[38];
         p.altScn=DecBar(f[39]);
         p.pcLog=DecBar(f[40]);
         p.slLog=DecBar(f[41]);
         p.revItems=DecBar(f[42]);
        }
      else if(k>=39)
        {
         //--- v1.6: rxArr,rxTf,bDir,bTf,cfType,cfTf,tgArr,tgTf
         if(f[32]!="" || f[33]!="")
            p.jBias=(f[32]=="" ? "-" : f[32])+"|"+(f[33]=="" ? "-" : f[33]);
         if(f[30]!="")
            p.jReact=f[30]+"|"+(f[31]=="" ? "-" : f[31])+"|-";
         if(f[34]!="")
            p.jConf=f[34]+"|-|"+(f[35]=="" ? "-" : f[35])+"|-";
         if(f[36]!="")
            p.jTarget=f[36]+"|"+(f[37]=="" ? "-" : f[37])+"|-|-|-";
        }
      int n=ArraySize(g_pos);
      ArrayResize(g_pos,n+1);
      g_pos[n]=p;
     }
   FileClose(h);
  }

//--- settings + replay position
void SaveState()
  {
   string body="";
   string vis="";
   for(int k=0; k<ICT_KINDS; k++)
      for(int t=0; t<ICT_NTF; t++)
         vis+=(g_vis[k][t] ? "1" : "0");
   string sess="";
   for(int i=0; i<RP_NSESS; i++)
      sess+=(g_sessOn[i] ? "1" : "0");
   body+=("src="+g_src+"\r\n");
   body+=("sim="+IntegerToString(g_simMsc)+"\r\n");
   body+=("speed="+IntegerToString(g_speedIdx)+"\r\n");
   body+=("steptf="+IntegerToString(g_stepTfIdx)+"\r\n");
   body+=("risk="+D8(g_riskPct)+"\r\n");
   body+=("lots="+D8(g_manualLots)+"\r\n");
   body+=("manual="+(g_manualMode ? "1" : "0")+"\r\n");
   body+=("slpts="+D8(g_slPts)+"\r\n");
   body+=("rr="+D8(g_rr)+"\r\n");
   body+=("rr_in="+DoubleToString(InpDefaultTP_R,2)+"\r\n");
   body+=("cpct="+D8(g_customPct)+"\r\n");
   body+=("setup="+IntegerToString(g_setupIdx)+"\r\n");
   //--- v1.3: 8-TF layout (M1,M5,M15..MN) is saved under new keys "area8/arr8/vis8"
   body+=("area8="+IntegerToString(g_areaIdx)+"\r\n");
   body+=("bias="+IntegerToString(g_biasIdx)+"\r\n");
   body+=("notes="+Sanitize(g_notes)+"\r\n");
   //--- v1.7 plan (9-TF indices: M1,M5,M15,M30,H1,H4,D1,W1,MN)
   body+=("plan7="+PlanSave()+"\r\n");
   body+=("biasdir="+IntegerToString(g_bDir)+"\r\n");
   body+=("biastf9="+IntegerToString(g_bTf)+"\r\n");
   body+=("plantab="+IntegerToString(g_planTab)+"\r\n");
   body+=("biasprob="+IntegerToString(g_bProb)+"\r\n");
   body+=("models="+(g_modelOn[RP_M_NORMAL] ? "1" : "0")+(g_modelOn[RP_M_AGGR] ? "1" : "0")+(g_modelOn[RP_M_VAGGR] ? "1" : "0")+"\r\n");
   body+=("autorun="+(g_autoRun ? "1" : "0")+"\r\n");
   body+=("applyplan="+(g_applyPlan ? "1" : "0")+"\r\n");
   body+=("newschart="+(g_newsOnChart ? "1" : "0")+"\r\n");
   body+=("sharptf="+g_shTopTf+"\r\n");
   body+=("sharptime="+g_shTopTime+"\r\n");
   body+=("sharpohlc="+g_shTopOhlc+"\r\n");
   body+=("sharporigin="+Sanitize(g_shTopOrigin)+"\r\n");
   body+=("sharpcover="+D8(g_shTopCover)+"\r\n");
   body+=("sharpstate="+IntegerToString(g_shTopState)+"\r\n");
   body+=("sharpcross="+g_shTopCross+"\r\n");
   body+=("sharpentry="+g_shTopEntry+"\r\n");
   body+=("vis9="+vis+"\r\n");
   body+=("sess="+sess+"\r\n");
   body+=("draw="+(g_drawArrays ? "1" : "0")+"\r\n");
   body+=("page="+IntegerToString(g_page)+"\r\n");
   body+=("collapsed="+(g_collapsed ? "1" : "0")+"\r\n");
   body+=("showold="+(g_showOld ? "1" : "0")+"\r\n");
   body+=("maxper="+IntegerToString(g_maxPer)+"\r\n");
   body+=("scale="+DoubleToString(g_scale,2)+"\r\n");
   body+=("scale_in="+DoubleToString(InpPanelScale,2)+"\r\n");
   body+=("wscale="+DoubleToString(g_wscale,2)+"\r\n");
   body+=("wscale_in="+DoubleToString(InpPanelWidthScale,2)+"\r\n");
   body+=("pend="+(g_pendMode ? "1" : "0")+"\r\n");
   body+=("slatr="+(g_slAtr ? "1" : "0")+"\r\n");
   body+=("nywin="+(g_nyWinOn[0] ? "1" : "0")+(g_nyWinOn[1] ? "1" : "0")+"\r\n");
   body+=("minihi="+(g_miniHi ? "1" : "0")+"\r\n");
   body+=("minilo="+(g_miniLo ? "1" : "0")+"\r\n");
   body+=("rbal="+D8(g_resetBal)+"\r\n");
   body+=("rbal_in="+DoubleToString(InpInitialBalance,2)+"\r\n");
   body+=("rstonr="+(g_resetOnRestart ? "1" : "0")+"\r\n");
   //--- v1.8
   body+=("stopday="+IntegerToString(g_stopDay)+"\r\n");
   body+=("stopcnt="+IntegerToString(g_stopCnt[0])+","+IntegerToString(g_stopCnt[1])+"\r\n");
   body+=("remdone="+g_remDone+"\r\n");

   SaveTextAtomic("state.txt",body);
  }

//--- returns saved sim time (msc) or 0; fills settings
long LoadState(string &savedSrc)
  {
   savedSrc="";
   long sim=0;
   string model16="";
   bool gotPlan=false;
   double sc=-1.0,scIn=-1.0,ws=-1.0,wsIn=-1.0,rr=-1.0,rrIn=-1.0,rb=-1.0,rbIn=-1.0;
   int h=FileOpen(RP_FOLDER+"state.txt",FILE_READ|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return 0;
   while(!FileIsEnding(h))
     {
      string line=FileReadString(h);
      int eq=StringFind(line,"=");
      if(eq<1)
         continue;
      string key=StringSubstr(line,0,eq);
      string val=StringSubstr(line,eq+1);
      if(key=="src")
         savedSrc=val;
      else if(key=="sim")
         sim=StringToInteger(val);
      else if(key=="speed")
         g_speedIdx=ClampInt(StringToInteger(val),0,11);
      else if(key=="steptf")
         g_stepTfIdx=ClampInt(StringToInteger(val),0,5);
      else if(key=="risk")
         g_riskPct=StringToDouble(val);
      else if(key=="lots")
         g_manualLots=StringToDouble(val);
      else if(key=="manual")
         g_manualMode=(val=="1");
      else if(key=="slpts")
         g_slPts=StringToDouble(val);
      else if(key=="rr")
         rr=StringToDouble(val);
      else if(key=="rr_in")
         rrIn=StringToDouble(val);
      else if(key=="cpct")
         g_customPct=StringToDouble(val);
      else if(key=="setup")
         g_setupIdx=(int)StringToInteger(val);
      else if(key=="bias")
         g_biasIdx=ClampInt(StringToInteger(val),0,2);
      else if(key=="notes")
         g_notes=val;
      else if(key=="model")      // v1.6 entry model (8-TF indices) -> first slot of each group
         model16=val;
      else if(key=="plan7")
        {
         PlanLoad(val);
         gotPlan=true;
        }
      else if(key=="biasdir")
         g_bDir=TagClamp(val,0,1);
      else if(key=="biastf9")
         g_bTf=TagClamp(val,ICT_TF_H1,ICT_TF_MN);
      else if(key=="plantab")
         g_planTab=ClampInt(StringToInteger(val),0,3);
      else if(key=="biasprob")
         g_bProb=TagClamp(val,0,2);
      else if(key=="models")
        {
         if(StringLen(val)>0)
            g_modelOn[RP_M_NORMAL]=(StringGetCharacter(val,0)=='1');
         if(StringLen(val)>1)
            g_modelOn[RP_M_AGGR]=(StringGetCharacter(val,1)=='1');
         if(StringLen(val)>2)
            g_modelOn[RP_M_VAGGR]=(StringGetCharacter(val,2)=='1');
        }
      else if(key=="autorun")
         g_autoRun=(val=="1");
      else if(key=="applyplan")
         g_applyPlan=(val=="1");
      else if(key=="newschart")
         g_newsOnChart=(val=="1");
      else if(key=="sharptf")
         g_shTopTf=val;
      else if(key=="sharptime")
         g_shTopTime=val;
      else if(key=="sharpohlc")
         g_shTopOhlc=val;
      else if(key=="sharporigin")
         g_shTopOrigin=val;
      else if(key=="sharpcover")
         g_shTopCover=StringToDouble(val);
      else if(key=="sharpstate")
         g_shTopState=ClampInt(StringToInteger(val),0,3);
      else if(key=="sharpcross")
         g_shTopCross=val;
      else if(key=="sharpentry")
         g_shTopEntry=val;
      //--- a pre-v1.3 "vis=" (6 columns) is ignored on purpose: the matrix stays OFF
      else if(key=="vis9" || key=="vis8")
        {
         //--- vis8 (v1.3-v1.6): 8 columns per type without M30 -> column 3 (M30) stays OFF
         int nt=(key=="vis9" ? ICT_NTF : 8);
         int c=0;
         for(int k=0; k<ICT_KINDS; k++)
            for(int t=0; t<nt; t++)
              {
               int tt=(key=="vis9" ? t : (t>=3 ? t+1 : t));
               if(c<StringLen(val))
                  g_vis[k][tt]=(StringGetCharacter(val,c)=='1');
               c++;
              }
        }
      else if(key=="sess")
        {
         for(int i=0; i<RP_NSESS && i<StringLen(val); i++)
            g_sessOn[i]=(StringGetCharacter(val,i)=='1');
        }
      else if(key=="draw")
         g_drawArrays=(val=="1");
      else if(key=="page")
         g_page=ClampInt(StringToInteger(val),0,4);
      else if(key=="collapsed")
         g_collapsed=(val=="1");
      else if(key=="showold")
         g_showOld=(val=="1");
      else if(key=="maxper")
         g_maxPer=ClampInt(StringToInteger(val),1,20);
      else if(key=="scale")
         sc=StringToDouble(val);
      else if(key=="scale_in")
         scIn=StringToDouble(val);
      else if(key=="wscale")
         ws=StringToDouble(val);
      else if(key=="wscale_in")
         wsIn=StringToDouble(val);
      else if(key=="pend")
         g_pendMode=(val=="1");
      else if(key=="slatr")
         g_slAtr=(val=="1");
      else if(key=="nywin")
        {
         g_nyWinOn[0]=(StringLen(val)>0 && StringGetCharacter(val,0)=='1');
         g_nyWinOn[1]=(StringLen(val)>1 && StringGetCharacter(val,1)=='1');
        }
      else if(key=="minihi")
         g_miniHi=(val=="1");
      else if(key=="minilo")
         g_miniLo=(val=="1");
      else if(key=="rbal")
         rb=StringToDouble(val);
      else if(key=="rbal_in")
         rbIn=StringToDouble(val);
      else if(key=="rstonr")
         g_resetOnRestart=(val=="1");
      else if(key=="stopday")
         g_stopDay=StringToInteger(val);
      else if(key=="stopcnt")
        {
         string sc2[];
         if(StringSplit(val,',',sc2)==2)
           {
            g_stopCnt[0]=ClampInt(StringToInteger(sc2[0]),0,99);
            g_stopCnt[1]=ClampInt(StringToInteger(sc2[1]),0,99);
           }
        }
      else if(key=="remdone")
        {
         g_remDone=val;
         if(StringLen(g_remDone)>3000)
            g_remDone="|";
         if(g_remDone=="")
            g_remDone="|";
        }

     }
   FileClose(h);
   if(!gotPlan && model16!="")
      PlanFromV16(model16);
   PlanSanitizeAll();
   //--- panel size: the saved A-/A+ and W-/W+ values are kept until the input itself is changed
   if(sc>=0.75 && sc<=3.0 && MathAbs(scIn-InpPanelScale)<0.001)
      g_scale=sc;
   if(ws>=0.8 && ws<=2.0 && MathAbs(wsIn-InpPanelWidthScale)<0.001)
      g_wscale=ws;
   //--- v1.4: the panel TP R is kept only while InpDefaultTP_R is unchanged
   //--- (an older state.txt without rr_in starts at the new 3R default)
   if(rr>0.0 && MathAbs(rrIn-InpDefaultTP_R)<0.001)
      g_rr=rr;
   //--- v1.5: the reset balance typed on the panel is kept until InpInitialBalance is changed
   if(rb>0.0 && MathAbs(rbIn-InpInitialBalance)<0.001)
      g_resetBal=rb;
   int ns=ArraySize(g_setupList);
   if(g_setupIdx<0 || g_setupIdx>=ns)
      g_setupIdx=0;
   return sim;
  }

//--- v1.5: reset the virtual account (new practice session).
//--- Open positions and pending orders are removed WITHOUT P/L and are not written to journal.csv;
//--- each one is logged as "reset_cancel" in events.csv. Then journal.csv / events.csv are archived,
//--- the balance is set to the panel "Bal" value, ids restart at 1, and everything is saved at once.
bool AccountReset(string why)
  {
   double nb=g_resetBal;
   if(nb<=0.0)
     {
      SetErr("Reset balance must be > 0");
      return false;
     }
   if(g_planActive)
      PlanStop();
   int n=ArraySize(g_pos);
   FlushBatch();
   for(int i=0; i<n; i++)
      EventWrite(g_pos[i].id,"reset_cancel",TypeName(g_pos[i].type),"",g_pos[i].lots,g_pos[i].entry,
                 (IsPendingType(g_pos[i].type) ? 0.0 : PosPnl(g_pos[i])),"account reset - removed without P/L");
   EventWrite(0,"account_reset",Mn(g_balance),Mn(nb),0.0,0.0,0.0,why);
   ArrayResize(g_pos,0);
   g_selId=0;
   RsEnd();
   string stamp="";
   bool archived=JournalArchive(stamp);
   //--- v1.7: the REVIEW list starts empty (the old review.csv was archived with the journal)
   ArrayResize(g_closed,0);
   g_revSel=-1;
   ClosedSave();
   g_balance=nb;
   RuResetAll();
   if(archived)
      g_nextId=1;          // new journal files: ids can start again at 1
   EventWrite(0,"session_start","",Mn(nb),0.0,0.0,0.0,"after reset "+stamp);
   SaveAccount();
   SaveState();
   TradeLinesRedraw();
   if(archived)
      SetMsg("Account reset to "+Mn(nb)+" ("+IntegerToString(n)+" trades removed), journal archived "+stamp);
   else
      SetErr("Account reset to "+Mn(nb)+", but journal.csv/events.csv could not be archived (open in Excel?)");
   return true;
  }

void SaveAll()
  {
   SaveAccount();
   SaveState();
  }
//+------------------------------------------------------------------+
