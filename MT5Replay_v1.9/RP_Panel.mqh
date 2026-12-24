//+------------------------------------------------------------------+
//| RP_Panel.mqh - on-chart control panel (scalable, themed)          |
//+------------------------------------------------------------------+
//--- layout is written in base units (scale 1.0) and multiplied by g_scaleEff
#define PNL_X   6
#define PNL_Y   20
#define PNL_W   332
#define ROW_H   20
#define ROW_S   22

//--- theme (all colours come from the "Panel theme" inputs)
#define C_BG       InpThBg
#define C_HDR      InpThHeader
#define C_BORDER   InpThBorder
#define C_BTN      InpThBtn
#define C_OFF      InpThOff
#define C_ON       InpThTabOn
#define C_PLAY     InpThPlay
#define C_PLAYON   InpThPlayOn
#define C_JBACK    InpThJumpBack
#define C_JFWD     InpThJumpFwd
#define C_BUY      InpThBuy
#define C_SELL     InpThSell
#define C_PEND     InpThPending
#define C_CLOSE    InpThClose
#define C_CLALL    InpThCloseAll
#define C_WARN     InpThWarn
#define C_INVALID  C'26,28,34'
#define C_OFFTXT   C'125,130,145'

int  g_panelH=100;   // base units

int SC(int v)
  {
   return (int)MathRound(v*g_scaleEff);
  }

//--- horizontal sizes also get the width factor (W-/W+)
int SCX(int v)
  {
   return (int)MathRound(v*g_scaleEff*g_wscale);
  }

//--- v1.6: fonts follow the panel scale and never grow with W+ (only shrink with W-)
int FS(int fs)
  {
   int f=(int)MathRound(fs*g_scaleEff*MathMin(1.0,g_wscale));
   return (f<6 ? 6 : f);
  }

//--- black or white text depending on background brightness
color TextOn(color bg)
  {
   int c=(int)bg;
   double lum=0.299*(c&0xFF)+0.587*((c>>8)&0xFF)+0.114*((c>>16)&0xFF);
   return (lum>150.0 ? clrBlack : clrWhite);
  }

//+------------------------------------------------------------------+
//| v1.6: text measurement and fitting                               |
//| Chart objects use point sizes scaled by the Windows DPI setting; |
//| TextSetFont with a negative size (tenths of a point) measures    |
//| the same way, so the fitted text matches what MT5 draws.          |
//+------------------------------------------------------------------+
void TextMeasure(string font,int fs,string text,int &w,int &h)
  {
   TextSetFont(font,-fs*10,0);
   uint tw=0,th=0;
   if(!TextGetSize((text=="" ? " " : text),tw,th))
     {
      tw=(uint)(StringLen(text)*fs);      // fallback estimate
      th=(uint)(fs*2);
     }
   w=(int)tw;
   h=(int)th;
  }

//--- largest font size <= fs (and >= 6) whose text fits maxW x maxH pixels
int FitFont(string font,int fs,string text,int maxW,int maxH)
  {
   int w=0,h=0;
   while(fs>6)
     {
      TextMeasure(font,fs,text,w,h);
      if(w<=maxW && h<=maxH)
         break;
      fs--;
     }
   return fs;
  }

//--- cut text (adding "..") until it fits maxW pixels
string FitStr(string font,int fs,string text,int maxW)
  {
   int w=0,h=0;
   TextMeasure(font,fs,text,w,h);
   if(w<=maxW || maxW<=0)
      return text;
   int n=StringLen(text);
   while(n>1)
     {
      n--;
      string t=StringSubstr(text,0,n)+"..";
      TextMeasure(font,fs,t,w,h);
      if(w<=maxW)
         return t;
     }
   return "";
  }

//--- registry of panel labels: their maximum width (px) so refreshed texts are fitted too
string g_plName[];
int    g_plMaxW[];
int    g_plFs[];
string g_plFont[];

void PLabelRegister(string name,int maxW,int fs,string font)
  {
   int n=ArraySize(g_plName);
   for(int i=0; i<n; i++)
      if(g_plName[i]==name)
        {
         g_plMaxW[i]=maxW;
         g_plFs[i]=fs;
         g_plFont[i]=font;
         return;
        }
   ArrayResize(g_plName,n+1);
   ArrayResize(g_plMaxW,n+1);
   ArrayResize(g_plFs,n+1);
   ArrayResize(g_plFont,n+1);
   g_plName[n]=name;
   g_plMaxW[n]=maxW;
   g_plFs[n]=fs;
   g_plFont[n]=font;
  }

int PLabelIndex(string name)
  {
   int n=ArraySize(g_plName);
   for(int i=0; i<n; i++)
      if(g_plName[i]==name)
         return i;
   return -1;
  }

//--- button text padding (px) left + right
int BtnPad()
  {
   return MathMax(4,SC(6));
  }

//--- set a button's text, shrinking the font (from its base size) until it fits
void PBtnText(string name,string text,int baseFs)
  {
   int w=(int)ObjectGetInteger(0,name,OBJPROP_XSIZE);
   int h=(int)ObjectGetInteger(0,name,OBJPROP_YSIZE);
   int fs=FitFont("Arial",baseFs,text,w-BtnPad(),h-2);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,fs);
   ObjectSetString(0,name,OBJPROP_TEXT,FitStr("Arial",fs,text,w-BtnPad()));
  }

void PTip(string name,string tip)
  {
   if(ObjectFind(0,name)>=0)
      ObjectSetString(0,name,OBJPROP_TOOLTIP,tip);
  }

void PBtn(string id,int x,int y,int w,string text,color bg,int fs=8,color txt=clrNONE)
  {
   string name="RP_B_"+id;
   ObjectCreate(0,name,OBJ_BUTTON,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,PNL_X+SCX(x));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,PNL_Y+SC(y));
   ObjectSetInteger(0,name,OBJPROP_XSIZE,SCX(w));
   ObjectSetInteger(0,name,OBJPROP_YSIZE,SC(ROW_H));
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   PBtnText(name,text,FS(fs));
   PLabelRegister(name,0,FS(fs),"Arial");     // remembers the base font size for later text changes
   ObjectSetInteger(0,name,OBJPROP_COLOR,(txt==clrNONE ? TextOn(bg) : txt));
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,C_BORDER);
   ObjectSetInteger(0,name,OBJPROP_STATE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,100);
  }

//--- change colour of an existing button (keeps text contrast)
void PBtnColor(string name,color bg)
  {
   if(ObjectFind(0,name)<0)
      return;
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,name,OBJPROP_COLOR,TextOn(bg));
  }

void PEdit(string id,int x,int y,int w,string text)
  {
   string name="RP_E_"+id;
   ObjectCreate(0,name,OBJ_EDIT,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,PNL_X+SCX(x));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,PNL_Y+SC(y));
   ObjectSetInteger(0,name,OBJPROP_XSIZE,SCX(w));
   ObjectSetInteger(0,name,OBJPROP_YSIZE,SC(ROW_H));
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   //--- the font shrinks (never grows) so the current text fits the box
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,FitFont("Arial",FS(8),text,SCX(w)-BtnPad(),SC(ROW_H)-2));
   ObjectSetInteger(0,name,OBJPROP_COLOR,clrBlack);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,C'235,238,245');
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,C_BORDER);
   ObjectSetInteger(0,name,OBJPROP_ALIGN,ALIGN_CENTER);
   ObjectSetInteger(0,name,OBJPROP_READONLY,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,100);
  }

//--- maxW: maximum width in panel units (0 = up to the right edge of the panel)
void PLabel(string id,int x,int y,string text,color c=clrWhite,int fs=8,int maxW=0,string font="Arial")
  {
   string name="RP_T_"+id;
   int wU=(maxW>0 ? maxW : PNL_W-x);
   int maxPx=SCX(wU);
   int f=FitFont(font,FS(fs),"Ag",maxPx,SC(15));   // height limit only (label rows are >= 16 apart)
   ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,PNL_X+SCX(x));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,PNL_Y+SC(y+2));
   ObjectSetString(0,name,OBJPROP_FONT,font);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,f);
   ObjectSetString(0,name,OBJPROP_TEXT,FitStr(font,f,text,maxPx));
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,100);
   PLabelRegister(name,maxPx,f,font);
  }

void PRect(string name,int x,int y,int w,int h,color bg,color border,int z)
  {
   ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,name,OBJPROP_COLOR,border);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,z);
  }

//--- v1.6: every text update is fitted to its slot (labels: cut with "..", buttons: smaller font)
void PSetText(string name,string text)
  {
   if(ObjectFind(0,name)<0)
      return;
   if(StringFind(name,"RP_T_")==0)
     {
      int i=PLabelIndex(name);
      if(i>=0)
         text=FitStr(g_plFont[i],g_plFs[i],text,g_plMaxW[i]);
      if(ObjectGetString(0,name,OBJPROP_TEXT)!=text)
         ObjectSetString(0,name,OBJPROP_TEXT,text);
      return;
     }
   if(StringFind(name,"RP_B_")==0)
     {
      if(ObjectGetString(0,name,OBJPROP_TEXT)==text)
         return;
      int bi=PLabelIndex(name);
      PBtnText(name,text,(bi>=0 ? g_plFs[bi] : FS(8)));
      return;
     }
   ObjectSetString(0,name,OBJPROP_TEXT,text);
  }

//--- v1.6: split a long text into two labels (word wrap at the slot width)
void PSetText2(string name1,string name2,string text)
  {
   int i=PLabelIndex(name1);
   if(i<0)
     {
      PSetText(name1,text);
      return;
     }
   int w=0,h=0;
   TextMeasure(g_plFont[i],g_plFs[i],text,w,h);
   if(w<=g_plMaxW[i])
     {
      PSetText(name1,text);
      PSetText(name2,"");
      return;
     }
   //--- longest prefix ending at a space that fits
   int n=StringLen(text);
   int cut=-1;
   for(int k=1; k<n; k++)
     {
      if(StringGetCharacter(text,k)!=' ')
         continue;
      TextMeasure(g_plFont[i],g_plFs[i],StringSubstr(text,0,k),w,h);
      if(w<=g_plMaxW[i])
         cut=k;
      else
         break;
     }
   if(cut<0)
     {
      PSetText(name1,text);
      PSetText(name2,"");
      return;
     }
   PSetText(name1,StringSubstr(text,0,cut));
   PSetText(name2,StringSubstr(text,cut+1));
  }

//--- v1.8: word-wrap a long text over several labels (the last one is cut with "..")
void PSetTextN(string base,int cnt,string text)
  {
   for(int k=1; k<=cnt; k++)
     {
      string nm="RP_T_"+base+IntegerToString(k);
      int i=PLabelIndex(nm);
      if(i<0)
         return;
      if(k==cnt || text=="")
        {
         PSetText(nm,text);
         text="";
         continue;
        }
      int w=0,h=0;
      TextMeasure(g_plFont[i],g_plFs[i],text,w,h);
      if(w<=g_plMaxW[i])
        {
         PSetText(nm,text);
         text="";
         continue;
        }
      int n=StringLen(text);
      int cut=-1;
      for(int q=1; q<n; q++)
        {
         if(StringGetCharacter(text,q)!=' ')
            continue;
         TextMeasure(g_plFont[i],g_plFs[i],StringSubstr(text,0,q),w,h);
         if(w<=g_plMaxW[i])
            cut=q;
         else
            break;
        }
      if(cut<0)
        {
         PSetText(nm,text);
         text="";
        }
      else
        {
         PSetText(nm,StringSubstr(text,0,cut));
         text=StringSubstr(text,cut+1);
        }
     }
  }

