//+------------------------------------------------------------------+
//| RP_OpenChart.mq5 - headless attempt to load the EA on a chart.    |
//| Opens RPTEST M5, applies template "rp" (which attaches the EA),   |
//| waits so OnInit and OnTimer can run, then closes the terminal.    |
//| Every step is appended to trace.txt: a GitHub Windows runner has  |
//| no interactive desktop, so the trace is the only evidence.        |
//+------------------------------------------------------------------+
void Trace(string what)
  {
   int h=FileOpen("MT5Replay\\trace.txt",FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE)
      return;
   FileSeek(h,0,SEEK_END);
   FileWriteString(h,what+"\r\n");
   FileClose(h);
  }

void OnStart()
  {
   Trace("start, terminal build "+TerminalInfoString(TERMINAL_BUILD));
   long id=ChartOpen("RPTEST",PERIOD_M5);
   int err=GetLastError();
   Trace("ChartOpen id="+IntegerToString(id)+" err="+IntegerToString(err));
   bool applied=ChartApplyTemplate(id,"rp");
   err=GetLastError();
   Trace("ChartApplyTemplate="+(applied?"true":"false")+" err="+IntegerToString(err));
   string expert="";
   for(int i=0; i<20; i++)
     {
      Sleep(3000);
      expert=ChartGetString(id,CHART_EXPERT_NAME);
      Trace("wait "+IntegerToString(i)+" expert='"+expert+"' channels="+IntegerToString(ChartGetInteger(id,CHART_WINDOWS_TOTAL)));
      if(expert!="")
         break;
     }
   int h=FileOpen("MT5Replay\\chart_ready.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h!=INVALID_HANDLE)
     {
      FileWriteString(h,"expert="+expert+"\r\n");
      FileWriteString(h,"applied="+(applied?"true":"false")+"\r\n");
      FileClose(h);
     }
   Trace("expert='"+expert+"' - waiting 60 s for the EA timer");
   Sleep(60000);
   Trace("done, closing the terminal");
   TerminalClose(0);
  }
