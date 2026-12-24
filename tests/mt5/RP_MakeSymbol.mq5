//+------------------------------------------------------------------+
//| RP_MakeSymbol.mq5 - builds an offline custom symbol for the CI    |
//| tester run: 20 days of M1 bars from a fixed random walk.          |
//| Run once with a start config before the Strategy Tester.          |
//+------------------------------------------------------------------+
void OnStart()
  {
   string name="RPTEST";
   if(!CustomSymbolCreate(name,"Replay","EURUSD"))
      Print("[MakeSymbol] CustomSymbolCreate error ",GetLastError());
   CustomSymbolSetInteger(name,SYMBOL_DIGITS,5);
   CustomSymbolSetDouble(name,SYMBOL_POINT,0.00001);
   CustomSymbolSetDouble(name,SYMBOL_TRADE_TICK_SIZE,0.00001);
   CustomSymbolSetDouble(name,SYMBOL_TRADE_TICK_VALUE,1.0);
   CustomSymbolSetDouble(name,SYMBOL_TRADE_CONTRACT_SIZE,100000.0);
   CustomSymbolSetDouble(name,SYMBOL_VOLUME_MIN,0.01);
   CustomSymbolSetDouble(name,SYMBOL_VOLUME_STEP,0.01);
   CustomSymbolSetDouble(name,SYMBOL_VOLUME_MAX,100.0);
   CustomSymbolSetInteger(name,SYMBOL_TRADE_MODE,SYMBOL_TRADE_MODE_FULL);
   CustomSymbolSetInteger(name,SYMBOL_TRADE_EXEMODE,SYMBOL_TRADE_EXECUTION_INSTANT);
   CustomSymbolSetString(name,SYMBOL_CURRENCY_BASE,"EUR");
   CustomSymbolSetString(name,SYMBOL_CURRENCY_PROFIT,"USD");

   int n=60*24*20;                       // 20 days of M1
   datetime t0=D'2026.03.01 00:00';
   MqlRates r[];
   ArrayResize(r,n);
   double px=1.10000;
   uint seed=12345;
   for(int i=0; i<n; i++)
     {
      seed=seed*1664525+1013904223;
      double step=((double)((seed>>16)&0xFFFF)/65535.0-0.5)*0.00040;
      double open=px;
      px+=step;
      double close=px;
      double hi=MathMax(open,close)+0.00008;
      double lo=MathMin(open,close)-0.00008;
      r[i].time=t0+i*60;
      r[i].open=NormalizeDouble(open,5);
      r[i].high=NormalizeDouble(hi,5);
      r[i].low=NormalizeDouble(lo,5);
      r[i].close=NormalizeDouble(close,5);
      r[i].tick_volume=100;
      r[i].spread=10;
      r[i].real_volume=0;
     }
   int done=CustomRatesReplace(name,t0,t0+(n-1)*60,r);
   Print("[MakeSymbol] CustomRatesReplace wrote ",done," of ",n," bars, error ",GetLastError());
   int h=FileOpen("MT5Replay\\symbol_ready.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h!=INVALID_HANDLE)
     {
      FileWriteString(h,"bars="+IntegerToString(done)+"\r\n");
      FileClose(h);
     }
   TerminalClose(0);
  }