string ReadEdit(string id,string def)
  {
   string name="RP_E_"+id;
   if(ObjectFind(0,name)<0)
      return def;
   return ObjectGetString(0,name,OBJPROP_TEXT);
  }

//--- copy edit field contents into settings (before rebuild / on ENDEDIT)
void PanelReadEdits()
  {
   if(g_page==0 && !g_collapsed)
     {
      g_startStr=ReadEdit("START",g_startStr);
      g_ffStr=ReadEdit("FF",g_ffStr);
      double v;
      v=StringToDouble(ReadEdit("RISK",DoubleToString(g_riskPct,2)));
      if(v>0.0 && v<=100.0)
         g_riskPct=v;
      v=StringToDouble(ReadEdit("LOTS",DoubleToString(g_manualLots,2)));
      if(v>0.0)
         g_manualLots=v;
      v=StringToDouble(ReadEdit("SL",DoubleToString(g_slPts,0)));
      if(v>=0.0)
         g_slPts=v;
      v=StringToDouble(ReadEdit("RR",DoubleToString(g_rr,2)));
      if(v>=0.0)
         g_rr=v;
      v=StringToDouble(ReadEdit("RBAL",DoubleToString(g_resetBal,2)));
      if(v>0.0)
         g_resetBal=v;
      v=StringToDouble(ReadEdit("PCT",DoubleToString(g_customPct,0)));
      if(v>0.0 && v<=100.0)
         g_customPct=v;
     }
   if(g_page==3 && !g_collapsed && g_pkG<0)
      g_notes=Sanitize(ReadEdit("NOTES",g_notes));
  }

string SpeedText()
  {
   double s=g_speeds[g_speedIdx];
   if(s<=0.0)
      return "MAX";
   return "x"+DoubleToString(s,0);
  }

string SelText()
  {
   int i=FindPos(g_selId);
   if(i<0)
      return "Sel: none";
   return "Sel: #"+IntegerToString(g_pos[i].id)+" "+TypeName(g_pos[i].type)+" "+LotStr(g_pos[i].lots);
  }

void PanelClear()
  {
   ObjectsDeleteAll(0,"RP_B_");
   ObjectsDeleteAll(0,"RP_E_");
   ObjectsDeleteAll(0,"RP_T_");
   ObjectDelete(0,"RP_BG");
   ObjectDelete(0,"RP_HDR");
   ArrayResize(g_plName,0);
   ArrayResize(g_plMaxW,0);
   ArrayResize(g_plFs,0);
   ArrayResize(g_plFont,0);
  }

void PanelBuildOnce()
  {
   PanelClear();
   if(g_collapsed)
     {
      PBtn("COLL",0,0,110,"REPLAY  [+]",C_HDR,9);
      g_panelH=ROW_H;
      ChartRedraw(0);
      return;
     }
   //--- background + header bar first so they sit behind
   PRect("RP_BG",PNL_X-SCX(4),PNL_Y-SC(4),SCX(PNL_W+8),SC(100),C_BG,C_BORDER,90);
   PRect("RP_HDR",PNL_X-SCX(4),PNL_Y-SC(4),SCX(PNL_W+8),SC(ROW_S+4),C_HDR,C_BORDER,95);
   PLabel("TITLE",2,0,"REPLAY  "+g_sym,clrWhite,9,178,"Arial Bold");
   PBtn("WDN",184,0,26,"W-",C_BTN);
   PBtn("WUP",214,0,26,"W+",C_BTN);
   PBtn("SCDN",244,0,26,"A-",C_BTN);
   PBtn("SCUP",274,0,26,"A+",C_BTN);
   PBtn("COLL",304,0,28,"_",C_BTN);
   PTip("RP_B_WDN","Panel narrower");
   PTip("RP_B_WUP","Panel wider");
   PTip("RP_B_SCDN","Whole panel smaller");
   PTip("RP_B_SCUP","Whole panel bigger");
   PTip("RP_B_COLL","Minimise the panel");
   //--- tabs (v1.7: TAGS -> PLAN + REVIEW)
   string tabs[5]= {"MAIN","ARRAYS","SESSIONS","PLAN","REVIEW"};
   int ty=ROW_S+4;
   for(int t=0; t<5; t++)
     {
      bool act=(g_page==t);
      PBtn("PAGE"+IntegerToString(t),t*67,ty,64,(act ? "> "+tabs[t]+" <" : tabs[t]),(act ? C_ON : C_OFF),8,(act ? clrWhite : C_OFFTXT));
     }
   int y=ty+ROW_S+6;
   if(g_page==0)
      y=BuildMain(y);
   else if(g_page==1)
      y=BuildArrays(y);
   else if(g_page==2)
      y=BuildSessions(y);
   else if(g_page==3)
      y=BuildPlan(y);
   else
      y=BuildReview(y);
   g_panelH=y+4;
   ObjectSetInteger(0,"RP_BG",OBJPROP_YSIZE,SC(g_panelH+8));
  }

//--- build at the chosen scale; shrink once if the panel does not fit the chart window
void PanelBuild()
  {
   g_scaleEff=g_scale;
   PanelBuildOnce();
   int ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS,0);
   g_lastChartH=ch;
   if(!g_collapsed && ch>100 && cw>100)
     {
      double fitH=(double)(ch-PNL_Y-10)/(double)(g_panelH+8);
      double fitW=(double)(cw-PNL_X-10)/((double)(PNL_W+8)*g_wscale);
      double fit=MathMin(fitH,fitW);
      if(fit<g_scaleEff)
        {
         g_scaleEff=MathMax(0.75,fit);
         PanelBuildOnce();
        }
     }
   PanelRefresh();
   if(InpPanelSelfCheck)
     {
      int bad=PanelSelfCheck();
      if(bad>0)
         SetErr("Layout check: "+IntegerToString(bad)+" overlap(s) - see Experts log");
     }
  }

