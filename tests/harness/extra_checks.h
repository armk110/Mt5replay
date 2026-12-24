//+------------------------------------------------------------------+
//| extra_checks.h - functional checks that run on top of RpSelfTest() |
//|                                                                  |
//| Included by tests/harness/build.py after the real modules, so it   |
//| calls the EA's own functions: PLAN save/load, journal.csv and      |
//| review.csv writing, the torn-tail guard, the atomic save and the   |
//| session windows. The panel and the live trading loop need the      |
//| MetaTrader GUI and are not covered here.                           |
//+------------------------------------------------------------------+
int  g_xFail=0;
int  g_xPass=0;

void XOk(bool cond,string what)
  {
   if(cond)
     {
      g_xPass++;
      return;
     }
   g_xFail++;
   Print("[FUNCTIONAL] FAIL: ",what);
  }

void XEqInt(int got,int want,string what)
  {
   XOk(got==want,what+" (got "+IntegerToString(got)+", want "+IntegerToString(want)+")");
  }

void XEqStr(string got,string want,string what)
  {
   XOk(got==want,what+" (got \""+got+"\", want \""+want+"\")");
  }

datetime MkDate(int y,int m,int d,int h,int mi,int sec)
  {
   MqlDateTime dt;
   ZeroMemory(dt);
   dt.year=y;
   dt.mon=m;
   dt.day=d;
   dt.hour=h;
   dt.min=mi;
   dt.sec=sec;
   return StructToTime(dt);
  }

string ReadWholeFile(string name)
  {
   int h=FileOpen(name,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FileFlagsCommon());
   if(h==INVALID_HANDLE)
      return "";
   string s="";
   while(!FileIsEnding(h))
      s+=FileReadString(h)+"\n";
   FileClose(h);
   return s;
  }

int CountLines(string text)
  {
   int n=0;
   for(int i=0; i<StringLen(text); i++)
      if(StringGetCharacter(text,i)=='\n')
         n++;
   return n;
  }

string LineAt(string text,int want)
  {
   int line=0,start=0;
   for(int i=0; i<=StringLen(text); i++)
     {
      if(i==StringLen(text) || StringGetCharacter(text,i)=='\n')
        {
         if(line==want)
            return StringSubstr(text,start,i-start);
         line++;
         start=i+1;
        }
     }
   return "";
  }