int BuildMain(int y)
  {
   string bases[3]= {"EURUSD","GBPUSD","XAUUSD"};
   string cur=BaseOf(g_src);
   for(int i=0; i<3; i++)
      PBtn("SYM"+IntegerToString(i),i*70,y,68,bases[i],(cur==bases[i] ? C_ON : C_BTN));
   PBtn("TFCH",212,y,120,"Open M15/H1/H4",C_BTN);
   y+=ROW_S;
   if(g_startStr=="")
      g_startStr=TStr(SimTime());
   //--- v1.6: short format hint (fitted to the panel width); details are in the button tooltips
   PLabel("LTHINT",0,y,"Date: YYYY.MM.DD HH:MM  (server time, add NY = New York)",clrKhaki,7);
   y+=18;
   PLabel("LST",0,y,"Start",clrSilver,8,32);
   PEdit("START",34,y,124,g_startStr);
   PBtn("START",162,y,80,"Restart here",C_JFWD);
   PBtn("PICK",246,y,86,(g_pickMode ? "Cancel pick" : "Click chart"),(g_pickMode ? C_WARN : C_JFWD));
   PTip("RP_E_START","Start time: YYYY.MM.DD HH:MM (server time; add ' NY' for New York time). Enter only checks it.");
   PTip("RP_B_START","Restart the replay at the Start time (all trades must be closed). The replay is paused afterwards: press PLAY.");
   PTip("RP_B_PICK","Pick mode: click any candle on the chart to restart the replay there");
   y+=ROW_S;
   //--- v1.5: account reset (2-step confirm), reset balance, and "reset on restart" toggle
   bool armed=(g_resetArmMs>0 && GetTickCount64()<=g_resetArmMs);
   PBtn("RSTACC",0,y,92,(armed ? "Sure? Again!" : "Reset acct"),(armed ? C_WARN : C_CLALL));
   PLabel("LRBAL",98,y,"Bal",clrSilver,8,22);
   PEdit("RBAL",122,y,72,DoubleToString(g_resetBal,2));
   if(g_resetOnRestart)
      PBtn("RSTONR",198,y,134,"Reset on restart: ON",C_WARN,7);
   else
      PBtn("RSTONR",198,y,134,"Reset on restart: off",C_OFF,7,C_OFFTXT);
   y+=ROW_S;
   PBtn("JWEEK",0,y,62,"<< Week",C_JBACK);
   PBtn("JDAY",66,y,62,"< Day",C_JBACK);
   PBtn("FDAY",132,y,62,"Day >",C_JFWD);
   PBtn("FLON",198,y,66,"London >",C_JFWD);
   PBtn("FNY",268,y,64,"NY >",C_JFWD);
   y+=ROW_S;
   PBtn("PLAY",0,y,62,"PLAY",C_PLAY,9);
   PBtn("SPDN",66,y,26,"<<",C_PLAY);
   PLabel("SPD",96,y,SpeedText(),clrYellow,9,42);
   PBtn("SPUP",140,y,26,">>",C_PLAY);
   PBtn("STEP",172,y,78,"Step 1 bar",C_PLAY);
   PBtn("STEPTF",254,y,78,TfName(g_stepTfs[g_stepTfIdx]),C_PLAY);
   y+=ROW_S;
   if(g_ffStr=="")
      g_ffStr=TStr(SimTime()+3600);
   PLabel("LFF",0,y,"Go to",clrSilver,8,32);
   PEdit("FF",34,y,124,g_ffStr);
   PBtn("GO",162,y,80,"Go  >>",C_PLAY);
   PBtn("TNOW",246,y,86,"Fill = now",C_BTN);
   PTip("RP_E_FF","Go-to time: YYYY.MM.DD HH:MM (server time; add ' NY' for New York time)");
   PTip("RP_B_GO","Fast-forward (MAX speed) to the Go-to time; open trades keep running. An earlier time restarts there instead.");
   PTip("RP_B_TNOW","Copy the current replay time into both boxes (Go to = +1 hour), then edit only the digits you need");
   y+=ROW_S;
   PLabel("TIME",0,y,"",clrAqua);
   y+=18;
   PLabel("MSG",0,y,"",clrSilver,7);
   y+=16;
   PLabel("MSG2",0,y,"",clrSilver,7);
   y+=18;
   PLabel("SEC1",0,y,"--- TRADE ---",clrGold);
   y+=18;
   PLabel("LRISK",0,y,"Risk%",clrSilver,8,34);
   PEdit("RISK",36,y,44,DoubleToString(g_riskPct,2));
   PLabel("LLOT",84,y,"Lots",clrSilver,8,28);
   PEdit("LOTS",114,y,44,DoubleToString(g_manualLots,2));
   PBtn("MODE",162,y,80,(g_manualMode ? "MANUAL lots" : "RISK % lots"),C_BTN);
   PLabel("LCOM",248,y,"Comm "+DoubleToString(InpCommissionPerLot,2),clrSilver,7,84);
   y+=ROW_S;
   PLabel("LSL",0,y,"SL pt",clrSilver,8,34);
   PEdit("SL",36,y,44,DoubleToString(g_slPts,0));
   PLabel("LRR",84,y,"TP R",clrSilver,8,28);
   PEdit("RR",114,y,44,DoubleToString(g_rr,2));
   PBtn("SLATR",162,y,80,(g_slAtr ? "SL: ATR" : "SL: points"),(g_slAtr ? C_ON : C_BTN));
   PBtn("PEND",246,y,86,(g_pendMode ? "PENDING" : "MARKET"),(g_pendMode ? C_PEND : C_BTN));
   y+=ROW_S;
   //--- v1.9 spec 6.1: the three entry models, each with its own button
   PBtn("MN",0,y,106,"Normal: "+(g_modelOn[RP_M_NORMAL] ? "ON" : "off"),
        (g_modelOn[RP_M_NORMAL] ? C_JBACK : C_OFF),8,(g_modelOn[RP_M_NORMAL] ? clrWhite : C_OFFTXT));
   PBtn("MA",113,y,106,"AGGR: "+(g_modelOn[RP_M_AGGR] ? "ON" : "off"),
        (g_modelOn[RP_M_AGGR] ? InpColAggr : C_OFF),8,(g_modelOn[RP_M_AGGR] ? clrWhite : C_OFFTXT));
   PBtn("MV",226,y,106,"V-AGGR: "+(g_modelOn[RP_M_VAGGR] ? "ON" : "off"),
        (g_modelOn[RP_M_VAGGR] ? InpColVAggr : C_OFF),8,(g_modelOn[RP_M_VAGGR] ? clrWhite : C_OFFTXT));
   PTip("RP_B_MN","Normal model: lines behind the higher-TF array that reacted (SL distance 1 x the plan SL)");
   PTip("RP_B_MA","AGGR model: stop behind the array the reaction built ("+DoubleToString(InpAggrFactor,2)+" x the Normal distance), dotted lines");
   PTip("RP_B_MV","V-AGGR model: stop behind a lower-TF pivot ("+DoubleToString(InpVAggrFactor,2)+" x the Normal distance), dotted lines");
   y+=ROW_S;
   if(g_planActive)
     {
      PBtn("CONFIRM",0,y,212,(g_planDir>0 ? "CONFIRM BUY" : "CONFIRM SELL")+PlanOpenText()+
           (g_planPending ? " (pending)" : ""),(g_planDir>0 ? C_BUY : C_SELL),9);
      PBtn("CANCEL",216,y,116,"CANCEL",C_WARN,9);
      PTip("RP_B_CONFIRM","One real trade for every model that is ON, each with the full Risk% (the risk is never split)");
     }
   else
     {
      PBtn("BUY",0,y,164,"BUY",C_BUY,9);
      PBtn("SELL",168,y,164,"SELL",C_SELL,9);
     }
   y+=ROW_S;
   PLabel("PLANI",0,y,"",clrKhaki);
   y+=18;
   PBtn("SELP",0,y,26,"<",C_BTN);
   PBtn("SELN",30,y,26,">",C_BTN);
   PLabel("SEL",62,y,"",clrWhite);
   y+=ROW_S;
   //--- v1.7: reason strip after a partial close or an SL move
   if(g_rsKind!=0)
     {
      PLabel("RSL",0,y,g_rsInfo,clrKhaki,7,96);
      PBtn("RSP",98,y,20,"<",C_BTN);
      PBtn("RSR",120,y,130,RsReasonText(),(g_rsIdx>=0 ? C_JBACK : C_OFF),7,(g_rsIdx>=0 ? clrNONE : C_OFFTXT));
      PBtn("RSN",252,y,20,">",C_BTN);
      PBtn("RSOK",274,y,28,"OK",C_BUY);
      PBtn("RSX",304,y,28,"x",C_OFF,8,clrWhite);
      PTip("RP_B_RSR","Reason (click / < > = next). OK saves it to the journal, x skips");
      y+=ROW_S;
     }
   PBtn("P25",0,y,60,"Close 25%",C_CLOSE);
   PBtn("P50",64,y,60,"Close 50%",C_CLOSE);
   PEdit("PCT",128,y,40,DoubleToString(g_customPct,0));
   PBtn("PCUST",172,y,70,"Close "+DoubleToString(g_customPct,0)+"%",C_CLOSE);
   PTip("RP_E_PCT","Your own partial-close percentage (1-100) for the button on the right");
   PTip("RP_B_PCUST","Close this % of the selected position (the % is the number in the box on the left)");
   PBtn("ADDST",246,y,86,"Add SL/TP",C_BTN);
   y+=ROW_S;
   PBtn("BE",0,y,80,"Breakeven",C_BTN);
   PBtn("CLOSE",84,y,120,"Close / Cancel sel",C_CLOSE);
   PBtn("CLALL",208,y,124,"CLOSE ALL",C_CLALL);
   y+=ROW_S;
   PLabel("BAL",0,y,"",clrWhite,9);
   y+=18;
   PLabel("EQ",0,y,"",clrWhite,9);
   y+=18;
   //--- v1.9: stops per London / New York window
   PLabel("STOPS",0,y,"",clrKhaki,7);
   y+=16;
   //--- v1.9: spec 7.1 (InpAutoRun) and spec 7.4 (CP here)
   if(g_autoRun)
      PBtn("AUTORUN",0,y,164,"AutoRun: ON",C_BUY,8);
   else
      PBtn("AUTORUN",0,y,164,"AutoRun: off",C_OFF,8,C_OFFTXT);
   PTip("RP_B_AUTORUN","InpAutoRun: the clear-cut rules run by themselves (14:00 NY, window end R>=1, Friday 15:30, AGGR 2R/1R, R:R=3, Covering Candle). Off = reminder with Run instead");
   PBtn("CPHERE",168,y,164,"CP here (near target)",C_JBACK,7);
   PTip("RP_B_CPHERE","A small CP formed near the target: suggestion from the next target probability (High = keep + BE, Med/Low = close 50%)");
   y+=ROW_S;
   if(g_remKey!="")
     {
      PLabel("REM1",0,y,"",clrKhaki,7);
      y+=16;
      PLabel("REM2",0,y,"",clrKhaki,7);
      y+=16;
      PLabel("REM3",0,y,"",clrKhaki,7);
      y+=18;
      if(g_remAct>0 && g_remAct2>0)
        {
         PBtn("RMRUN1",0,y,130,g_remLbl1,C_CLOSE,8);
         PBtn("RMRUN2",134,y,130,g_remLbl2,C_CLOSE,8);
         PBtn("RMSKIP",268,y,64,"Skip",C_OFF,8,clrWhite);
        }
      else if(g_remAct>0)
        {
         PBtn("RMRUN1",0,y,200,g_remLbl1,C_CLOSE,8);
         PBtn("RMSKIP",204,y,128,"Skip",C_OFF,8,clrWhite);
        }
      else
         PBtn("RMSKIP",0,y,332,"OK (got it)",C_BTN,8);
      PTip("RP_B_RMSKIP","Dismiss this reminder (it will not come back)");
      y+=ROW_S;
     }
   return y;
  }

bool AnyVisRow(int k)
  {
   for(int t=0; t<ICT_NTF; t++)
      if(g_vis[k][t] && IctCellValid(k,t))
         return true;
   return false;
  }

bool AnyVisCol(int t)
  {
   for(int k=0; k<ICT_KINDS; k++)
      if(g_vis[k][t] && IctCellValid(k,t))
         return true;
   return false;
  }

bool AnyVisAll()
  {
   for(int k=0; k<ICT_KINDS; k++)
      if(AnyVisRow(k))
         return true;
   return false;
  }

//--- ARRAYS matrix geometry (panel units): 9 TF columns (v1.7: + M30) after a 76-wide type column
#define ACX0 78
#define ACW  26
#define ACSTEP 28
int ACX(int t)
  {
   return ACX0+t*ACSTEP;          // last column: 78+8*28+26 = 328 <= PNL_W
  }

int BuildArrays(int y)
  {
   PBtn("AALLON",0,y,80,"All ON",C_ON);
   PBtn("AALLOFF",84,y,80,"All OFF",C_OFF,8,clrWhite);
   PBtn("ADRAW",168,y,164,(g_drawArrays ? "Drawing: ON" : "Drawing: OFF"),(g_drawArrays ? C_BUY : C_SELL));
   PTip("RP_B_AALLON","Turn EVERY type on EVERY timeframe on");
   PTip("RP_B_AALLOFF","Turn everything off");
   y+=ROW_S;
   PLabel("AMAXL",0,y,"Max per TF",clrSilver,8,64);
   PBtn("AMAXD",66,y,24,"-",C_BTN);
   PLabel("AMAXV",94,y,IntegerToString(g_maxPer),clrYellow,9,20);
   PBtn("AMAXU",116,y,24,"+",C_BTN);
   PBtn("AMIT",168,y,164,(g_showOld ? "Mitigated: SHOWN" : "Mitigated: HIDDEN"),(g_showOld ? C_PEND : C_OFF),8,(g_showOld ? clrNONE : clrWhite));
   y+=ROW_S+4;
   PLabel("AHDR",0,y,"Type \\ TF",clrSilver,7,76);
   for(int t=0; t<ICT_NTF; t++)
     {
      color hc=TfColor(t);
      bool colOn=AnyVisCol(t);
      PBtn("ACOL"+IntegerToString(t),ACX(t),y,ACW,IctTfName(t),(colOn ? hc : Blend(hc,C_BG,0.40)),8,(colOn ? clrNONE : clrWhite));
      PTip("RP_B_ACOL"+IntegerToString(t),IctTfName(t)+": click = turn this TF column OFF (does not turn anything on)");
     }
   y+=ROW_S;
   for(int k=0; k<ICT_KINDS; k++)
     {
      bool rowOn=AnyVisRow(k);
      //--- v1.6: the type name is a label-like button: it only turns its row OFF, never all TFs on
      PBtn("AROW"+IntegerToString(k),0,y,76,IctKindName(k),(rowOn ? C_ON : C_BTN),7);
      PTip("RP_B_AROW"+IntegerToString(k),IctKindName(k)+": click a TF cell to turn it on. Clicking the name turns this row OFF.");
      for(int t=0; t<ICT_NTF; t++)
        {
         string id="ACELL"+IntegerToString(k)+"_"+IntegerToString(t);
         if(!IctCellValid(k,t))
            PBtn(id,ACX(t),y,ACW,"",C_INVALID);
         else
            if(g_vis[k][t])
               PBtn(id,ACX(t),y,ACW,"ON",TfColor(t),7);
            else
               PBtn(id,ACX(t),y,ACW,"off",C_OFF,7,C_OFFTXT);
        }
      y+=ROW_S;
     }
   PLabel("AINFO",0,y,"Click a cell = that type on that TF only (click again = off).",clrSilver,7);
   y+=16;
   PLabel("AINFO2",0,y,"Type / TF header = turn that row / column OFF. All ON = everything.",clrSilver,7);
   y+=18;
   return y;
  }

int BuildSessions(int y)
  {
   PLabel("XHDR",0,y,"--- TODAY'S LONDON / NEW YORK WINDOWS + TF CANDLES ---",clrGold,7);
   y+=18;
   for(int w=0; w<2; w++)
     {
      string txt=NYWinTitle(w)+(g_nyWinOn[w] ? "  ON" : "  off");
      if(g_nyWinOn[w])
         PBtn("NYW"+IntegerToString(w),w*168,y,164,txt,NYWinColor(w),8);
      else
         PBtn("NYW"+IntegerToString(w),w*168,y,164,txt,C_OFF,8,C_OFFTXT);
      PTip("RP_B_NYW"+IntegerToString(w),NYWinName(w)+" trading window "+NYWinSpec(w)+" (New York time) - news of the window appear below");
     }
   y+=ROW_S;
   ENUM_TIMEFRAMES ctf=(ENUM_TIMEFRAMES)_Period;
   ENUM_TIMEFRAMES hi=LadderHigher(ctf),lo=LadderLower(ctf);
   string tHi="Higher TF "+(hi!=PERIOD_CURRENT ? TfName(hi) : "-");
   string tLo="Lower TF "+(lo!=PERIOD_CURRENT ? TfName(lo) : "-");
   if(g_miniHi)
      PBtn("MINIH",0,y,114,tHi,C_ON,8);
   else
      PBtn("MINIH",0,y,114,tHi,C_OFF,8,C_OFFTXT);
   if(g_miniLo)
      PBtn("MINIL",118,y,114,tLo,C_ON,8);
   else
      PBtn("MINIL",118,y,114,tLo,C_OFF,8,C_OFFTXT);
   PLabel("MINIC",236,y,"forming candle",clrSilver,7,96);
   y+=ROW_S;
   //--- v1.9 spec 1.6: red news on the chart has its own switch, independent of this list
   if(g_newsOnChart)
      PBtn("NCHART",0,y,220,"Red news on chart: ON",C_SELL,8);
   else
      PBtn("NCHART",0,y,220,"Red news on chart: off",C_OFF,8,C_OFFTXT);
   PTip("RP_B_NCHART","Show the red news of the day on the chart: "+IntegerToString(InpNewsChartMinutes)+
        " minutes before to "+IntegerToString(InpNewsChartMinutes)+" minutes after each red news (spec 1.6)");
   PLabel("NCHL",226,y,"+/-"+IntegerToString(InpNewsChartMinutes)+" min",clrSilver,7,106);
   y+=ROW_S+6;
   //--- v1.9: news of today's London / New York windows (the schedule only, never the result)
   PLabel("NWH",0,y,"--- NEWS in today's London / New York windows (level "+IntegerToString(InpNewsLevel)+"+) ---",clrGold,7);
   y+=18;
   string nl[];
   int nn=RuNewsPanelLines(nl,9);
   for(int q=0; q<nn; q++)
     {
      color nc=clrSilver;
      if(StringFind(nl[q]," RED ")>=0)
         nc=C'255,110,110';
      else if(StringFind(nl[q]," ORANGE ")>=0)
         nc=C'255,170,60';
      else if(StringFind(nl[q]," YELLOW ")>=0)
         nc=clrKhaki;
      else if(StringFind(nl[q],"window")>0)
         nc=clrWhite;
      PLabel("NW"+IntegerToString(q),0,y,nl[q],nc,7);
      y+=16;
     }
   if(!g_nyWinOn[0] && !g_nyWinOn[1])
      PLabel("NWN",0,y,"Switch the London / New York window ON (buttons above) to see its news.",clrSilver,7);
   else
      PLabel("NWN",0,y,g_newsNote,clrSilver,7);
   y+=ROW_S;
   PLabel("SHDR",0,y,"--- SESSIONS / KILLZONES ---",clrGold,7);
   y+=18;
   PBtn("SALLON",0,y,80,"All ON",C_ON);
   PBtn("SALLOFF",84,y,80,"All OFF",C_OFF,8,clrWhite);
   y+=ROW_S+4;
   for(int i=0; i<RP_NSESS; i++)
     {
      int col=i%2;
      int x=col*168;
      string txt=g_sess[i].name+"  "+StringFormat("%02d:%02d",g_sess[i].startMin/60,g_sess[i].startMin%60);
      if(g_sess[i].style!=SESS_LINE)
         txt+=StringFormat("-%02d:%02d",g_sess[i].endMin/60,g_sess[i].endMin%60);
      if(g_sessOn[i])
         PBtn("SESS"+IntegerToString(i),x,y,164,txt,g_sess[i].clr,7);
      else
         PBtn("SESS"+IntegerToString(i),x,y,164,txt,C_OFF,7,C_OFFTXT);
      if(col==1)
         y+=ROW_S;
     }
   if(RP_NSESS%2==1)
      y+=ROW_S;
   int diff=TzServerMinusNY(g_tz,SimTime());
   string mode=(InpServerTZMode==0 ? "auto" : "manual");
   PLabel("TZ",0,y,"Times are New York. Server - NY = "+IntegerToString(diff)+"h ("+mode+")",clrSilver,7);
   y+=18;
   PLabel("TZ2",0,y,"Now: "+ActiveWindows(false)+" / "+ActiveWindows(true),clrSilver,7);
   y+=18;
   return y;
  }

//+------------------------------------------------------------------+
//| v1.9 PLAN page: sub-tabs BIAS / ENTRY / TARGET / MANAGE            |
//| Every item is one row:  [n] [main choice] [TF] [prob] [Up] [x]     |
//| The number button switches that item ON/OFF (it stays in the list,  |
//| spec 9.1.4 / 9.1.8); Defaults restores the group default.          |
//+------------------------------------------------------------------+
#define TG_LW   44     // row label width
#define TG_X1   46     // first button of the bias row
#define TG_XT1  194    // "<" of the TF group
#define TG_XT2  216    // TF value
#define TG_WT2  94
#define TG_XT3  312    // ">" of the TF group
#define TG_WS   20     // width of < and >
#define PG_ROWS 6      // rows per page (a group holds up to 16 items)

void TagTfBtns(string key,int y,int tf)
  {
   PBtn("TG"+key+"P",TG_XT1,y,TG_WS,"<",C_BTN);
   if(tf>=0)
      PBtn("TG"+key,TG_XT2,y,TG_WT2,g_tfNames[tf],TfColor(tf));
   else
      PBtn("TG"+key,TG_XT2,y,TG_WT2,"TF -",C_OFF,8,C_OFFTXT);
   PBtn("TG"+key+"N",TG_XT3,y,TG_WS,">",C_BTN);
  }

//--- planned R text of model m (ENTRY tab) and its colour
string PlanRRTextM(int m,color &c)
  {
   string mn=DoubleToString(MinRR(),1);
   if(g_planActive)
     {
      double rr=PlanRRModel(m);
      if(rr<=0.0)
        {
         c=C'255,140,60';
         return ModelName(m)+": SL/TP on the wrong side";
        }
      c=(RRBelowMin(rr) ? C'255,140,60' : clrLimeGreen);
      return (RRBelowMin(rr) ? ModelName(m)+" R<"+mn+" !  R:R "+D2(rr)+"  (min "+mn+", not blocked)"
                             : ModelName(m)+" R:R "+D2(rr)+"  OK (min "+mn+")");
     }
   int i=FindPos(g_selId);
   if(m==0 && i>=0 && g_pos[i].plannedRR>0.0)
     {
      c=(RRBelowMin(g_pos[i].plannedRR) ? C'255,140,60' : clrSilver);
      return "Sel #"+IntegerToString(g_pos[i].id)+" planned R:R "+D2(g_pos[i].plannedRR)+
             (RRBelowMin(g_pos[i].plannedRR) ? "  R<"+mn+" !" : "")+" (min "+mn+")";
     }
   c=clrSilver;
   return (m==0 ? "R:R: press BUY/SELL on MAIN to plan (min "+mn+")" : "");
  }

string PBtnId(int g,int s,int f)
  {
   return "PS"+IntegerToString(g)+"_"+IntegerToString(s)+"_"+IntegerToString(f);
  }

//--- one field button of a slot
void PlanFieldBtn(int g,int s,int f,int x,int y,int w)
  {
   string id=PBtnId(g,s,f);
   int v=PlanGetField(g,s,f);
   string t=PlanFieldValue(g,s,f);
   bool on=PlanSlotOn(g,s);
   if(v<0 || t=="")
     {
      PBtn(id,x,y,w,PlanFieldEmpty(g,f),(on ? C_OFF : C_INVALID),7,(on ? C_OFFTXT : C_OFFTXT));
      return;
     }
   color bg=C_BTN;
   if(f==PF_A)
      bg=C_JBACK;
   else if(f==PF_T)
      bg=TfColor(v);
   else if(f==PF_P)
      bg=(v==0 ? C_BUY : (v==1 ? C_PEND : C_SELL));
   else if(f==PF_B && g==PG_CONF)
      bg=(v==0 ? C_JBACK : C_WARN);
   else if(f==PG_PART && f==PF_B)
      bg=C_JBACK;
   else if(f==PF_B && g==PG_TARGET)
      bg=(v==0 ? C_ON : C_OFF);
   if(!on)
      bg=Blend(bg,C_BG,0.30);
   PBtn(id,x,y,w,t,bg,(f==PF_A ? 8 : 7));
  }

//--- the rows of one slot. returns the next y
int PlanSlotRows(int g,int s,int y)
  {
   bool on=PlanSlotOn(g,s);
   string nid=PBtnId(g,s,8);
   PBtn(nid,0,y,16,IntegerToString(s+1),(on ? C_ON : C_OFF),7,(on ? clrWhite : C_OFFTXT));
   PTip("RP_B_"+nid,"Click = switch this item ON / OFF. It stays in the list (spec 9.1.4 / 9.1.8)");
   if(g==PG_CONF)
     {
      PlanFieldBtn(g,s,PF_A,18,y,90);
      PlanFieldBtn(g,s,PF_B,112,y,46);
     }
   else
      PlanFieldBtn(g,s,PF_A,18,y,140);
   PlanFieldBtn(g,s,PF_T,162,y,44);
   PlanFieldBtn(g,s,PF_P,210,y,44);
   PBtn(PBtnId(g,s,6),258,y,34,"Up",(s>0 ? C_BTN : C_OFF),7,(s>0 ? clrNONE : C_OFFTXT));
   PBtn(PBtnId(g,s,7),296,y,36,"x",C_CLOSE,8);
   PTip("RP_B_"+PBtnId(g,s,7),"Switch this item OFF (it is not deleted)");
   string tip=PlanTip(g,PlanGetField(g,s,PF_A));
   if(tip!="")
      PTip("RP_B_"+PBtnId(g,s,PF_A),tip);
   PTip("RP_B_"+PBtnId(g,s,PF_P),"Probability of success: High > Med > Low > not set");
   PTip("RP_B_"+PBtnId(g,s,6),"Move up (higher priority)");
   y+=ROW_S;
   string opts[];
   if(g==PG_BIAS)
     {
      if(PlanList(g,PF_D,PlanGetField(g,s,PF_A),opts)>0)
        {
         PlanFieldBtn(g,s,PF_D,18,y,314);
         y+=ROW_S;
        }
     }
   else if(g==PG_TARGET)
     {
      PlanFieldBtn(g,s,PF_B,18,y,100);
      PlanFieldBtn(g,s,PF_C,122,y,210);
      PTip("RP_B_"+PBtnId(g,s,PF_B),"Firm target or low-probability target");
      PTip("RP_B_"+PBtnId(g,s,PF_C),"When the target should be reached: inside / outside the dotted London (01:30-05:30) and New York (07:00-12:00) windows, same day, next day, later days");
      y+=ROW_S;
     }
   else if(g==PG_STOP)
     {
      PlanFieldBtn(g,s,PF_C,18,y,314);
      y+=ROW_S;
     }
   else if(g==PG_PART)
     {
      PlanFieldBtn(g,s,PF_B,18,y,140);
      PlanFieldBtn(g,s,PF_C,162,y,80);
      PlanFieldBtn(g,s,PF_D,246,y,86);
      PTip("RP_B_"+PBtnId(g,s,PF_B),"Arrays where you plan to close part (multi-select: OB+FVG+OldHL...)");
      PTip("RP_B_"+PBtnId(g,s,PF_C),"Planned % of the position to close");
      PTip("RP_B_"+PBtnId(g,s,PF_D),"Planned R where you close it");
      y+=ROW_S;
     }
   return y;
  }

int PlanGroupHeader(int g,int y,string title)
  {
   PLabel("GH"+IntegerToString(g),0,y,title,clrGold,7,196);
   PBtn("GD"+IntegerToString(g),200,y,64,"Defaults",C_JFWD,7);
   PBtn("GC"+IntegerToString(g),268,y,64,"Clear",C_CLOSE,7);
   PTip("RP_B_GD"+IntegerToString(g),"Restore the defaults of this group (spec 9.1.2)");
   PTip("RP_B_GC"+IntegerToString(g),"Switch every item of this group OFF (nothing is deleted)");
   return y+ROW_S;
  }