int HarnessExtraChecks()
  {
   g_xFail=0;
   g_xPass=0;

   //--- 1. the PLAN keeps the ON/OFF state of every item across save/load (spec 9.1)
   PlanLoadDefaults();
   g_ps[PIdx(PG_CONF,0)].en=0;
   PlanLoad(PlanSave());
   XOk(PlanSlotOn(PG_CONF,0)==false,"a switched-off item stays off after plan save/load");
   XOk(PlanSlotOn(PG_CONF,1)==true,"the other items stay on after plan save/load");

   //--- 2. a v1.8 plan (four slots per group) falls back to the v1.9 defaults
   PlanLoad("0,4,0,1,0,0/0,4,0,1,0,0");
   XEqInt(PlanCount(PG_BIAS),6,"a short v1.8 plan loads the v1.9 defaults (six bias reasons)");

   //--- 3. journal.csv: one header, one row, the same number of columns
   PlanLoadDefaults();
   SPos p;
   ZeroMemory(p);
   p.id=7001;
   p.sym="TEST";
   p.type=RP_BUY;
   p.scn="Normal";
   p.placed=MkDate(2026,3,10,14,0,0);
   p.filled=p.placed+60;
   p.entry=1.10000;
   p.sl=1.09500;
   p.tp=1.11200;
   p.initSL=1.09500;
   p.initTP=1.11200;
   p.lots=1.0;
   p.riskMoney=50.0;
   p.snap=SnapshotNA();
   p.jBias="HTF reaction array";
   JournalWriteTrade(p,p.filled+3600,1.11200,"TP");
   string j1=ReadWholeFile(string(RP_FOLDER)+"journal.csv");
   XOk(StringLen(j1)>0,"journal.csv was written");
   int jh=JournalCountFields(JournalHeader());
   XEqInt(JournalCountFields(LineAt(j1,0)),jh,"journal.csv header keeps its columns");
   XEqInt(JournalCountFields(LineAt(j1,1)),jh,"journal.csv row has the header column count");

   //--- 4. a second trade appends one row and does not repeat the header
   SPos p2;
   ZeroMemory(p2);
   p2=p;
   p2.id=7002;
   JournalWriteTrade(p2,p.filled+7200,1.09500,"SL");
   string j2=ReadWholeFile(string(RP_FOLDER)+"journal.csv");
   XEqInt(CountLines(j2)-CountLines(j1),1,"the second trade adds exactly one line");
   XEqInt(JournalCountFields(LineAt(j2,2)),jh,"the appended row keeps the column count");
   XOk(StringGetCharacter(LineAt(j2,2),0)=='7',"the appended row starts with its own id");

   //--- 5. a torn tail (a half written line) is closed before the next row
   int h=FileOpen(string(RP_FOLDER)+"journal.csv",FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FileFlagsCommon());
   XOk(h!=INVALID_HANDLE,"journal.csv can be reopened for the torn-tail test");
   FileSeek(h,0,SEEK_END);
   FileWriteString(h,"7003,TEST,partial");
   FileClose(h);
   SPos p3;
   ZeroMemory(p3);
   p3=p;
   p3.id=7004;
   JournalWriteTrade(p3,p.filled+10800,1.09900,"manual");
   string j3=ReadWholeFile(string(RP_FOLDER)+"journal.csv");
   string lastLine=LineAt(j3,CountLines(j3)-1);
   XOk(StringFind(lastLine,"7004")>=0,"the row after a torn tail is a fresh line");
   XEqInt(JournalCountFields(lastLine),jh,"the row after a torn tail keeps the column count");

   //--- 6. review.csv: header and rows agree
   ArrayResize(g_closed,0);
   ReviewAddClosed(p,p.filled+3600,1.11200,"TP");
   ReviewWriteCsv();
   string r1=ReadWholeFile(string(RP_FOLDER)+"review.csv");
   int rh=JournalCountFields(ReviewHeader());
   XOk(StringLen(r1)>0,"review.csv was written");
   XEqInt(JournalCountFields(LineAt(r1,0)),rh,"review.csv header keeps its columns");
   XOk(ArraySize(g_closed)>0,"the closed trade reached the REVIEW list");

   //--- 7. atomic save: the text really lands on disk, no .tmp left behind
   XOk(SaveTextAtomic("harness_state.chk","line1\nline2\n"),"SaveTextAtomic reports success");
   XEqStr(ReadWholeFile(string(RP_FOLDER)+"harness_state.chk"),"line1\nline2\n","the saved text reads back");
   XOk(!FileIsExist(string(RP_FOLDER)+"harness_state.chk.tmp",FILE_COMMON),"no temporary file is left after an atomic save");

   //--- 8. the session windows (spec 1.2), all in New York minutes
   int sm=0,em=0;
   XOk(SessParse("01:30-05:30",sm,em),"the London window parses");
   XEqInt(sm,90,"London opens at 01:30 NY");
   XEqInt(em,330,"London closes at 05:30 NY");
   XOk(SessParse("07:00-12:00",sm,em),"the New York window parses");
   XEqInt(sm,420,"New York opens at 07:00 NY");
   XEqInt(em,720,"New York closes at 12:00 NY");
   XOk(SessInWindow(90,90,330),"01:30 NY is inside the London window");
   XOk(!SessInWindow(89,90,330),"01:29 NY is outside the London window");
   XOk(SessInWindow(719,420,720),"11:59 NY is inside the New York window");
   XOk(!SessInWindow(720,420,720),"12:00 NY is outside the New York window");

   Print("[FUNCTIONAL] ",IntegerToString(g_xPass)," passed, ",IntegerToString(g_xFail)," failed");
   return g_xFail;
  }