int PlanGroupRows(int g,int y)
  {
   int n=PlanCount(g);
   int pages=(n>0 ? (n+PG_ROWS-1)/PG_ROWS : 1);
   if(g_pgPage[g]<0)
      g_pgPage[g]=0;
   if(g_pgPage[g]>=pages)
      g_pgPage[g]=pages-1;
   int s0=g_pgPage[g]*PG_ROWS;
   int s1=(int)MathMin(n,s0+PG_ROWS);
   if(pages>1)
     {
      PBtn("GP"+IntegerToString(g)+"P",18,y,26,"<",C_BTN);
      PLabel("GPL"+IntegerToString(g),48,y,"page "+IntegerToString(g_pgPage[g]+1)+"/"+IntegerToString(pages)+
            " ("+IntegerToString(n)+" items)",clrSilver,7,180);
      PBtn("GP"+IntegerToString(g)+"N",232,y,26,">",C_BTN);
      y+=ROW_S;
     }
   for(int s=s0; s<s1; s++)
      y=PlanSlotRows(g,s,y);
   if(n<PlanMaxSlots(g))
     {
      PBtn("PADD"+IntegerToString(g),18,y,140,"+ add "+PlanGroupWord(g),C_BTN,7);
      PTip("RP_B_PADD"+IntegerToString(g),"Add a new item: it starts ON with the group defaults; the existing items stay as they are (spec 9.1.5)");
      y+=ROW_S;
     }
   return y;
  }

//--- picker grid for the open field (replaces the sub-tab content)
int BuildPicker(int y)
  {
   bool multi=(g_pkG==PG_PART && g_pkF==PF_B);
   string opts[];
   int a=(g_pkS>=0 && g_pkS<PG_MAXS ? PlanGetField(g_pkG,g_pkS,PF_A) : -1);
   int n=PlanList(g_pkG,g_pkF,a,opts);
   int off=PlanListOffset(g_pkG,g_pkF);
   int cur=(g_pkS>=0 && g_pkS<PG_MAXS ? PlanGetField(g_pkG,g_pkS,g_pkF) : -1);
   PLabel("PKH",0,y,"Pick "+PlanFieldName(g_pkG,g_pkF)+(multi ? " (click several, then Done)" : "")+
         " - "+PlanGroupWord(g_pkG)+" "+IntegerToString(g_pkS+1),clrGold,8,240);
   PBtn("PKX",246,y,86,(multi ? "Done" : "Cancel"),(multi ? C_BUY : C_WARN));
   y+=ROW_S;
   int pages=(n+PK_PER_PAGE-1)/PK_PER_PAGE;
   if(pages<1)
      pages=1;
   if(g_pkPage>=pages)
      g_pkPage=0;
   int i0=g_pkPage*PK_PER_PAGE;
   int i1=(int)MathMin(n,i0+PK_PER_PAGE);
   for(int i=i0; i<i1; i++)
     {
      int col=(i-i0)%3;
      bool sel;
      if(multi)
         sel=(cur>=0 && (cur & (1<<i))!=0);
      else
         sel=(cur>=0 && cur-off==i);
      color bg=(g_pkF==PF_T ? TfColor(i+off) : (sel ? C_ON : C_BTN));
      PBtn("PK"+IntegerToString(i),col*112,y,108,(sel ? "> "+opts[i] : opts[i]),bg,7);
      if(g_pkG==PG_BIAS && g_pkF==PF_A)
         PTip("RP_B_PK"+IntegerToString(i),PlanTip(PG_BIAS,i));
      if(col==2)
         y+=ROW_S;
     }
   if((i1-i0)%3!=0)
      y+=ROW_S;
   if(!multi)
      PBtn("PKNONE",0,y,108,(g_pkF==PF_A ? "(remove item)" : "(not set)"),C_OFF,7,clrWhite);
   if(pages>1)
     {
      PBtn("PKPP",112,y,52,"< page",C_BTN,7);
      PBtn("PKPN",168,y,52,"page >",C_BTN,7);
      PLabel("PKPG",226,y,IntegerToString(g_pkPage+1)+"/"+IntegerToString(pages),clrSilver,7,60);
     }
   y+=ROW_S;
   return y;
  }

int BuildPlan(int y)
  {
   string st[4]= {"BIAS","ENTRY","TARGET","MANAGE"};
   for(int t=0; t<4; t++)
     {
      bool act=(g_planTab==t);
      PBtn("PT"+IntegerToString(t),t*83,y,81,(act ? "> "+st[t]+" <" : st[t]),(act ? C_PLAY : C_OFF),8,(act ? clrWhite : C_OFFTXT));
     }
   y+=ROW_S+4;
   if(g_pkG>=0)
      return BuildPicker(y);
   if(g_planTab==0)
     {
      //--- bias direction, TF and probability (spec 2.2), then the six reasons
      PLabel("TLBI",0,y,"Bias",clrSilver,8,TG_LW);
      if(g_bDir==0)
         PBtn("TGBD",TG_X1,y,TG_XT1-4-TG_X1,"Bull",C_BUY);
      else if(g_bDir==1)
         PBtn("TGBD",TG_X1,y,TG_XT1-4-TG_X1,"Bear",C_SELL);
      else
         PBtn("TGBD",TG_X1,y,TG_XT1-4-TG_X1,"bias -",C_OFF,8,C_OFFTXT);
      TagTfBtns("BT",y,g_bTf);
      PTip("RP_B_TGBD","Probable bias direction (click: Bull > Bear > none)");
      y+=ROW_S;
      PLabel("TLBP",0,y,"Prob",clrSilver,8,TG_LW);
      if(g_bProb>=0)
         PBtn("TGBP",TG_X1,y,90,g_lProb[g_bProb],(g_bProb==0 ? C_BUY : (g_bProb==1 ? C_PEND : C_SELL)));
      else
         PBtn("TGBP",TG_X1,y,90,"prob -",C_OFF,8,C_OFFTXT);
      PTip("RP_B_TGBP","Probability of the bias: High > Medium > Low > not set. The trade management reads it (spec 2.2 / 7.1)");
      //--- spec 3.2: the sharp candle recorder
      PBtn("SHARP",142,y,190,(g_sharpPick ? "Sharp candle: click now" : "Sharp candle: click chart"),
           (g_sharpPick ? C_WARN : C_JFWD),7);
      PTip("RP_B_SHARP","Click this, then click the sharp candle on the chart. The EA records its TF, time, OHLC, the coverage % of the next up to 5 candles, the close beyond its open/close (same TF or 1-2 lower) and the origin block/swing");
      y+=ROW_S;
      PLabel("SHINFO",0,y,SharpInfoText(),(g_shTopState>0 ? clrAqua : clrSilver),7);
      y+=18;
      y=PlanGroupHeader(PG_BIAS,y,"Bias reasons (1 = most important)");
      y=PlanGroupRows(PG_BIAS,y);
      PLabel("BINF1",0,y,"TM = back on the path, hunt a pivot, return, new high/low.",clrSilver,7);
      y+=16;
      PLabel("BINF2",0,y,"CP = 3+ trending drives whose highs/lows do not separate.",clrSilver,7);
      y+=18;
     }
   else if(g_planTab==1)
     {
      y=PlanGroupHeader(PG_REACT,y,"Reaction arrays (1 = first choice)");
      y=PlanGroupRows(PG_REACT,y);
      y=PlanGroupHeader(PG_CONF,y,"Confirmations (Profile: Normal / AGGR / V-AGGR)");
      y=PlanGroupRows(PG_CONF,y);
      color c1=clrSilver;
      PLabel("PRR1",0,y,PlanRRTextM(0,c1),c1,8);
      y+=18;
      color c2=clrSilver;
      PLabel("PRR2",0,y,PlanRRTextM(1,c2),c2,8);
      y+=18;
      color c3=clrSilver;
      PLabel("PRR3",0,y,PlanRRTextM(2,c3),c3,8);
      y+=18;
     }
   else if(g_planTab==2)
     {
      y=PlanGroupHeader(PG_TARGET,y,"Targets (1 = main target)");
      y=PlanGroupRows(PG_TARGET,y);
      PLabel("TINF1",0,y,"London 01:30-05:30 / New York 07:00-12:00 NY = the dotted lines.",clrSilver,7);
      y+=18;
     }
   else
     {
      y=PlanGroupHeader(PG_STOP,y,"Stops (type, TF, probability / reason)");
      y=PlanGroupRows(PG_STOP,y);
      y=PlanGroupHeader(PG_PART,y,"Planned partial closes (array multi-select, %, R)");
      y=PlanGroupRows(PG_PART,y);
      int ns=ArraySize(g_setupList);
      PLabel("LSET",0,y,"Setup",clrSilver,8,48);
      PBtn("SETUP",50,y,282,(ns>0 ? g_setupList[g_setupIdx] : "-"),C_JBACK);
      y+=ROW_S;
      PLabel("LNOTE",0,y,"Notes",clrSilver,8,48);
      PEdit("NOTES",50,y,282,g_notes);
      y+=ROW_S;
      if(g_applyPlan)
         PBtn("TAGSEL",0,y,164,"Apply to selected: ON",C_ON,7);
      else
         PBtn("TAGSEL",0,y,164,"Apply to selected: off",C_OFF,7,C_OFFTXT);
      PBtn("PCLRALL",168,y,164,"Clear whole plan",C_CLOSE);
      PTip("RP_B_TAGSEL","Apply plan to selected (spec 9.10): every PLAN change is copied to the selected open position / order");
      PTip("RP_B_PCLRALL","Switch every PLAN group OFF and clear the bias");
      y+=ROW_S;
      PBtn("SELFT",0,y,332,"Self-test the tables and formulas (result: Experts log)",C_BTN,7);
      PTip("RP_B_SELFT","Runs the internal checks of v1.9 (plan defaults, ON/OFF, model factors, R formulas, REVIEW defaults) and prints PASS/FAIL to the Experts log. Your PLAN is restored afterwards.");
      y+=ROW_S;
     }
   PLabel("PINFO",0,y,"The plan is copied into each new order when it opens.",clrSilver,7);
   y+=18;
   return y;
  }

//+------------------------------------------------------------------+
//| v1.7 REVIEW page: outcome per item of a closed trade              |
//+------------------------------------------------------------------+
#define RV_PER_PAGE 8

color OutcomeColor(int o)
  {
   switch(o)
     {
      case 0: return C_SELL;
      case 1: return C_CLOSE;
      case 2: return C_BUY;
      case 3: return C_PEND;
     }
   return C_OFF;
  }

int BuildReview(int y)
  {
   int i=ReviewSelIdx();
   if(i<0)
     {
      PLabel("RV0",0,y,"No closed trades yet. Close a trade, then review it here.",clrSilver,8);
      y+=18;
      PLabel("RV1",0,y,"After a close the EA measures the extra R price moves (auto).",clrSilver,7);
      y+=18;
      return y;
     }
   PBtn("RVP",0,y,26,"<",C_BTN);
   PLabel("RVT",30,y,ReviewTitle(i),clrWhite,8,272);
   PBtn("RVN",306,y,26,">",C_BTN);
   PTip("RP_B_RVP","Older trade");
   PTip("RP_B_RVN","Newer trade");
   y+=ROW_S;
   PLabel("RVA",0,y,ReviewAutoText(i),clrAqua,7);
   y+=16;
   PLabel("RVB",0,y,ReviewBetterText(i),clrAqua,7);
   y+=16;
   PLabel("RVM",0,y,"Models: "+g_closed[i].stopModels,clrSilver,7);
   y+=18;
   PLabel("LXR",0,y,"Extra R after close",clrSilver,8,120);
   string xr=(g_closed[i].xrUser ? D2(g_closed[i].xr) : "auto");
   PEdit("XR",122,y,60,xr);
   PTip("RP_E_XR","Type your own value (in R) and press Enter. Empty or 'auto' = the measured value");
   if(g_closed[i].xrUser)
      PBtn("XRA",186,y,146,"Back to auto value",C_BTN,7);
   else
      PLabel("XRL",186,y,"= +"+D2(ReviewAutoR(g_closed[i]))+"R (measured)",clrAqua,7,146);
   y+=ROW_S;
   int n=ReviewItemCount(g_closed[i]);
   int pages=(n+RV_PER_PAGE-1)/RV_PER_PAGE;
   if(g_revPage>=pages)
      g_revPage=0;
   PLabel("RVH",0,y,"Outcome per item (click = next)",clrGold,7,200);
   if(pages>1)
     {
      PBtn("RVIP",204,y,26,"<",C_BTN);
      PLabel("RVIG",234,y,IntegerToString(g_revPage+1)+"/"+IntegerToString(pages),clrSilver,8,40);
      PBtn("RVIN",306,y,26,">",C_BTN);
     }
   y+=ROW_S;
   int k0=g_revPage*RV_PER_PAGE;
   int k1=(int)MathMin(n,k0+RV_PER_PAGE);
   for(int k=k0; k<k1; k++)
     {
      PLabel("RVL"+IntegerToString(k),0,y,ReviewItemName(g_closed[i],k),(k==0 ? clrWhite : clrSilver),7,190);
      int o=ReviewOutcome(g_closed[i],k);
      if(o>=0)
         PBtn("RVO"+IntegerToString(k),194,y,138,g_lOutcome[o],OutcomeColor(o),7);
      else
         PBtn("RVO"+IntegerToString(k),194,y,138,"outcome -",C_OFF,7,C_OFFTXT);
      PTip("RP_B_RVO"+IntegerToString(k),(o>=0 ? g_lOutcomeLong[o]+" - " : "")+"click: Fully failed > Partial, then failed + reverse > As planned > Hunted, then as planned > none");
      y+=ROW_S;
     }
   PBtn("RVALL",0,y,152,"All items = Overall",C_BTN,7);
   PTip("RP_B_RVALL","Copy the Overall outcome to every item that has none yet");
   if(g_closed[i].confirmed)
      PBtn("RVOK",156,y,84,"Confirmed",C_BUY,7);
   else
      PBtn("RVOK",156,y,84,"Confirm",C_CLOSE,7);
   PTip("RP_B_RVOK","Confirm these outcomes (spec 10.1): afterwards the items are not entered again");
   PLabel("RVS",244,y,"review.csv",clrSilver,7,88);
   y+=ROW_S;
   return y;
  }

//--- update dynamic texts only (cheap, called ~4x per second)
void PanelRefresh()
  {
   if(g_collapsed)
      return;
   PSetText("RP_T_TITLE","REPLAY  "+g_sym);
   if(g_page==0)
     {
      PSetText("RP_B_PLAY",(g_playing ? "PAUSE" : "PLAY"));
      PBtnColor("RP_B_PLAY",(g_playing ? C_PLAYON : C_PLAY));
      PSetText("RP_T_SPD",SpeedText());
      datetime ny=TzServerToNY(g_tz,SimTime());
      string st=(g_pickMode ? "PICK" : (g_ff ? "FAST-FWD" : (g_playing ? "PLAYING" : "PAUSED")));
      //--- v1.6: the symbol is already in the title bar; the line is fitted to the panel width
      PSetText("RP_T_TIME",TStrS(SimTime())+"  NY "+TimeToString(ny,TIME_MINUTES)+"  "+st);
      PSetText2("RP_T_MSG","RP_T_MSG2",g_msg);
      color mc=(g_msgErr ? C'255,140,60' : clrSilver);
      if(ObjectFind(0,"RP_T_MSG")>=0)
         ObjectSetInteger(0,"RP_T_MSG",OBJPROP_COLOR,mc);
      if(ObjectFind(0,"RP_T_MSG2")>=0)
         ObjectSetInteger(0,"RP_T_MSG2",OBJPROP_COLOR,mc);
      PSetText("RP_T_PLANI",PlanInfo());
      PSetText("RP_B_PCUST","Close "+DoubleToString(g_customPct,0)+"%");
      if(ObjectFind(0,"RP_T_PLANI")>=0)
        {
         double prr=PlanRRMin();
         ObjectSetInteger(0,"RP_T_PLANI",OBJPROP_COLOR,(prr>0.0 && RRBelowMin(prr) ? C'255,140,60' : clrKhaki));
        }
      PSetText("RP_T_SEL",SelText());
      PSetText("RP_T_STOPS",RuStopsText());
      if(ObjectFind(0,"RP_T_STOPS")>=0)
        {
         int rw=RuWinAt(SimTime());
         ObjectSetInteger(0,"RP_T_STOPS",OBJPROP_COLOR,(rw>=0 && RuBlocked(rw) ? C'255,140,60' : clrKhaki));
        }
      if(g_remKey!="")
        {
         PSetTextN("REM",3,"! "+g_remText);
         PTip("RP_T_REM1",g_remText);
        }
      double fl=Floating();
      PSetText("RP_T_BAL","Balance "+Mn(g_balance)+"   Floating "+Mn(fl));
      if(ObjectFind(0,"RP_T_BAL")>=0)
         ObjectSetInteger(0,"RP_T_BAL",OBJPROP_COLOR,(fl>0.0 ? clrLimeGreen : (fl<0.0 ? clrTomato : clrWhite)));
      PSetText("RP_T_EQ","Equity "+Mn(g_balance+fl)+"   Open "+IntegerToString(ArraySize(g_pos))+"   Spread "+DoubleToString((g_ask-g_bid)/SymPoint(),0));
     }
   if(g_page==2)
      PSetText("RP_T_TZ2","Now: "+ActiveWindows(false)+" / "+ActiveWindows(true));
   if(g_page==3 && g_planTab==1 && g_pkG<0)
     {
      for(int m=0; m<RP_NMODEL; m++)
        {
         string nm="RP_T_PRR"+IntegerToString(m+1);
         color rc=clrSilver;
         PSetText(nm,PlanRRTextM(m,rc));
         if(ObjectFind(0,nm)>=0)
            ObjectSetInteger(0,nm,OBJPROP_COLOR,rc);
        }
     }
   if(g_page==4)
     {
      int ri=ReviewSelIdx();
      if(ri>=0)
        {
         PSetText("RP_T_RVA",ReviewAutoText(ri));
         PSetText("RP_T_RVB",ReviewBetterText(ri));
         PSetText("RP_T_RVT",ReviewTitle(ri));
         if(!g_closed[ri].xrUser)
            PSetText("RP_T_XRL","= +"+D2(ReviewAutoR(g_closed[ri]))+"R (measured)");
        }
     }
   ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| v1.6: layout self-check. Measures every panel object and reports  |
//| overlaps and anything past the panel's right edge (Experts log).  |
//+------------------------------------------------------------------+
int PanelSelfCheck()
  {
   if(g_collapsed)
      return 0;
   string nm[];
   int x1[],y1[],x2[],y2[];
   int n=0;
   int total=ObjectsTotal(0,0,-1);
   for(int i=0; i<total; i++)
     {
      string o=ObjectName(0,i,0,-1);
      bool isB=(StringFind(o,"RP_B_")==0),isE=(StringFind(o,"RP_E_")==0),isT=(StringFind(o,"RP_T_")==0);
      if(!isB && !isE && !isT)
         continue;
      int x=(int)ObjectGetInteger(0,o,OBJPROP_XDISTANCE);
      int y=(int)ObjectGetInteger(0,o,OBJPROP_YDISTANCE);
      int w=0,h=0;
      if(isT)
        {
         string t=ObjectGetString(0,o,OBJPROP_TEXT);
         if(t=="")
            continue;
         TextMeasure(ObjectGetString(0,o,OBJPROP_FONT),(int)ObjectGetInteger(0,o,OBJPROP_FONTSIZE),t,w,h);
        }
      else
        {
         w=(int)ObjectGetInteger(0,o,OBJPROP_XSIZE);
         h=(int)ObjectGetInteger(0,o,OBJPROP_YSIZE);
        }
      ArrayResize(nm,n+1);
      ArrayResize(x1,n+1);
      ArrayResize(y1,n+1);
      ArrayResize(x2,n+1);
      ArrayResize(y2,n+1);
      nm[n]=o;
      x1[n]=x;
      y1[n]=y;
      x2[n]=x+w;
      y2[n]=y+h;
      n++;
     }
   int bad=0;
   int right=PNL_X+SCX(PNL_W)+SCX(4);
   for(int i=0; i<n; i++)
     {
      if(x2[i]>right)
        {
         bad++;
         if(bad<=10)
            Print("[Replay] layout: ",nm[i]," passes the panel edge by ",x2[i]-right," px");
        }
      for(int j=i+1; j<n; j++)
        {
         //--- labels may touch the row above/below by 1-2 px (font leading): ignore tiny overlaps
         int ox=MathMin(x2[i],x2[j])-MathMax(x1[i],x1[j]);
         int oy=MathMin(y2[i],y2[j])-MathMax(y1[i],y1[j]);
         if(ox>1 && oy>3)
           {
            bad++;
            if(bad<=10)
               Print("[Replay] layout: ",nm[i]," overlaps ",nm[j]," (",ox,"x",oy," px)");
           }
        }
     }
   if(bad>0)
      Print("[Replay] layout check: ",bad," problem(s) at scale ",DoubleToString(g_scaleEff,2)," width x",DoubleToString(g_wscale,2));
   return bad;
  }


bool InPanel(int x,int y)
  {
   int w=(g_collapsed ? SCX(110) : SCX(PNL_W+8));
   int h=(g_collapsed ? SC(ROW_H) : SC(g_panelH+8));
   return (x>=PNL_X-SCX(4) && x<=PNL_X-SCX(4)+w && y>=PNL_Y-SC(4) && y<=PNL_Y-SC(4)+h);
  }

//--- NY "HH:MM" -> next server time (msc) after sim, skipping weekends
long NextNYTimeMsc(string hhmm)
  {
   string p[];
   if(StringSplit(hhmm,':',p)!=2)
      return 0;
   int m=(int)StringToInteger(p[0])*60+(int)StringToInteger(p[1]);
   datetime ny=TzServerToNY(g_tz,SimTime());
   long day=(long)ny-((long)ny%86400);
   long cand=day+(long)m*60;
   if(cand<=(long)ny)
      cand+=86400;
   for(int i=0; i<4; i++)
     {
      MqlDateTime dt;
      TimeToStruct((datetime)cand,dt);
      if(dt.day_of_week==0 || dt.day_of_week==6)
         cand+=86400;
      else
         break;
     }
   return (long)TzNYToServer(g_tz,(datetime)cand)*1000;
  }

void JumpTo(datetime t)
  {
   if(t<=0)
     {
      SetErr("Invalid time. Use yyyy.mm.dd hh:mm");
      return;
     }
   if((long)t*1000>g_simMsc)
     {
      if(t>=TimeCurrent())
        {
         SetErr("Go-to time "+TStr(t)+" is in the future (server now "+TStr(TimeCurrent())+")");
         return;
        }
      StartFF((long)t*1000);
      SetMsg("Fast-forwarding to "+TStr(t)+" (NY "+TimeToString(TzServerToNY(g_tz,t),TIME_MINUTES)+") ...");
      return;
     }
   if(CountOpen()>0)
     {
      SetErr("Close all trades/orders before jumping back in time");
      return;
     }
   StartAtTime(t);
  }

void SwitchSymbol(string base)
  {
   g_ictEpoch++;
   if(BaseOf(g_src)==base)
      return;
   if(CountOpen()>0)
     {
      SetMsg("Close all trades/orders before switching symbol");
      return;
     }
   string src=ResolveSource(base);
   if(src=="")
     {
      SetMsg(base+" not found at this broker");
      return;
     }
   string rp;
   if(!EnsureCustom(src,rp))
      return;
   long sim=g_simMsc;
   string oldSrc=g_src,oldSym=g_sym;
   g_src=src;
   g_sym=rp;
   if(!ReplayReset((datetime)(sim/1000)))
     {
      g_src=oldSrc;
      g_sym=oldSym;
      return;
     }
   SaveAll();
   ChartSetSymbolPeriod(0,rp,(ENUM_TIMEFRAMES)_Period);
  }

void CycleSel(int d)
  {
   int n=ArraySize(g_pos);
   if(n==0)
     {
      g_selId=0;
      return;
     }
   int i=FindPos(g_selId);
   i=(i<0 ? 0 : (i+d+n)%n);
   g_selId=g_pos[i].id;
   TradeLinesRedraw();
  }

//--- v1.6: step a tag value through  -1 (not set) -> lo .. hi -> -1
void TagStep(int &v,int lo,int hi,int dir)
  {
   if(v<lo || v>hi)
      v=(dir>0 ? lo : hi);
   else
     {
      v+=dir;
      if(v<lo || v>hi)
         v=-1;
     }
  }

//--- button dispatcher. returns true if the panel layout must be rebuilt
bool HandleButton(string name)
  {
   ObjectSetInteger(0,name,OBJPROP_STATE,false);
   string id=StringSubstr(name,5);
   PanelReadEdits();
   bool rebuild=false;
   if(StringFind(id,"PAGE")==0)
     {
      g_page=(int)StringToInteger(StringSubstr(id,4));
      g_pkG=-1;
      rebuild=true;
     }
   else if(id=="COLL")
     {
      g_collapsed=!g_collapsed;
      rebuild=true;
     }
   else if(id=="WDN" || id=="WUP")
     {
      g_wscale+=(id=="WUP" ? 0.05 : -0.05);
      g_wscale=MathMax(0.8,MathMin(2.0,g_wscale));
      SetMsg("Panel width x"+DoubleToString(g_wscale,2));
      rebuild=true;
     }
   else if(id=="SCDN" || id=="SCUP")
     {
      g_scale+=(id=="SCUP" ? 0.25 : -0.25);
      if(g_scale<0.75)
         g_scale=0.75;
      if(g_scale>3.0)
         g_scale=3.0;
      SetMsg("Panel scale "+DoubleToString(g_scale,2));
      rebuild=true;
     }
   else if(StringFind(id,"SYM")==0)
     {
      string bases[3]= {"EURUSD","GBPUSD","XAUUSD"};
      int k=(int)StringToInteger(StringSubstr(id,3));
      if(k>=0 && k<3)
         SwitchSymbol(bases[k]);
      rebuild=true;
     }
   else if(id=="TFCH")
     {
      ChartOpen(g_sym,PERIOD_M15);
      ChartOpen(g_sym,PERIOD_H1);
      ChartOpen(g_sym,PERIOD_H4);
      g_overlayDirty=true;
      TradeLinesRedraw();
      SetMsg("Opened M15/H1/H4 charts (Window > Tile to arrange)");
     }
   else if(id=="START")
     {
      //--- executed ~200 ms later from the timer, after MT5 has committed the edit text
      g_deferStartMs=GetTickCount64()+200;
      SetMsg("Starting...");
     }
   else if(id=="RSTACC")
     {
      ulong nowMs=GetTickCount64();
      if(g_resetArmMs>0 && nowMs<=g_resetArmMs)
        {
         //--- second press within the time window: do it
         g_resetArmMs=0;
         AccountReset("panel button");
        }
      else
        {
         g_resetArmMs=nowMs+4000;
         SetErr("Reset account to "+Mn(g_resetBal)+"? "+IntegerToString(CountOpen())+" trades will be removed. Press again within 4 s");
        }
      rebuild=true;
     }
   else if(id=="RSTONR")
     {
      g_resetOnRestart=!g_resetOnRestart;
      SetMsg(g_resetOnRestart ? "Restart here / Click chart will ALSO reset the account" : "Restart keeps the account");
      rebuild=true;
     }
   else if(id=="PICK")
     {
      if(g_pickMode)
        {
         ReplayReset((datetime)(g_pickPrevMsc/1000));
         g_overlayDirty=true;
        }
      else
         if(CountOpen()>0 && !g_resetOnRestart)
            SetMsg("Close all trades/orders before picking a new start (or turn on Reset on restart)");
         else
            PickBegin();
      rebuild=true;
     }
   else if(id=="JWEEK")
      JumpTo(SimTime()-7*86400);
   else if(id=="JDAY")
      JumpTo(SimTime()-86400);
   else if(id=="FDAY")
      StartFF(g_simMsc+86400000);
   else if(id=="FLON")
      StartFF(NextNYTimeMsc(InpLondonOpenNY));
   else if(id=="FNY")
      StartFF(NextNYTimeMsc(InpNYOpenNY));
   else if(id=="PLAY")
     {
      if(!g_pickMode)
        {
         g_ff=false;
         g_playing=!g_playing;
         g_lastTimerMs=GetTickCount64();
        }
     }
   else if(id=="SPDN")
      g_speedIdx=(int)MathMax(0,g_speedIdx-1);
   else if(id=="SPUP")
      g_speedIdx=(int)MathMin(11,g_speedIdx+1);
   else if(id=="STEP")
      StartFF(NextBarMsc(g_stepTfs[g_stepTfIdx]));
   else if(id=="STEPTF")
     {
      g_stepTfIdx=(g_stepTfIdx+1)%6;
      PSetText(name,TfName(g_stepTfs[g_stepTfIdx]));
     }
   else if(id=="GO")
     {
      g_deferGoMs=GetTickCount64()+200;
      SetMsg("Going...");
     }
   else if(id=="TNOW")
     {
      //--- put the current replay time into both boxes as a correctly formatted starting point
      g_startStr=TStr(SimTime());
      g_ffStr=TStr(SimTime()+3600);
      SetMsg("Boxes filled with the replay time - edit them, then press Restart here / Go");
      rebuild=true;
     }
   else if(id=="MODE")
     {
      g_manualMode=!g_manualMode;
      rebuild=true;
     }
   else if(id=="SLATR")
     {
      g_slAtr=!g_slAtr;
      rebuild=true;
     }
   else if(id=="PEND")
     {
      PlanSetPending(!g_pendMode);
      rebuild=true;
     }
   else if(id=="BUY")
     {
      MarketOrder(1);
      rebuild=true;
     }
   else if(id=="SELL")
     {
      MarketOrder(-1);
      rebuild=true;
     }
   else if(id=="CONFIRM")
     {
      PlanConfirm();
      rebuild=true;
     }
   else if(id=="CANCEL")
     {
      PlanStop();
      SetMsg("Plan cancelled");
      rebuild=true;
     }
   else if(id=="SELP")
      CycleSel(-1);
   else if(id=="SELN")
      CycleSel(1);
   else if(id=="P25")
      ClosePct(25);
   else if(id=="P50")
      ClosePct(50);
   else if(id=="PCUST")
      ClosePct(g_customPct);
   else if(id=="ADDST")
      AddMissingSLTP();
   else if(id=="BE")
      BreakEven();
   else if(id=="CLOSE")
     {
      int i=FindPos(g_selId);
      if(i>=0)
         CloseWhole(i,"manual");
      else
         SetMsg("No position selected");
     }
   else if(id=="CLALL")
      CloseAll();
   //--- arrays page
   else if(id=="AALLON" || id=="AALLOFF")
     {
      bool on=(id=="AALLON");
      for(int k=0; k<ICT_KINDS; k++)
         for(int t=0; t<ICT_NTF; t++)
            g_vis[k][t]=(on && IctCellValid(k,t));
      if(on)
         g_drawArrays=true;
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(id=="ADRAW")
     {
      g_drawArrays=!g_drawArrays;
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(StringFind(id,"AROW")==0)
     {
      int k=(int)StringToInteger(StringSubstr(id,4));
      if(k<0 || k>=ICT_KINDS)
         return false;
      //--- v1.6: the row header never turns all TFs on; it only clears its row
      if(AnyVisRow(k))
        {
         for(int t=0; t<ICT_NTF; t++)
            g_vis[k][t]=false;
         SetMsg(IctKindName(k)+": all timeframes OFF");
        }
      else
         SetMsg(IctKindName(k)+": click the TF cells to turn single timeframes on");
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(StringFind(id,"ACOL")==0)
     {
      int t=(int)StringToInteger(StringSubstr(id,4));
      if(t<0 || t>=ICT_NTF)
         return false;
      //--- v1.6: the column header never turns all types on; it only clears its column
      if(AnyVisCol(t))
        {
         for(int k=0; k<ICT_KINDS; k++)
            g_vis[k][t]=false;
         SetMsg(IctTfName(t)+": all types OFF");
        }
      else
         SetMsg(IctTfName(t)+": click the cells to turn single types on");
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(StringFind(id,"ACELL")==0)
     {
      string parts[];
      if(StringSplit(StringSubstr(id,5),'_',parts)==2)
        {
         int k=(int)StringToInteger(parts[0]);
         int t=(int)StringToInteger(parts[1]);
         if(k>=0 && k<ICT_KINDS && t>=0 && t<ICT_NTF && IctCellValid(k,t))
           {
            g_vis[k][t]=!g_vis[k][t];
            if(g_vis[k][t])
               g_drawArrays=true;
           }
        }
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(id=="AMAXD" || id=="AMAXU")
     {
      g_maxPer+=(id=="AMAXU" ? 1 : -1);
      if(g_maxPer<1)
         g_maxPer=1;
      if(g_maxPer>20)
         g_maxPer=20;
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(id=="AMIT")
     {
      g_showOld=!g_showOld;
      g_overlayDirty=true;
      rebuild=true;
     }
   //--- sessions page: NY windows and TF mini candles
   else if(StringFind(id,"NYW")==0)
     {
      int w=(int)StringToInteger(StringSubstr(id,3));
      if(w>=0 && w<2)
         g_nyWinOn[w]=!g_nyWinOn[w];
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(id=="MINIH" || id=="MINIL")
     {
      if(id=="MINIH")
         g_miniHi=!g_miniHi;
      else
         g_miniLo=!g_miniLo;
      MiniApplyShift();
      MiniStep(true);
      rebuild=true;
     }
   else if(id=="SALLON" || id=="SALLOFF")
     {
      for(int i=0; i<RP_NSESS; i++)
         g_sessOn[i]=(id=="SALLON");
      g_overlayDirty=true;
      rebuild=true;
     }
   else if(StringFind(id,"SESS")==0)
     {
      int i=(int)StringToInteger(StringSubstr(id,4));
      if(i>=0 && i<RP_NSESS)
         g_sessOn[i]=!g_sessOn[i];
      g_overlayDirty=true;
      rebuild=true;
     }
   //--- v1.9 MAIN: the three entry models, AutoRun and "CP here"
   else if(id=="MN" || id=="MA" || id=="MV")
     {
      int m=(id=="MN" ? RP_M_NORMAL : (id=="MA" ? RP_M_AGGR : RP_M_VAGGR));
      PlanToggleModel(m);
      SetMsg(ModelName(m)+" model "+(g_modelOn[m] ? "ON" : "off")+(g_planActive ? "" : " (press BUY/SELL to plan)"));
      rebuild=true;
     }
   else if(id=="AUTORUN")
     {
      g_autoRun=!g_autoRun;
      SetMsg(g_autoRun ? "AutoRun ON: clear-cut rules run automatically (message starts with Auto:)"
                       : "AutoRun off: every rule becomes a reminder with a Run button");
      rebuild=true;
     }
   else if(id=="CPHERE")
     {
      RuCPHere();
      rebuild=true;
     }
   else if(id=="RSP" || id=="RSN" || id=="RSR")
     {
      string l[];
      int n=RsList(l);
      if(n>0)
        {
         if(id=="RSP")
            g_rsIdx=(g_rsIdx<=0 ? n-1 : g_rsIdx-1);
         else
            g_rsIdx=(g_rsIdx+1>=n ? 0 : g_rsIdx+1);
        }
      rebuild=true;
     }
   else if(id=="RSOK")
     {
      RsSave();
      rebuild=true;
     }
   else if(id=="RSX")
     {
      SetMsg("Reason skipped");
      RsEnd();
      rebuild=true;
     }
   //--- v1.7 PLAN page
   else if(StringFind(id,"PT")==0 && StringLen(id)==3)
     {
      g_planTab=(int)StringToInteger(StringSubstr(id,2));
      if(g_planTab<0 || g_planTab>3)
         g_planTab=0;
      g_pkG=-1;
      for(int q=0; q<PG_N; q++)
         g_pgPage[q]=0;
      rebuild=true;
     }
   else if(StringFind(id,"GC")==0 && StringLen(id)==3)
     {
      int g=(int)StringToInteger(StringSubstr(id,2));
      if(g>=0 && g<PG_N)
        {
         PlanClearGroup(g);
         SetMsg("Group "+PlanGroupWord(g)+": every item switched OFF (nothing deleted)");
         PlanApplyToSelected();
        }
      rebuild=true;
     }
   else if(StringFind(id,"GD")==0 && StringLen(id)==3)
     {
      int g=(int)StringToInteger(StringSubstr(id,2));
      if(g>=0 && g<PG_N)
        {
         PlanDefaults(g);
         g_pgPage[g]=0;
         SetMsg("Group "+PlanGroupWord(g)+": defaults restored");
         PlanApplyToSelected();
        }
      rebuild=true;
     }
   else if(StringFind(id,"GP")==0 && StringLen(id)==4)
     {
      int g=(int)StringToInteger(StringSubstr(id,2,1));
      int d=(StringSubstr(id,3,1)=="N" ? 1 : -1);
      if(g>=0 && g<PG_N)
        {
         g_pgPage[g]+=d;
         if(g_pgPage[g]<0)
            g_pgPage[g]=0;
        }
      rebuild=true;
     }
   else if(StringFind(id,"PADD")==0)
     {
      int g=(int)StringToInteger(StringSubstr(id,4));
      if(g>=0 && g<PG_N)
        {
         int s2=PlanAdd(g);
         if(s2>=0)
           {
            SetMsg("New "+PlanGroupWord(g)+" added (ON, group defaults) - click a field to change it");
            PlanApplyToSelected();
           }
         else
            SetErr("The group is full ("+IntegerToString(PlanMaxSlots(g))+" items)");
        }
      rebuild=true;
     }
   else if(StringFind(id,"PS")==0)
     {
      string parts[];
      if(StringSplit(StringSubstr(id,2),'_',parts)==3)
        {
         int g=(int)StringToInteger(parts[0]);
         int sl=(int)StringToInteger(parts[1]);
         int f=(int)StringToInteger(parts[2]);
         if(g>=0 && g<PG_N && sl>=0 && sl<PlanMaxSlots(g))
           {
            int i=PIdx(g,sl);
            if(f==8)
              {
               //--- spec 9.1.4 / 9.1.8: the item stays, it is only switched ON/OFF
               if(g_ps[i].a>=0)
                 {
                  g_ps[i].en=(g_ps[i].en!=0 ? 0 : 1);
                  SetMsg(PlanGroupWord(g)+" "+(PlanSlotOn(g,sl) ? "ON" : "OFF"));
                  PlanApplyToSelected();
                 }
              }
            else if(f==6)
              {
               PlanSlotUp(g,sl);
               PlanApplyToSelected();
              }
            else if(f==7)
              {
               if(g_ps[i].a>=0 && g_ps[i].en!=0)
                 {
                  g_ps[i].en=0;         // x switches the item OFF, it is not deleted
                  SetMsg(PlanGroupWord(g)+" switched OFF");
                  PlanApplyToSelected();
                 }
               else
                  PlanSlotDel(g,sl);
              }
            else if(f==PF_P)
              {
               PlanCycle(g,sl,f);
               PlanApplyToSelected();
              }
            else if(g==PG_PART && f==PF_B)
              {
               g_pkG=g;
               g_pkS=sl;
               g_pkF=f;
               g_pkPage=0;
              }
            else if(f>=PF_A && f<=PF_D)
              {
               string opts[];
               int n=PlanList(g,f,PlanGetField(g,sl,PF_A),opts);
               if(n>0 && n<=2)
                 {
                  PlanCycle(g,sl,f);
                  PlanApplyToSelected();
                 }
               else if(n>2)
                 {
                  g_pkG=g;
                  g_pkS=sl;
                  g_pkF=f;
                  g_pkPage=0;
                 }
              }
           }
        }
      rebuild=true;
     }
   else if(id=="PKX")
     {
      g_pkG=-1;
      rebuild=true;
     }
   else if(id=="PKNONE")
     {
      if(g_pkG>=0 && g_pkS>=0 && g_pkS<PlanMaxSlots(g_pkG))
        {
         if(g_pkF==PF_A)
            PlanSlotDel(g_pkG,g_pkS);
         else
            PlanSetField(g_pkG,g_pkS,g_pkF,-1);
         PlanApplyToSelected();
        }
      g_pkG=-1;
      rebuild=true;
     }
   else if(id=="PKPP" || id=="PKPN")
     {
      g_pkPage+=(id=="PKPN" ? 1 : -1);
      if(g_pkPage<0)
         g_pkPage=0;
      rebuild=true;
     }
   else if(StringFind(id,"PK")==0)
     {
      int k=(int)StringToInteger(StringSubstr(id,2));
      if(g_pkG>=0 && g_pkS>=0 && g_pkS<PlanMaxSlots(g_pkG))
        {
         if(g_pkG==PG_PART && g_pkF==PF_B)
           {
            //--- multi-select: OB + FVG + OldHL in one slot (spec 9.8); the picker stays open
            int mask=PlanGetField(g_pkG,g_pkS,PF_B);
            if(mask<0)
               mask=0;
            if(k>=0 && k<RP_NARR)
               mask=(mask ^ (1<<k));
            PlanSetField(g_pkG,g_pkS,PF_B,mask);
            PlanApplyToSelected();
           }
         else
           {
            string opts[];
            int n=PlanList(g_pkG,g_pkF,PlanGetField(g_pkG,g_pkS,PF_A),opts);
            if(k>=0 && k<n)
              {
               PlanSetField(g_pkG,g_pkS,g_pkF,k+PlanListOffset(g_pkG,g_pkF));
               PlanApplyToSelected();
              }
            g_pkG=-1;
           }
        }
      else
         g_pkG=-1;
      rebuild=true;
     }
   else if(id=="PCLRALL")
     {
      PlanClearAll();
      SetMsg("Plan cleared");
      PlanApplyToSelected();
      rebuild=true;
     }
   else if(StringFind(id,"TG")==0 && StringLen(id)>=4)
     {
      //--- bias direction + bias TF (the only rows left from the v1.6 TAGS page)
      string key=StringSubstr(id,2,2);
      string sfx=StringSubstr(id,4);
      int dir=(sfx=="P" ? -1 : 1);
      if(key=="BD")
        {
         TagStep(g_bDir,0,1,dir);
         PlanApplyToSelected();
        }
      else if(key=="BT")
        {
         TagStep(g_bTf,ICT_TF_H1,ICT_TF_MN,dir);
         PlanApplyToSelected();
        }
      else if(key=="BP")
        {
         TagStep(g_bProb,0,2,dir);
         PlanApplyToSelected();
        }
      rebuild=true;
     }
   //--- v1.7 REVIEW page
   else if(id=="RVP" || id=="RVN")
     {
      int n=ArraySize(g_closed);
      int i=ReviewSelIdx();
      if(n>0)
        {
         i+=(id=="RVN" ? 1 : -1);
         if(i<0)
            i=0;
         if(i>=n)
            i=n-1;
         g_revSel=(i==n-1 ? -1 : i);
         g_revPage=0;
        }
      rebuild=true;
     }
   else if(id=="RVIP" || id=="RVIN")
     {
      g_revPage+=(id=="RVIN" ? 1 : -1);
      if(g_revPage<0)
         g_revPage=0;
      rebuild=true;
     }
   else if(StringFind(id,"RVO")==0)
     {
      int i=ReviewSelIdx();
      int k=(int)StringToInteger(StringSubstr(id,3));
      if(i>=0)
        {
         int o=ReviewOutcome(g_closed[i],k);
         o=(o>=3 ? -1 : o+1);
         ReviewSetOutcome(i,k,o);
         ClosedSave();
         ReviewWriteCsv();
        }
      rebuild=true;
     }
   else if(id=="RVALL")
     {
      int i=ReviewSelIdx();
      if(i>=0)
        {
         int ov=ReviewOutcome(g_closed[i],0);
         if(ov<0)
            SetErr("Set the Overall outcome first");
         else
           {
            int n=ReviewItemCount(g_closed[i]);
            for(int k=1; k<n; k++)
               if(ReviewOutcome(g_closed[i],k)<0)
                  ReviewSetOutcome(i,k,ov);
            ClosedSave();
            ReviewWriteCsv();
           }
        }
      rebuild=true;
     }
   else if(id=="XRA")
     {
      ReviewSetXR("auto");
      rebuild=true;
     }
   else if(id=="RVOK")
     {
      ReviewConfirm();
      rebuild=true;
     }
   else if(id=="SETUP")
     {
      int ns=ArraySize(g_setupList);
      if(ns>0)
         g_setupIdx=(g_setupIdx+1)%ns;
      rebuild=true;
     }
   else if(id=="TAGSEL")
     {
      g_applyPlan=!g_applyPlan;
      SetMsg(g_applyPlan ? "Apply plan to selected: ON - every PLAN change is copied to the selected trade"
                         : "Apply plan to selected: off");
      PlanApplyToSelected();
     }
   else if(id=="SELFT")
     {
      rebuild=true;
      int f=RpSelfTest();
      if(f==0)
         SetMsg("Self-test passed ("+IntegerToString(g_stPass)+" checks) - see the Experts log");
      else
         SetErr("Self-test: "+IntegerToString(f)+" of "+IntegerToString(g_stPass+g_stFail)+" checks FAILED - see the Experts log");
     }
   else if(id=="SHARP")
     {
      g_sharpPick=!g_sharpPick;
      SetMsg(g_sharpPick ? "Sharp candle: click the candle on the chart now"
                         : "Sharp candle: cancelled");
     }
   else if(id=="NCHART")
     {
      g_newsOnChart=!g_newsOnChart;
      g_overlayDirty=true;
      SetMsg(g_newsOnChart ? "Red news on the chart: ON" : "Red news on the chart: off");
     }
   //--- v1.9 reminder buttons
   else if(id=="RMRUN1")
     {
      RuRemRun(1);
      rebuild=true;
     }
   else if(id=="RMRUN2")
     {
      RuRemRun(2);
      rebuild=true;
     }
   else if(id=="RMSKIP")
     {
      RuRemRun(0);
      rebuild=true;
     }
   //--- v1.7: a partial close / SL move just opened the reason strip
   if(g_rsNew)
     {
      g_rsNew=false;
      rebuild=true;
     }
   SaveState();
   return rebuild;
  }
//+------------------------------------------------------------------+
