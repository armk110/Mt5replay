MT5 Replay Trading Simulator v1.9
A market replay and practice-trading tool for MetaTrader 5. It is one Expert Advisor (EA) that runs on a custom symbol (for example `EURUSD.rp`). It does not use the Strategy Tester, so every timeframe chart of the replay symbol updates live, and you can click, drag lines and use the panel as you would in normal trading.
Symbols, in priority order: EURUSD, GBPUSD, XAUUSD. Broker suffixes such as `EURUSDm`, `EURUSD.r` or `XAUUSD-ECN` are detected automatically.
---
0. v1.9 - what changed (the short list)
Three entry models instead of two scenarios. Normal / AGGR / V-AGGR, each with its own Entry, SL and TP line and its own button on MAIN (`Normal: ON/off`, `AGGR: ON/off`, `V-AGGR: ON/off`). Default: AGGR ON, the other two off. CONFIRM opens one real trade for every model that is ON, and every one of them gets the full Risk% (the risk is never split). The two fixed stop distance factors stay: AGGR = `InpAggrFactor` (0.5), V-AGGR = `InpVAggrFactor` (0.25) x the Normal distance; all lines are draggable (a dragged line is "manual").
All three models are written to the journal for every trade, including the ones that were NOT traded (spec 6.2.1): normal_*, aggr_*, vaggr_* blocks with entry, SL, TP, result, exit price, R of that model's own stop and a traded flag. The models that were not traded never touch the balance.
The v1.7 "CON" scenario and "AGR/CON/BOTH" are gone: CON is not a profile any more. Profiles are Normal / AGGR / V-AGGR (AGR is the old name of AGGR; CON was removed by the specification).
The old name AGR is now AGGR everywhere.
Bias probability: PLAN > BIAS has a probability (High / Med / Low) next to Bull / Bear. The trade management reads it (case 1, case 2 and the Covering Candle).
PLAN v1.9 defaults (all ON in an empty plan, spec 9.3-9.9):
  Bias reasons = the six reasons: HTF Reaction Array (Daily), Sharp Candle (H1), Last Leg PDA / Internal Liquidity (H1), 3 Drives / 2 Drives (H1), TM in Bias Direction (H1), Path Clearance (H1), all Medium. Weekly/Monthly Structure is gone; Cover 75% is a detail of Sharp Candle.
  Reaction arrays = OB, FVG, OldHL, PD/EQ, RejBlk, EQH/EQL, PropBlk (H1, Medium); TF range M15–MN (spec 2.1).
  Confirmations = four independent MSS rows: M5 ON, M15 ON, M30 OFF, H1 OFF, all AGGR / Medium. New confirmation types start at AGGR / H1 / Medium.
  Targets = OB, FVG, OldHL, PD/EQ, RejBlk, PDH/PDL, EQH/EQL (H1, Medium, Firm, In NY window).
  Stops = Lower-TF stop (H1, Medium, Beyond liquidity); the group holds 3 items.
  Planned partial = At target array with the target arrays multi-selected, H1, Medium, 50%, R = 2.
  Setup = Liquidity Sweep. Apply plan to selected = ON (now a real toggle).
Every group holds up to 16 items (Stops 3) and is paged by 6 rows. Each group has Defaults (restore) and Clear (switch every item OFF). The number button of a row and "x" switch that item OFF: it stays in the list (spec 9.1.4 / 9.1.8). "+ add" adds an item that starts ON with the group defaults and leaves the other items as they are. "First touch" is gone.
Sharp Candle recorder (spec 3.2): PLAN > BIAS > "Sharp candle: click chart", then click the candle. The EA records TF, time and OHLC, the coverage % of the next up to 5 candles of the same TF, whether a close crossed the open of the sharp candle (same TF or 1-2 lower), the origin swing / block it left, the three Cover 75% states (Cover>75% + close beyond open / Cover>75% no close beyond / Cover<75%) and the sharp-candle entry option when no close crossed. It is stored in the Sharp Candle reason and in the journal.
Automatic execution (`InpAutoRun`, ON by default) with a panel toggle: 14:00 NY first-target close, window end with R>=1 -> 50%, Friday 15:30 NY close, AGGR 2R / 1R 50%, old trade at R:R = 3, and the Covering Candle (50% + breakeven). Every automatic action writes a message that starts with `Auto: ...`. The rules that need judgement stay reminders with Run buttons (window end R<1 -> 50% / 25%, bias non-High with a High next target -> 50%, next-day bias, CP near the target).
Covering Candle (spec 7.3) is implemented: bias not High, next target not High, R >= 2, the entry array touched (or not needed when price is nearer to the target than to the entry), then the first M5 candle that closes at/through the previous candle's open against the trade; the rule fires on a hunt of that candle or on a same-direction candle (not a doji, body >= its largest wick) and closes 50% + moves the stop to breakeven.
"CP here" button on MAIN (spec 7.4): the user says a small CP formed near the target; the suggestion follows the next target probability (High -> keep + BE, Med/Low -> close 50%).
London / New York: the two trading windows are named London (01:30-05:30 NY) and New York (07:00-12:00 NY) on the panel, the chart and the journal (`session` column) and in the stop counter.
Red news on the chart (spec 1.6): a red vertical line at the news and dotted lines 30 minutes before and after (`InpNewsChartMinutes`), with an independent switch on the SESSIONS page (`Red news on chart: ON/off`, default ON via `InpNewsOnChart`). It is independent of the news list of the windows.
REVIEW (spec 10): every item gets a default outcome when the trade closes (3+ planned targets and partials together -> AS PLANNED, spec 10.2; the default stop -> FAILED if the trade closed by its SL, else AS PLANNED; fewer than 3 planned targets/partials -> PART>FAIL+REV; a fully failed trade is never a reversal), a Confirm button (after it the items are not entered again), the better entry point (worst price after the entry, its time, the R it would have given with the same SL/TP and the nearest array) and the comparison of the three models. review.csv carries all of it.
---
1. Files
File	Purpose
`MT5Replay.mq5`	Main EA: inputs, OnInit/OnTimer/OnChartEvent
`RP_Common.mqh`	Shared types, globals and helpers
`RP_Feed.mqh`	Custom symbol creation, history loading, tick feed (real or synthetic ticks)
`RP_Trade.mqh`	Simulated trading engine, trade lines, plan/risk calculator
`RP_Analysis.mqh`	Replay-safe multi-timeframe rates and the market snapshot written at entry
`RP_ICT.mqh`	Reusable ICT PD-array detection (no replay dependencies)
`RP_Sessions.mqh`	Reusable NY-time sessions/killzones and DST/time zone conversion
`RP_Draw.mqh`	On-chart drawing of arrays and sessions
`RP_Extras.mqh`	Higher/lower TF mini candles and the current-day NY windows (v1.2)
`RP_Plan.mqh`	v1.7: the trade plan (prioritized items, option lists, journal text)
`RP_Rules.mqh`	v1.8: stops per NY window, aggressive / very aggressive stop scenarios, reminders, news list
`RP_Review.mqh`	v1.7: post-trade review, after-close R tracking, `review.csv`
`RP_Journal.mqh`	`journal.csv` and `events.csv`
`RP_State.mqh`	Saves and restores the account, positions and settings
`RP_Panel.mqh`	Control panel (MAIN / ARRAYS / SESSIONS / PLAN / REVIEW pages)
`RP_ICT.mqh` and `RP_Sessions.mqh` work on their own. A future live EA can `#include` them and call `IctDetectAll()` on its own `CopyRates()` data, or `SessActiveNames()`, and get exactly the same logic.
2. Install and compile
In MT5 open File > Open Data Folder.
Copy the whole `MT5Replay` folder into `MQL5\Experts\`, so you have `MQL5\Experts\MT5Replay\MT5Replay.mq5` and all the `.mqh` files next to it.
Open `MT5Replay.mq5` in MetaEditor and press F7 (Compile).
In MT5, go to Tools > Options > Charts and set Max bars in chart to Unlimited or a large number. Loading M1 history is limited by this setting.
Make sure the source symbol's history is available: open an M1 chart of EURUSD (and GBPUSD/XAUUSD) once and scroll back to the period you want to replay.
3. Start
Open a normal chart of EURUSD (or GBPUSD/XAUUSD) on any timeframe, for example M5.
Drag the MT5Replay EA onto it and set the inputs (initial balance, risk %, and so on). Algo Trading does not need to be enabled, because no real orders are ever sent.
The EA creates `EURUSD.rp` (copying digits, contract size, tick size and other specs from the real symbol), loads `InpHistoryDays` of M1 history up to the start time plus `InpHistoryYearsHTF` (6) years of older higher-TF history (see Long history on D1/W1/MN below), and switches the chart to the replay symbol. The panel then appears at the top left.
To watch several timeframes, press Open M15/H1/H4, or open more charts of `EURUSD.rp` yourself and use Window > Tile. All of them move together with the replay, and trade lines are mirrored on them.
> Run only **one** copy of the EA. The other charts are plain charts of the `.rp` symbol.
4. Panel guide
Size, layout and colours
The panel is drawn at double size by default (`InpPanelScale = 2.0`). Use A- / A+ in the header to change the size by 0.25 steps (0.75–3.0). If the panel does not fit the chart window, it shrinks automatically. _ collapses it to a small "REPLAY [+]" button.
Width is set separately: `InpPanelWidthScale = 1.25` (25% wider than v1.1). W- / W+ in the header change only the width, in 5% steps (0.80–2.00). Fonts and heights stay the same.
A-/A+ and W-/W+ values are saved and kept across restarts. Changing the matching input resets them to the input value.
Layout: a header bar (title, A-, A+, _), then the page tabs. The active tab is teal and marked `> NAME <`.
Button colours by group:
Group	Colour
Play / Pause / speed / step / fast-forward	Blue (light blue while playing)
Jumps back	Purple
Jumps forward / start	Teal
BUY	Green
SELL	Red
MARKET/PENDING mode (pending)	Amber
Partial close / Close	Orange
CLOSE ALL	Dark red
Every colour is an input in the Panel theme group. Text automatically switches between black and white for contrast.
Long history on D1/W1/MN (v1.4)
A custom symbol stores only M1 bars; MT5 builds every other timeframe from them. In v1.3 only `InpHistoryDays` (60) days were loaded, so D1/W1/MN had almost no candles on the left.
v1.4 adds `InpHistoryYearsHTF` = 6. Older than the M1 window, the EA writes one M1 bar per source H1 bar (and, where the broker has no H1, one per source D1 bar) for 6 years before the start.
H1, H4, D1, W1 and MN built from these bars have the correct open/high/low/close, so you can read direction on the higher timeframes.
M1–M30 show only one bar per hour (or per day) in that old part. The normal M1 detail starts `InpHistoryDays` before the replay start, as before.
Only bars that closed before the M1 window are used, so nothing from the future is shown.
Cost is small: about 6 × 6,200 ≈ 37,000 extra bars (H1), loaded in well under a second once the broker history is on disk.
Broker limit: the EA can only use what the broker gives the terminal. Most brokers keep many years of H1 and D1 history, but some keep less. If the history is shorter, the chart simply starts later, and the panel message after a restart shows `HTF since <date>` (or `no older H1/D1 at broker`). To help MT5 download it, open an H1 and a D1 chart of the source symbol (e.g. EURUSD) once and scroll back. Keep Tools > Options > Charts > Max bars in chart at Unlimited (or at least 200,000).
Set `InpHistoryYearsHTF = 0` to switch this off (v1.3 behaviour).
MAIN page
EURUSD / GBPUSD / XAUUSD: switches the replay symbol and keeps the same replay time. All trades must be closed first.
Setting the replay time on the panel (v1.4: clearer; v1.6: hover any box or button for a tooltip). A yellow hint line above the boxes shows the format: `YYYY.MM.DD HH:MM`.
Start box + Restart here: the replay restarts at that moment (all trades must be closed).
Go to box + Go >>: plays forward at maximum speed to that moment, with trades running. A time earlier than the current replay time restarts the replay there instead.
Fill = now puts the current replay time into both boxes, already correctly formatted, so you only change the digits you need.
When you press Enter (or click elsewhere) the time is checked at once: the panel shows `Start time OK: 2024.03.15 08:30 server (NY 01:30) - now press Restart here`, or an orange error if it cannot be read. Pressing Enter does not jump yet; the button does.
After the jump the panel says `Restarted at ... (NY ...), HTF since ... - press PLAY` or `Fast-forwarding to ...`, then `Reached ...`. The replay is paused after a restart.
Times are broker server time (the same clock as the chart's time axis). Add `NY` at the end to type New York time, e.g. `2024.03.15 08:30 NY`.
Accepted formats:
`2024.03.15`, `2024.03.15 08:30`
`2024-03-15`, `2024/03/15`
`15.03.2024`, `15/03/2024 08:30`
any of these + ` NY`
A date without a time means 00:00.
Short guide (for users):
Press Fill = now (or click into the Start box).
Change the date/time to `YYYY.MM.DD HH:MM`, e.g. `2024.03.15 08:30` (add ` NY` for New York time). Press Enter; the panel line says "time OK".
Press Restart here to start the replay at that moment (close trades first), or type into the Go to box and press Go >> to fast-forward there with trades running.
Press PLAY.
If that moment has no bars (weekend or holiday), the start moves to the next bar. If it is older than the broker's M1 history, it moves to the earliest available day. In both cases an orange message on the panel says so.
Invalid dates, future dates and missing history are also shown as an orange message on the panel.
Click chart: pick mode. The full history up to now is loaded so you can scroll anywhere on any timeframe. Click a candle and the replay restarts at that moment. Press the button again to cancel.
<Week / <Day: jump back by one week or one day. This needs no open trades.
Day> / London> / NY>: fast-forward by one day, to the next London open, or to the next NY open (the NY-time targets are set in the inputs). Trades keep running and SL/TP are checked on every tick along the way.
PLAY/PAUSE, << >> change the speed: x1, x2, x5, x10, x30, x60, x120, x300, x600, x1800, x3600, MAX. x60 means one simulated minute per real second. Idle gaps such as weekends are skipped automatically.
Step 1 bar [TF]: plays exactly up to the opening tick of the next bar of the chosen timeframe (M1, M5, M15, H1, H4, D1). Click the TF button to change it.
Go to [time] + Go >>: replays at maximum speed up to that time, using the same formats. A time in the past restarts the replay (with the same weekend/holiday checks as Start). A time after the broker's current server time is refused with a message.
Account reset / new backtest session (v1.5)
Row under the Start box: Reset acct, Bal field and Reset on restart toggle.
Bal = the balance the account is reset to. Default `InpInitialBalance` (10000). A typed value is saved and kept until you change `InpInitialBalance`.
Reset acct works in two steps so it cannot happen by accident: the first press turns the button amber (`Sure? Again!`) and the panel asks for confirmation. Press it again within 4 seconds to reset. If you don't, nothing happens ("Account reset NOT done").
A reset:
removes all open positions and pending orders without P/L; they are not written to `journal.csv`. Each one is logged in `events.csv` as `reset_cancel` (with its floating P/L at that moment, for information only), followed by an `account_reset` row (old → new balance);
removes the trade lines and any open BUY/SELL plan;
sets balance/equity to Bal, restarts trade ids at #1, and saves `account.txt` and `state.txt` immediately;
starts a new journal session (see below);
shows `Account reset to 10000.00 (n trades removed), journal archived <stamp>` on the panel.
Reset on restart (OFF on every attach): when ON, Restart here and a Click chart pick also reset the account in the same step, even with open trades: `Account reset to … + restarted at … - press PLAY`. The `<Day`, `<Week` and backward Go jumps never reset the account.
Journal sessions: nothing is deleted. On a reset, `journal.csv` and `events.csv` are renamed to `journal_session_YYYYMMDD_HHMMSS.csv` and `events_session_YYYYMMDD_HHMMSS.csv` (computer's local time) in the same folder. The next trade starts fresh files with headers; the new `events.csv` begins with a `session_start` row. One file per backtest session is easy to analyse and needs no new column.
If a file cannot be renamed (usually because it is open in Excel), the account is still reset, an orange message says so, and the trade ids continue from the old number so ids never repeat inside one file. Close the file and reset again if you want a clean split.
Steps:
Type the reset balance in Bal (or leave the default).
Type the new start date in the Start box (format `YYYY.MM.DD HH:MM`).
Turn Reset on restart ON and press Restart here. Or press Reset acct twice and then Restart here.
Press PLAY. Turn Reset on restart off again if you want later restarts to keep the account.
Trading (MAIN page)
Risk% with RISK % lots mode: the lot size comes from risk% × virtual balance ÷ (SL distance × the source symbol's tick value + commission), normalised to the broker's lot step, minimum and maximum.
MANUAL lots mode uses the Lots field instead.
SL pt / TP R: the default SL distance in points and the TP as a multiple of R (default 3.0, input `InpDefaultTP_R`). Changing TP R while a plan is open puts the plan TP back on automatic at the new R.
SL: points / SL: ATR: in ATR mode the default SL is `InpPlanSLAtrMult` (1.5) × ATR14 of the chart timeframe.
MARKET / PENDING: chooses what BUY/SELL prepare.
Entry flow (v1.2): set the lines first, then confirm.
Press BUY or SELL. Nothing opens yet.
A red SL line and a green TP line appear, and they are already draggable. In MARKET mode a dashed gold entry line follows the live price. In PENDING mode the solid gold entry line can be dragged too, and the Limit or Stop type is chosen automatically.
v1.4 – automatic 3R target. Lots come from risk % of the balance; the entry–SL distance is 1R. The TP line sits at 3R (`TP R`) and follows when you move the SL or the entry (and the live price in MARKET mode). The label shows `TP 3.00R (auto)`.
Drag the TP yourself and it stays where you put it (`TP 4.20R`, panel `(manual)`); moving SL/entry then only changes the R value shown.
Type a new value in TP R to put it back on automatic.
After CONFIRM the TP line of the open trade can still be dragged as before.
Drag the lines. The chart labels and the panel update live:
lot size from your risk %
risk in money and % of balance
SL = −1R (money and points)
TP in R = TP distance ÷ SL distance, for example `TP 2.35R`, with money and points
Press CONFIRM BUY/SELL to open the trade, or CANCEL.
CONFIRM is refused, with an orange message, if the SL or TP is on the wrong side or price has already passed the SL.
`InpOneClickTrade=true` brings back the old instant BUY/SELL.
The planned R multiple is saved with the trade and written to the journal as `planned_rr`.
On the chart, every position or order has an entry line (a pending order's entry can be dragged), a red SL line and a green TP line. All of them can be dragged, and the labels show money and R at each level.
R is always measured against the initial SL. The entry label also shows the live P/L in R and "RR now", which is the TP distance ÷ the current SL distance, recalculated after every drag. Invalid moves are rejected; for example, a buy SL above the bid snaps back.
< > cycles the selected position. Clicking a trade line also selects it.
Close 25% / Close 50% / [30] Close 30%: partial close of the selected position. The box with the number (default 30) is your own percentage for the button to its right. v1.7: that button now shows the number (`Close 30%`), and both have tooltips. Type e.g. `40` and press Enter, and the button becomes `Close 40%`.
v1.9 – three entry models (Normal / AGGR / V-AGGR). BUY/SELL always draws all three line sets; the three buttons decide which ones you see and which ones CONFIRM opens:
Normal = the main plan lines (gold entry, red SL, green TP): the stop behind the higher-TF array that reacted. SL distance = the plan SL (SL points or ATR).
AGGR = dotted lines in `InpColAggr`: stop behind the array the reaction built, default 0.5 x the Normal stop distance (`InpAggrFactor`).
V-AGGR = dotted lines in `InpColVAggr`: stop behind a lower-TF pivot (M1-H1) in the PDA of the reaction, default 0.25 x the Normal distance (`InpVAggrFactor`).
Each model has its own Entry, SL and TP line, its own lots, risk, R and its own R<3 warning on its chart labels. The panel line shows them: `Normal ... | AGGR ... TP 3.00R | V-AGGR ...`.
Drag any line to the array or pivot you want; a dragged line keeps its price (its label says "manual") and stops following the plan. The automatic TP of a model sits at TP R x its own stop distance.
`CONFIRM BUY (Normal+AGGR)` opens one real trade per model that is ON. Every trade gets the full Risk% of the panel and its own Entry/SL/TP; the risk is never divided (spec 6.2). Two or three models may share the same entry or target, which is allowed.
The journal gets `model` (the model that was traded) and `other_models` (the levels and R of the other models), plus the three normal_*/aggr_*/vaggr_* blocks described above.
v1.7 – reasons during the trade. After Close 25/50/x%, and after you drag the SL or press Breakeven, a strip appears under the selection line: `Why? #12 25%  [<] [reason] [>] [OK] [x]`.
Pick the reason with < > (or click it) and press OK. x skips.
The %, the R at the close price and the SL move in R are recorded automatically.
The journal gets `partial_log` (e.g. `25%@+1.20R 08:31(At target array)`) and `sl_moves` (e.g. `BE +1.00R 09:10(Breakeven)`), and `events.csv` gets `partial_reason` / `sl_move_reason` rows.
Reason lists: partial = At target array, At reaction array, Opposite confirm, NY window end, Day end, Liquidity taken, Reduce risk. SL move = Breakeven, New BOS/MSS, Lock profit, Beyond new swing, Array reaction, Time / window end. Add your own with `InpPartialReasonsExtra` / `InpStopReasonsExtra`.
Add SL/TP: adds any missing SL or TP at the default distance. Breakeven moves SL to the entry price. Close / Cancel sel closes or cancels the selected position or order. CLOSE ALL closes everything.
Balance, Equity, Floating P/L, open count and spread update live.
Execution model: the spread comes from the real bid/ask, either real ticks or the bar spread. Buys open at the ask and close at the bid. Pending orders, SL and TP are checked on every tick and fill at the tick price, so a gap through the SL fills worse than the SL (slippage) and a gap through a limit or TP fills at the better price. Commission per lot (round turn) is an input and is charged when each part of a position is closed.
ARRAYS page (ICT PD arrays on the chart)
A matrix with types as rows (FVG, IFVG, OB, Breaker, BPR, EQH/EQL, PDH/PDL, PWH/PWL, PMH/PML, NDOG/NWOG, PD/EQ) and source timeframes as columns (M1, M5, M15, M30, H1, H4, D1, W1, MN).
v1.7: M30 column (colour `InpColM30`, LightSeaGreen; scan depth `InpIctBars`). It works like every other column and starts OFF.
v1.3: M1 and M5 columns.
M1 and M5 support FVG, IFVG, OB, Breaker, BPR, EQH/EQL and PD/EQ. PDH/PDL, PWH/PWL, PMH/PML and NDOG/NWOG stay on D1/W1/MN only.
New colours: `InpColM1` (MediumPurple) and `InpColM5` (Aqua).
Scan depth has its own inputs: `InpIctBarsM1 = 400` (about 6.5 hours) and `InpIctBarsM5 = 400` (about 1.5 days). Raise them for older M5 zones.
M1/M5 arrays are drawn only on charts up to `InpLowTfArraysMaxChart` (default H1), so they don't clutter H4/D1 charts. Set it to `PERIOD_MN1` to show them everywhere.
They use the same replay-safe data path, so there is no look-ahead.
Max per TF, Mitigated HIDDEN/SHOWN and the row, column and All toggles work for them as for the other timeframes. On attach they are OFF like everything else.
Performance (v1.3): each timeframe's arrays are cached. A timeframe is scanned again only when its forming bar changes: a new bar, a new high or a new low. Changing its toggles or restarting the replay also triggers a new scan. A zone created or inverted by the forming bar's close therefore shows up when that bar closes, which is closed-candle confirmation.
Everything starts OFF every time the EA is attached (or MT5 restarts, or the inputs are changed). Switching the chart timeframe keeps your current selection.
v1.6: one cell = one type on one timeframe. Everything is OFF by default. Clicking a cell turns that type on for that timeframe only; clicking it again turns it off.
The row name (e.g. `FVG`) and the TF header (e.g. `H4`) never turn anything on. They only turn their whole row or column OFF (handy to clear quickly). If nothing in the row is on, the panel just reminds you to click the cells.
All ON (every type on every timeframe) and All OFF stay as separate, explicit buttons.
An ON cell shows the colour of its timeframe; an OFF cell is dark grey.
The change appears on the chart immediately. Turning a cell off deletes its objects completely.
Drawing ON/OFF is the master switch. Turning any cell on also turns it on.
Cells that make no sense (for example PDH/PDL on H1) are blank.
Max per TF − / + sets how many arrays of each type and timeframe are shown (default `InpIctMaxPerType` = 3).
Mitigated: HIDDEN/SHOWN hides or shows (dimmed) arrays that price has already touched or closed through. The default is hidden (`InpShowMitigated`). Previous day/week/month highs and lows are always kept.
Each array is detected on its own timeframe and drawn on whatever chart timeframe is open, labelled for example `H4 FVG+`, `D1 OB-`, `PDH`, `H4 EQ`. Colours are per timeframe and can be changed in the inputs.
Arrays update during replay (every `InpOverlayRefreshMs`). How they are shown:
Active: filled box with an outline in the TF colour that extends `InpExtendBars` bars past the current bar.
The label (e.g. `H4 FVG+`, bold, size `InpArrayLabelSize`, default 9) sits at the right end of the box, next to current price.
Mitigated (only when shown): dimmer fill, still extending. Swept levels stop extending and turn dotted.
Invalidated (only when shown): dotted outline that stops at the invalidation candle (at most `InpIctMaxInvalid` per type/TF).
Detection rules:
FVG: 3-candle gap.
IFVG: an FVG that a candle closed through, with its polarity flipped.
OB: last opposite candle before a displacement candle (body ≥ 1.5 × average body of the last 20 candles) that closes beyond it.
Breaker: an OB that was closed through.
BPR: overlap of opposite FVGs within 10 bars.
EQH/EQL: consecutive fractal swings within 0.1 × ATR.
PDH/PDL, PWH/PWL, PMH/PML: previous period high/low.
NDOG/NWOG: gap between the D1/W1 close and the next open.
PD/EQ: the dealing range of the last 40 bars with its 50% line.
SESSIONS page: today's NY windows and the higher/lower TF candles (v1.2)
NY 01:30-05:30 and NY 07:00-12:00 buttons, both OFF on attach. The times are the inputs `InpNYWin1/2` and the colours `InpColNYWin1/2`. They are New York time with automatic DST, using the same conversion as the sessions.
They are drawn only for the current replay day. Previous days' lines are removed when the day changes, and nothing is drawn on a weekend day.
v1.4: only two vertical dotted lines per window (start and end), in the window colour, all day long (also before the window starts). No box, no range and no text on the chart. Hovering a line shows a tooltip (`NY 01:30-05:30 start`). Line style: `InpNYWinStyle` (dotted).
The v1.3 inputs `InpNYWinMidLine` and `InpNYWinLines` were removed.
Higher TF / Lower TF buttons, both OFF on attach.
The EA draws one candle of the timeframe one step higher and one candle of the timeframe one step lower than the chart, shown together.
v1.4: they sit at the right edge of the visible chart, just left of the price scale (gap `InpMiniRightPadPx` = 10 px): higher TF at the edge, lower TF just left of it. The position is recalculated when you zoom, scroll, resize or change timeframe. The panel is at the top left, so it never covers them. If there is not enough free space right of the last bar (strong zoom-in, or scrolled back into history), they fall back to the old place `InpMiniOffsetBars` bars after the last bar.
That candle is the forming candle at the current replay moment.
v1.7: the ladder includes M30: M1, M5, M15, M30, H1, H4, D1, W1, MN. For example, an M15 chart shows M5 (closer to price) and M30; an H1 chart shows M30 and H4; an M30 chart shows M15 and H1. M1 has no lower TF and MN has no higher TF.
They are drawn at real prices, so they line up with the chart.
The forming candle is drawn as a thick outline (body) with its wick.
v1.6 labels: each candle has a small two-line label: the TF (bold) and the time left in the forming candle (e.g. `H1` / `32m 10s`). The higher TF label sits above its candle's high, the lower TF label below its candle's low, both `InpMiniLabelGapPx` (6) pixels away, so they never touch a body or wick. Font size: `InpMiniLabelSize` (7; was the array label size 9).
They update as the replay moves and when you change timeframe. They use replay-safe data only, so there is no look-ahead.
While they are on, the chart's right margin is widened to `InpMiniShiftPct` (35%).
Interpretation: "one candle of the TF above and one of the TF below, at the same time" was implemented as these two forming candles next to price.
SESSIONS page: sessions and killzones (New York time)
All items start OFF on attach, like the arrays. An ON item shows its own colour; OFF is dark grey.
Each item has its own toggle, plus All ON / All OFF:
Sessions: Asia, London, New York, drawn as filled boxes covering the session's high and low.
Killzones: Asian KZ, London KZ (02:00–05:00), NY AM KZ (07:00–10:00), NY Lunch, NY PM KZ (13:30–16:00), London Close, drawn as outlined boxes.
Silver Bullet windows: London 03–04, AM 10–11 and PM 14–15, drawn as dotted boxes.
Midnight Open (00:00 NY) and 08:30 Open price lines.
All times are inputs in `HH:MM-HH:MM` New York time, and every colour is an input.
DST and time zones: by default (`Auto`) the EA reads the broker clock (`TimeTradeServer − TimeGMT`) and assumes the common GMT+2 winter / GMT+3 summer model, which follows US DST. Otherwise choose a manual winter offset with US DST, EU DST or no DST. The page shows the current Server − NY difference so you can check it.
MAIN page, v1.8 additions (under Balance / Equity)
Stops per NY window: a line shows `Stops W1 1/2  W2 0/2  now W1 ok`. Each NY trading window of each day (the two dotted windows 01:30-05:30 and 07:00-12:00 NY) has its own counter.
A trade closed by its SL with a loss adds 1. A trade closed by its TP with a profit takes 1 away (never below 0). At `InpStopLimit` (2) the window is BLOCKED: CONFIRM / one-click orders are refused until the next window (spec 6.3 rule 4). `InpStopLimitBlock=false` only warns.
Open conflict from the specification itself: it marks the value and behaviour of `InpStopLimitBlock` as unresolved ("refused at the limit by default" vs "`InpStopLimitBlock=false` only warns"). The EA keeps the input with `true` (the definite rule 4) and does not decide the conflict; switch it to false if you want the warning-only behaviour. Counters are kept per NY day, saved in state.txt, cleared by Reset acct and when the replay is moved back in time. Orders outside both windows are never blocked.
The three models after CONFIRM: the models that were NOT traded keep their levels on the chart as dotted what-if lines (while their button is ON) and the EA checks them on every tick: SL hit, TP hit, or "closed with trade" (exit at the close price). The balance is never touched. Results go to journal.csv and events.csv (`Normal_stop_sl`, `AGGR_stop_sl`, `V-AGGR_stop_sl`, ...).
The four MSS rows of PLAN decide which confirmation timeframes you accept; they are not the entry models, but the row order M5, M15, M30, H1 is fixed and M30/H1 start OFF (spec 4.2).
Automatic execution (`InpAutoRun`, ON by default, button `AutoRun: ON/off` on MAIN): the clear-cut rules run by themselves and the panel message starts with `Auto: ...`. Automatic: the InpCheckNY first-target close, the window end with R >= 1 (50%), Friday `InpWeekEndNY` (close all), the AGGR 50% at 2R / 1R, an old trade that reaches R:R = 3, and the Covering Candle (50% + breakeven). With AutoRun off every one of them becomes a reminder with a Run button.
Reminders (`InpReminders`): an orange text with a Run button appears when a rule of your strategy needs your judgement. One click runs it, Skip dismisses it for good. Nothing is judged for you. Reminders:
a) Window ended, target not reached and R < 1: two buttons, 50% (a structure against the bias formed) or 25%. (R >= 1 is automatic.)
b) `InpCheckNY` (14:00 NY): first target check for trades opened before 14:00. First target = the plan target nearest to the entry price (array + TF found by the same detector as the chart), else the TP line. Reached -> close the rest. Not reached -> "stays for tomorrow".
c) Trade from an earlier day: at the start of the London window a note about opposite / same bias (close it when the new entry is there); at R:R 3 it is closed automatically.
d) Bias not High and the next target High, price at the first target and R >= 2: close 50%.
e) AGGR model: 50% at 2R (sharp move, i.e. +1R within 45 minutes, and a M5/M15 array) or at 1R (slow move / no lower-TF array). Automatic.
f) Covering Candle: 50% + breakeven. Automatic.
g) CP near the target ("CP here"): keep + BE when the next target is High, otherwise close 50%.
h) Friday at `InpWeekEndNY` (15:30 NY): close open trades before the weekend (automatic).
i) `InpCheckNY`, the window end and Friday are also reminders when AutoRun is off.
Reminders are state based, so they also appear after a fast-forward.
SESSIONS page, v1.9: the two windows are named London (01:30-05:30 NY) and New York (07:00-12:00 NY). "Red news on chart: ON/off" is an independent switch (spec 1.6): ON draws a red line at every red news of the day and two dotted lines `InpNewsChartMinutes` (30) minutes before and after. It does not depend on the news list below.
NEWS list: when you switch a window ON, the news of that window (today's NY day) are listed under it: `07:30 USD RED  CPI`. Source: the MT5 economic calendar (needs the broker's calendar data). If it is empty, `MT5Replay\news.csv` is read (`InpNewsCsv`). Level: `InpNewsLevel` 3 = red, 2 = red + orange (default), 1 = also yellow. Currencies = the two currencies of the symbol (USD for gold). Only the schedule is shown, never the result.
news.csv format (one event per line): `2024.03.15 15:30,USD,red,CPI m/m` (server time, currency, red/orange/yellow or 3/2/1, title). A header line is ignored. Put the file into the same folder as journal.csv.
journal.csv, v1.9 columns (after `notes`): `bias` (dir|TF|probability), `bias_probability`, `bias_reasons`, `reaction_arrays`, `confirmations`, `targets`, `stops`, `partials_plan`, `model`, `other_models`, `partial_log`, `sl_moves`, `min_rr`, `rr_ok`; then `session` (London / New York / -), `stops_in_session`, `news_in_session`, `first_target_px`, `first_target`; then the three model blocks `normal_entry, normal_sl, normal_tp, normal_result, normal_exit, normal_R, normal_traded`, the same for `aggr_*` and `vaggr_*`; then `sharp_tf, sharp_time, sharp_ohlc, sharp_origin, sharp_cover_pct, sharp_state, sharp_cross, sharp_entry`; then `better_entry_px, better_entry_time, better_entry_R, better_entry_array`; then the market snapshot. Model result = SL / TP / closed_with_trade / not_filled (- = no level). A pending order cancelled before it fills is journaled with reason `not filled (...)` and every model marked `not_filled` (spec 6.2.2). R = the move measured with that model's own stop distance as 1R. An older journal.csv with a different layout is renamed to journal_old_<date>.csv automatically.
Spread: the replay uses the real spread (no filter). News rule: none (list only). Both are listed as future EA items in strategy_rules_fa.md.
PLAN page (v1.9)
Four sub-tabs: BIAS · ENTRY · TARGET · MANAGE. Each group holds up to 16 items (Stops 3) in priority order (1 = most important) and is paged by 6 rows (`< page 1/2 >`). Every item is one row:
`[1] [main choice] [TF] [prob] [Up] [x]`, plus a second row for groups with extra fields.
The number button switches the item ON / OFF and "x" switches it OFF: the item stays in the list and can be switched ON again (spec 9.1.4 / 9.1.8). Nothing is deleted by switching it off; "x" on an item that is already OFF removes the row.
Defaults restores the whole group default (spec 9.1.2). Clear switches every item of the group OFF (the rows stay). "+ add <item>" adds one item that starts ON with the group defaults; the other items keep their settings.
BIAS also has the bias direction, its TF and its probability (spec 2.2), and the Sharp Candle recorder.
MANAGE also has the Setup list (default Liquidity Sweep), the Notes box, "Apply plan to selected: ON/off" and "Clear whole plan".
Clicking a long field (type, TF, reason, timing, detail, arrays) opens a picker grid; click your choice, or (not set) / (remove item), or Cancel. Short fields (probability, Firm/Low-prob, 2-option details) change on each click. The array field of a planned partial is a multi-select (click several arrays, then Done): `OB+FVG+OldHL`.
prob = probability of success for every item: High / Med / Low (or not set). The bias probability changes the trade management (spec 7.1) and the Covering Candle.
Up moves an item one place up; x switches that item OFF (the row stays in the list, spec 9.1.4 / 9.1.8); Clear switches every item of the group OFF; Defaults restores the group defaults.
M30 is in every timeframe list.
Sub-tab	Group	Fields	TF range
BIAS	Bias	Bull/Bear + bias TF + probability	H1–MN
BIAS	Bias reasons (6)	reason, TF, prob, detail	M5–MN
ENTRY	Reaction arrays (7)	array (16 types), TF, prob	M15–MN (spec 2.1)
ENTRY	Confirmations (4 MSS rows + more)	BOS / MSS / CHoCH, Normal / AGGR / V-AGGR, TF, prob	M1–H1 (incl. M30, spec 2.3)
TARGET	Targets (7)	array, TF, prob, Firm / Low-prob, timing	H1–MN (spec 2.4)
MANAGE	Stops (3)	Lower-TF stop / Main pivot stop / Moved stop, TF, prob, reason	M1–MN
MANAGE	Planned partial closes (3)	reason, TF, prob, array, planned %, planned R	H1–MN
Bias reasons (your list; tooltips show the full text):
HTF array reaction: reaction to an array on a very high TF.
>75% cover sharp move / No 75% cover sharp move: of the last sharp M15–D1 move. Detail = within 1–5 candles of the same TF + close > open / close > close / no close of that candle.
Return to last-leg PDA: internal liquidity, M5–MN, mostly H1–D1.
Drive complete (3/2): detail 3-drive complete or 2-drive (no 3rd drive possible), where the higher TF only shows a candle.
TM: price comes back on its path, hunts a pivot, returns to the previous path and makes a new high/low. Detail: both pivots on the same TF, or hunted pivot on a lower TF than the pivot that continues the path.
Path clearing: detail 3-drive (all liquidity before the main one taken, a swing with the trend, then the main liquidity), or CP (3+ trending drives whose highs/lows do not separate) with the order liquidity taken and a new swing / no new swing.
Add your own reasons with `InpBiasReasonsExtra` (comma separated). The same works for `InpConfirmExtra`, `InpStopReasonsExtra` and `InpPartialReasonsExtra`.
Target timing: In NY window / Out of window (the dotted NY windows 01:30–05:30 and 07:00–12:00 NY) / Same day / Next day / Later days.
ENTRY also shows the planned R:R of each scenario (AGR / CON), orange `R<3 !` below `InpMinRR`. It is only a warning.
MANAGE also holds Setup, Notes, Apply plan to selected (copies the whole plan into the selected open position or order) and Clear whole plan.
The plan is copied into every new order when it opens. It stays on the panel for the next trade until you change or clear it.
Removed: the v1.6 single-value rows (React/Confirm/Target are now the first items of their groups, and an old `state.txt` is converted) and the folded "Confluence arrays" grid (replaced by the 4 prioritized reaction arrays). The old journal columns `area_tf`, `bias_tag`, `array_types`, `array_timeframes` and `confluence_*` are now filled from the bias and the reaction arrays.
REVIEW page (v1.7)
Every fully closed trade appears here; the newest is shown first. < > steps through the trades.
Outcome per item: one button per item of that trade's plan. Item 1 is Overall (whole trade), then the bias, each bias reason, each reaction array, confirmation, target, stop and planned partial close. Click to step through:
FAILED: fully failed (bias and everything else were wrong; no "reverse" option here, as you asked).
PART>FAIL+REV: partial success, then failed and moved the other way.
AS PLANNED: fully as planned.
HUNT>PLAN: stop hunted, then moved as planned.
Then back to not set. 8 items per page (< > on the right). All items = Overall fills every empty item with the Overall outcome.
Extra R after close (automatic): after a trade closes, the EA keeps measuring how far price moves in the trade's direction from the close price, in R of the initial stop. The measuring ends:
when price touches the trade's stop level (trades closed by TP, by hand or by CLOSE ALL), or
at 17:00 New York time of the next weekday (`InpAfterCloseNY`), or
if you move the replay back before the close time.
Trades closed by their SL/BE have no stop left, so they are measured until the time limit. The page also shows whether price reached the trade's TP after the stop-out ("hunted, then as planned").
The line shows e.g. `After close: +2.35R (stop level touched 2024.03.15 11:40)  TP reached after: YES`, live while tracking.
You can type your own Extra R and press Enter; empty or `auto` goes back to the measured value.
Everything is saved at once to `review.csv`: one row per closed trade, rewritten on every change.
Tags, risk settings, the current page, speed and replay time are saved to `state.txt` and restored.
A `state.txt` from v1.2 or older (6 columns) loads safely. The old matrix is ignored and stays OFF. The old Area TF and tag timeframes are mapped to the new 8-column order.
Array, session, NY-window and mini-candle toggles, Max per TF and Mitigated are kept only when the chart timeframe is switched.
On a fresh attach they go back to OFF and to the input defaults.
5. Files written
All files go to `Terminal\Common\Files\MT5Replay\`, or to `MQL5\Files\MT5Replay\` if `InpUseCommonFolder=false`.
File	Content
`journal.csv`	One row per closed trade (see below). If an older `journal.csv` has a different column layout, it is renamed to `journal_old_<date>.csv` the first time a trade closes, so columns never shift.
`events.csv`	open/place, fill, sl_move, tp_move, entry_move, partial, close, cancel, retag, with old/new values and the balance
`account.txt`	Virtual balance and open positions/orders. This is how a session survives a restart.
`state.txt`	Replay time, symbol, settings, toggles and the PLAN page
`review.csv`	v1.7: one row per closed trade: `id, symbol, direction, scenario, close_time, close_reason, result_R, after_close_R_auto, after_close_status, tp_reached_after_close, extra_R_final, extra_R_source (auto/user), overall, item_results` (`Bias Bull H4=AS PLANNED;React 1: FVG H1=FAILED;...`)
`closed.txt`	v1.7: the closed trades behind the REVIEW page (tracking state + outcomes)
`journal.csv` columns:
Trade: `id, symbol, direction, order_type_initial, placed_time, open_time, close_time, entry, initial_sl, initial_tp, final_sl, final_tp, lots, risk_pct, risk_money, commission, pnl_money, planned_rr, result_R, mae_R, mfe_R, duration_min, close_reason, close_price, balance_after, partials`.
Your tags: `setup, area_tf, bias_tag, array_types (A|B), array_timeframes (H4|H1), confluence_count, confluence_tf_max, notes` (v1.7: filled from the bias and the reaction arrays).
v1.7 plan (items in priority order, `;` between items, `|` between fields, `-` = not set):
`bias` = `Bull|H4`
`bias_reasons` = `reason|TF|prob|detail`
`reaction_arrays` = `array|TF|prob`
`confirmations` = `type|AGR/CON|TF|prob`
`targets` = `array|TF|prob|Firm/Low-prob|timing`
`stops` = `type|TF|prob|reason`
`partials_plan` = `reason|TF|prob|array|pct|R`
`scenario`, `other_scenario`, `partial_log`, `sl_moves`, `min_rr`, `rr_ok`
Example: `reaction_arrays = FVG|H1|High;OB|H4|Med`.
The v1.6 columns `reaction_array ... target_tf` were replaced, so an existing v1.6 `journal.csv` is renamed to `journal_old_<date>.csv` the first time a trade closes.
Market snapshot at entry: `bias_h1/h4/d1` (EMA50 slope + close), `struct_h1/h4/d1` (fractal HH/HL vs LH/LL), `atr_m15/h1/h4/d1`, `rsi_m15/h1/h4`, `session`, `killzone`, `ny_time`, `spread_pts`, `pdh/pdl` + distance, `pwh/pwl` + distance, `pmh/pml`, recent swing high/low on M15/H1/H4, the nearest unfilled FVG on M15/H1/H4, `pd_h4`/`pd_d1` (premium/discount %), `auto_confluence_count`, `auto_arrays` (arrays within 0.25 × ATR of the entry, e.g. `H1 FVG+|H4 OB+|PDL`).
Panel layout (v1.6)
Every text on the panel is measured and fitted to its slot. Labels that are too long are shortened with `..`, and button texts use a smaller font when needed. The long status line no longer repeats the symbol (it is already in the title bar), and messages wrap onto two lines.
Fonts follow A-/A+ but no longer grow with W+; they only shrink with W-. This, plus the fitting, removes the overlaps seen at some sizes. They were worst with Windows display scaling of 125–150%.
`InpPanelSelfCheck` (default ON) measures the built panel after every rebuild. If anything overlaps or passes the panel edge, it prints the object names to the Experts log and shows an orange "Layout check" message. Please send that log line if you ever see it.
Self-test: PLAN > MANAGE > "Self-test the tables and formulas" runs the internal checks
(default plan tables, ON/OFF semantics, the three model factors, the R formulas, the
REVIEW default outcomes, the TF ranges of spec 2.1 / 2.3 / 2.4 and the journal.csv column
count of header vs row) and prints PASS/FAIL lines to the Experts log; your PLAN is
restored afterwards. `InpSelfTestOnStart=true` runs it on every start.

6. Known limitations (v1.9)
v1.9 was NOT compiled in MetaEditor and NOT run in MetaTrader 5 in this environment (no compiler available here). It was checked with three static tools that ship with this version: `tools/mql5check.py` (functions, structs, declarations, argument counts, balanced blocks), `tools/spec_check.py` (the defaults, lists, TF ranges and switches the specification fixes) and `tools/panel_check.py` (every panel button reaches a handler, every tooltip points at a real control, every edit box is read). All three are clean. Please press F7 once in MetaEditor; if it reports anything, send the error list.
v1.9: the Covering Candle needs M5 bars of the replay symbol. If the replay has no M5 data yet, the rule reports nothing and simply does not fire.
v1.9: the "sharp" test of the AGGR 50% rule = the trade reached +1R within 45 minutes of the fill, plus at least one enabled M5/M15 reaction or target array. Both parts are the reading of spec 7.2 in this EA; the specification does not fix the 45 minutes.
v1.9: the sharp candle coverage uses closed candles only; the coverage % is the deepest retracement into the sharp candle within its next up to 5 candles.
v1.8 (like v1.4-v1.8) was reviewed by hand only and has not been compiled here. If F7 shows errors, send the error list.
v1.8: the stop counter counts closes by "SL" with a loss; a trade closed by hand or by reminder is not a stop. A BE exit (close reason BE) is not a stop.
v1.8: the "first target" is found from the arrays of your plan targets (TF of the slot). If the plan has no target, the TP line is used. Targets that need data the detector does not build (e.g. LiqVoid, RejBlk, PropBlk, OldHL, MitigBlk) are skipped.
v1.8: the aggressive stop scenarios assume the same entry and size as the main trade. Their R is measured with their own stop distance; they do not model partial closes of the main trade.
v1.8: the MT5 calendar only works with data from the broker and on the real symbol, so old replay dates may have no news; use news.csv for those.
With an open plan and a reason strip, the MAIN page is 508 units tall (about 1030 px at scale 2.0). On a short chart window the panel shrinks automatically to fit, as before.
After-close tracking runs on the replay symbol's ticks, so it pauses while you replay another symbol and continues when you come back. Positions removed by an account reset are not reviewed.
An SL move by drag is logged once per drag (the final position). Moving the SL with Add SL/TP is not asked for a reason.
Two scenarios in PENDING mode start with the same entry price; drag the CON entry where you want it. If the two entry labels sit on the same price they overlap; move one line.
The layout check outside MT5 used Liberation Sans, which has the same metrics as Arial, at 96/120/144 DPI. Real Windows font rendering can differ by a pixel or two, and the in-terminal `InpPanelSelfCheck` covers that.
The mini-candle label gap is converted from pixels to price with the chart's current price range. Right after a vertical zoom it is corrected on the next refresh (about 4 times per second).
Long history (item above) depends on the broker's H1/D1 depth. In the older part, M1–M30 charts show one bar per hour/day.
The right-edge position of the TF candles uses `ChartXYToTimePrice` on the empty area right of the last bar; future slots are spaced by the chart period, so on a weekend gap they may look slightly offset.
In MARKET mode the automatic TP keeps 3R from the live entry price, so it moves with price until you confirm or drag it.
v1.5: positions removed by an account reset are only in `events.csv` (`reset_cancel`), not in `journal.csv`, so they do not count in session statistics.
v1.5: if `journal.csv`/`events.csv` is open in Excel during a reset, it cannot be archived (see above).
Auto-snapping the target to the first PD array on M15+ is not implemented (possible future option).
Earlier notes (v1.3)
The v1.3 changes (M1/M5 arrays) were reviewed by hand only and have not been compiled here.
The journal's market snapshot (`fvg_m15/h1/h4`, `auto_confluence_count`, `auto_arrays`) keeps its v1 columns. It does not include M1/M5 arrays, so the journal layout is unchanged.
M1/M5 arrays with a small `InpIctMinGapATR` can be many. Keep Max per TF low (3) on those columns.
The v1.2 changes were reviewed by hand only and have not been compiled here.
The mini candles and NY-window markers sit at future times on the chart. MT5 places them using the chart period, so on a weekend gap they may look slightly offset.
The NY-window box grows on the overlay refresh (`InpOverlayRefreshMs`, 1 s real time). The mini candles update about 4 times per second.
The "(upcoming)" label is positioned from the visible price range when it is drawn. After scrolling or zooming vertically it may sit off-screen until the next refresh.
v1.1 compiled cleanly in MetaEditor. If F7 shows errors in v1.2, send the error list and they will be fixed quickly.
Money values use the source symbol's current tick value. This is exact for USD-quoted symbols (EURUSD, GBPUSD, XAUUSD) on a USD account. For other account currencies, historical exchange rates are not modelled.
Without real tick history, synthetic ticks follow O→L→H→C (bullish bars) or O→H→L→C (bearish bars). Within a single M1 bar, the order in which SL and TP are hit may differ from reality.
Real ticks are tried first. After 3 windows without real ticks, the session switches to synthetic ticks (a reset re-enables real ticks).
Jumping backwards (<Day, <Week, an earlier Start, Click chart) needs all trades closed. Forward jumps keep trades running.
Restarting MT5 resumes at the saved minute. The current M1 bar is rebuilt from its open, so a few seconds may be replayed twice.
SL/TP dragging works on the chart that holds the EA. On mirrored charts the lines are display-only.
Higher-timeframe arrays use full source history for closed bars and the replay symbol for the forming bar, so nothing from the future leaks in. Very early in the loaded history, weekly/monthly items may be missing if the broker has no data.
NDOG/NWOG is approximated from the D1/W1 close→open gap, not the exact 17:00–18:00 NY gap. OB, Breaker and BPR use simple mechanical rules, so expect some disagreement with discretionary marking.
The EA has no keyboard shortcuts, because typing in edit fields would trigger them.
Session boxes are drawn for the last `InpSessionDays` days.
---
7. Changelog
v1.9
Three entry models Normal / AGGR / V-AGGR with their own Entry/SL/TP lines and buttons; CONFIRM opens one real trade per model that is ON, each with the full Risk% (risk never split). AGR is renamed AGGR, the CON profile is removed (spec 4.1 / 9.5.3 / 9.11).
All three models recorded for every trade, including the ones not traded (spec 6.2.1): journal normal_*/aggr_*/vaggr_* blocks, `model` and `other_models`; what-if lines and events for the models that were not traded.
Bias probability (High/Med/Low) on PLAN > BIAS; the management rules read it.
PLAN capacity 16 per group (Stops 3) with paging, Defaults per group, Clear = switch OFF, ON/OFF per item, "+ add" with group defaults. New v1.9 default tables (6 bias reasons, 7 reaction arrays, 4 MSS rows M5/M15/M30/H1 with M30/H1 OFF, 7 targets, 1 stop, 1 planned partial 50% at R2 with multi-selected arrays). Weekly/Monthly Structure and First Touch removed.
Sharp Candle recorder: TF, time, OHLC, coverage % of the next 1-5 candles, close beyond the open (same TF or 1-2 lower), origin block/swing, the three Cover 75% states, entry option; in the journal.
Automatic execution `InpAutoRun` (ON) with `Auto: ...` messages + reminders with Run buttons for the judgement cases; `InpReminders` only controls the reminder UI now.
Covering Candle rule (7.3) and "CP here" (7.4).
London / New York window names everywhere; stop counters per window keep working.
Red news on the chart with an independent switch and +/- `InpNewsChartMinutes`.
REVIEW: default outcomes per item, Confirm button, better entry point, three-model comparison; review.csv extended.
New inputs group "Entry models (v1.9)"; removed `InpPlanTwoScenarios`, `InpConSLFactor`, `InpBothSplitRisk`.
Not compiled in MetaEditor here: checked with tools/mql5check.py and tools/spec_check.py (both clean).
v1.8
Stops per NY window: counter per window and day, +1 per stop, -1 per target, trading closed at 2 until the next window. One simple rule replaces the v1 limits.
Aggressive / very aggressive stop scenarios: dotted entry/SL/TP lines in own colours, draggable, copied to the order, checked every tick as what-if (balance untouched), results and R in journal.csv. Extra events in events.csv.
Management reminders with Run buttons (window end, 14:00 NY check against the nearest plan target, earlier-day trade, AGR 1R/2R, Friday close). Nothing runs without a click.
News list under the NY windows (SESSIONS page): MT5 calendar, else news.csv; red + orange by default.
journal.csv: ny_window, stops_in_window, news_in_window, first_target_px, first_target, aggr_* and vaggr_* columns. account.txt lines get a V18 block (older lines load fine). New inputs group "Rules (v1.8)".
Spec (strategy_rules_fa.md) is now version 2: all open items closed except the bias-reason scoring (left open on purpose).
Not compiled here (hand-checked).
v1.7
PLAN page replaces TAGS, with sub-tabs BIAS / ENTRY / TARGET / MANAGE. All groups are prioritized lists:
4 bias reasons (your 6 reasons, details for cover / drives / TM / path clearing incl. CP)
4 reaction arrays, 4 confirmations (AGR/CON), 4 targets (Firm/Low-prob + timing vs the NY windows)
3 stops (type + reason), 3 planned partial closes (reason, array, % and R)
High/Med/Low probability on every item. Picker grid for long lists; your own extra reasons through inputs.
Two entry scenarios on the chart: AGR (main lines) and CON (orange/aqua, smaller SL), each with its own lots, R and R<3 warning. CONFIRM opens AGR, CON or BOTH (risk split).
Reason strip after partial closes and SL moves/BE; `partial_log` / `sl_moves` in the journal with R values.
REVIEW page: an outcome for every item (Fully failed / Partial then failed + reverse / As planned / Hunted then as planned), automatic extra R after close (until the stop level or 17:00 NY next weekday), TP-after-stop flag, editable, written to `review.csv`.
M30 in every TF list, as a 9th ARRAYS column, and in the higher/lower TF candles (e.g. M15 chart: M30 above, M5 below; H1 chart: H4 above, M30 below).
The custom close box (`30`) is explained: its button now reads `Close 30%`, and both have tooltips.
Fix: an open position whose entry snapshot listed several auto arrays (`H1 FVG+|H4 OB+`) was read back misaligned from `account.txt` after a TF change or restart. The snapshot is now stored safely.
Layout check: 0 overlaps in 2,640 combinations (11 page states incl. PLAN sub-tabs, picker, REVIEW, ARRAYS with 9 columns, MAIN with plan + strip).
v1.6
TAGS page rebuilt around the entry model: React array + TF (M1–MN), Bias Bull/Bear + TF (H1–MN), Confirm BOS/MSS/CHoCH + TF (M1–H1), Target array + TF (H1–MN). New journal columns; state saved; old confluence grid folded away.
R:R check against `InpMinRR` (3.0): orange `R<3` warning in the plan line, the TAGS page, the chart TP label and the open message. Never blocks.
Panel text fitting: status line, the yellow date hint, messages (2 lines) and every label/button fit the panel at every A-/A+/W-/W+ setting. Fonts no longer grow with W+.
ARRAYS: the row and column headers only turn OFF; cells toggle one type on one TF; All ON stays explicit.
Higher/lower TF candle labels: smaller (`InpMiniLabelSize` 7), two lines, higher TF above the high and lower TF below the low with a `InpMiniLabelGapPx` gap.
Tooltips on Start / Restart here / Go >> / Fill = now / Click chart and on the header buttons; shorter hint line.
`InpPanelSelfCheck` layout self-test. Offline check: 0 overlaps in 1,200 combinations (10 scales × 8 widths × 3 DPI × 5 page states).
v1.5
Reset acct button (2-step confirm, 4 s), Bal field (reset balance, saved), Reset on restart toggle (OFF on attach) for Restart here / Click chart.
Reset removes positions/orders without P/L (`reset_cancel` events), sets the balance, restarts ids at 1, clears lines/plan, saves at once.
Journal: `journal.csv` / `events.csv` archived as `*_session_<stamp>.csv` on each reset; nothing deleted.
Not compiled here (hand-checked).
v1.4
D1/W1/MN show `InpHistoryYearsHTF` (6) years of candles left of the start (older part built from source H1/D1 bars).
NY windows 01:30–05:30 / 07:00–12:00: only vertical dotted start/end lines, no box, no text.
Plan TP defaults to 3R (`InpDefaultTP_R`), follows entry/SL until dragged by hand; panel field renamed TP R. Old `InpDefaultRR` (2.0) removed; an older `state.txt` starts at 3R.
Higher/lower TF candles anchored to the right edge of the visible chart, re-placed on zoom/scroll/resize.
Panel time controls: format hint, Restart here, Go >>, Fill = now, instant check on Enter with server+NY time, `NY` suffix for New York time, clear status after jumps. Fixes: the Go-to box was never refreshed after a restart (a later "Go" could unexpectedly jump back); a future Go-to time ran to the end of data; backward jumps and chart clicks now use the same weekend/old-history checks as Start.
v1.3 M1/M5 array columns, per-TF array cache. v1.2 confirm-before-open trade plan, NY windows, TF mini candles. v1.1 first compiled release.
خلاصه (Finglish)
Nasb: poosheye `MT5Replay` ra dar `MQL5\Experts\` copy kon, dar MetaEditor `MT5Replay.mq5` ra baz kon va F7 bezan. Dar Options > Charts, "Max bars in chart" ra Unlimited kon.
Shoroo: EA ra rooye chart-e EURUSD (ya GBPUSD/XAUUSD) bendaz. Khodash symbol-e `EURUSD.rp` misazad va chart ra be aan avaz mikonad. Ba dokmeye "Open M15/H1/H4" chand timeframe ra ham-zaman bebin; hame ba replay jelo miravand.
Tarikh-e shoroo: `2024.03.15`, `2024.03.15 08:30`, `2024-03-15`, `2024/03/15` ya `15.03.2024` ra benevis va "Restart here" ra bezan. Agar rooz-e taatil/weekend bashad be avvalin kandel-e baad miravad. Har khata ba matn-e narenji rooye panel neshan dade mishavad.
Replay: zaman-e shoroo ra type kon ya "Click chart" ra bezan va rooye har kandel klik kon. Baraye jabejaii: <Day, <Week, Day>, London>, NY>. Ba PLAY/PAUSE, sorat (x1 ta MAX) va "Step 1 bar" kar kon.
Trade (v1.2): BUY ya SELL ra bezan; trade baz nemishavad. Avval khatte ghermez (SL) va sabz (TP) ra jabeja kon. Lot, risk va TP be soorat-e R (masalan `TP 2.35R`) zende neshan dade mishavad. Baad CONFIRM bezan (ya CANCEL). Ba dokmeye MARKET/PENDING order-e limit/stop ham mitavani bezari (khatte entry ham jabeja mishavad). R-e barnameh-rizi shode dar journal (`planned_rr`) sabt mishavad. SL va TP rooye chart ghabele drag hastand. Partial close 25%/50%/delkhah, BE, Close va Close All ham hast. Balance va equity mesle hesab-e vaghei taghir mikonand.
Panel: be soorat-e pishfarz 2 barabar ast (`InpPanelScale=2.0`) va 25% pahn-tar (`InpPanelWidthScale=1.25`). Ba W- / W+ faghat pahna, ba A- / A+ kol-e andaze ra avaz kon; "_" panel ra koochik mikonad. Range-e dokmeha: Play abi, Buy sabz, Sell ghermez, Close narenji, jump-ha banafsh/firoozei. Hameye rang-ha dar input-haye "Panel theme" hastand.
Arrays: mogheye baz kardan-e EA hame khamoosh hastand. Dar safheye ARRAYS, har noe array (FVG, OB, Breaker, BPR, ...) dar har timeframe (M1, M5, M15 ta MN) ba yek klik roushan/khamoosh mishavad (rangi = ON, khakestari = OFF). Satr, sotoon va All ON/OFF ham hast. Ba "Max per TF" tedad ra kam/ziad kon; array-haye mitigate-shode pishfarz makhfi hastand.
Baze-haye NY-e emrooz: dar safheye SESSIONS, dokmehaye "NY 01:30-05:30" va "NY 07:00-12:00" (dar shoroo khamoosh). Faghat baraye rooz-e jari: ghabl az residan-e gheimat ba khatte-chin-e amoodi (shoroo va payan) va esm-e baze, dar hin-e baze ba box-e zende (high/low-e baze ke bozorg mishavad) va baad az payan sabet. Rooz-e baad pak mishavad.
v1.3 – M1 va M5: dar matrix-e ARRAYS do sotoon-e jadid-e M1 (banafsh) va M5 (firoozei) ezafe shod. FVG, IFVG, OB, Breaker, BPR, EQH/EQL va PD/EQ rooye anha kar mikonand. Omgh-e scan ba `InpIctBarsM1` / `InpIctBarsM5` (400 kandel). Array-haye M1/M5 faghat rooye chart-haye ta H1 neshan dade mishavand (`InpLowTfArraysMaxChart`). Faghat ba kandel-e jadid (ya high/low-e jadid) dobare hesab mishavand.
Kandel-haye TF-e bala/paein: dar safheye SESSIONS, "Higher TF" va "Lower TF" ra roushan kon. Samt-e raast-e chart faghat yek kandel-e dar hal-e tashkil az TF-e yek pele bala-tar va yek kandel az TF-e yek pele paein-tar (masalan rooye M15: H1 va M5) ham-zaman, ba zaman-e baghi-mande neshan dade mishavad.
Session-ha: (dar shoroo khamoosh) dar safheye SESSIONS, Asia/London/NY, killzone-ha, Silver Bullet va Midnight Open be vaght-e New York (ba DST-e khodkar) hastand.
Tag-ha (v1.6, dar v1.7 jaye khod ra be safheye PLAN dade): safheye TAGS 4 satr dasht:
React = array-i ke az aan vakonesh mikhahi + timeframe-ash (M1 ta MN).
Bias = Bull/Bear + timeframe (H1 ta MN).
Confirm = BOS / MSS / CHoCH + timeframe (M1 ta H1).
Target = array-e hadaf + timeframe (H1 ta MN).
Klik rooye har dokme = gozine-ye baadi; `<` va `>` = ghabli/baadi; "-" yani khali. Clear hame ra pak mikonad.
Zir-e anha R:R-e barname neshan dade mishavad: sabz = OK. Narenji `R<3 !` = kamtar az `InpMinRR` (3.0); faghat hoshdar ast va vorood ra nemibandad.
Dar journal sotoon-haye jodagane: `reaction_array, reaction_tf, bias_dir, bias_tf, confirm_type, confirm_tf, target_array, target_tf, min_rr, rr_ok`.
Journal: hame chiz dar `journal.csv` va `events.csv` (poosheye Common\Files\MT5Replay) zakhire mishavad.
v1.4 – tarikhche-ye bolandtar: rooye D1/W1/MN-e `.rp` hala ta 6 sal (`InpHistoryYearsHTF`) kandel samt-e chap hast baraye tashkhis-e jahat. Ghesmat-e ghadimi az kandel-haye H1/D1-e broker sakhte mishavad; rooye M1–M30 dar on ghesmat har saat yek kandel ast. Agar broker tarikhche-ye kamtar dashte bashad, chart dirtar shoroo mishavad (payam-e panel: `HTF since ...`).
v1.4 – baze-haye NY: faghat do khatte noghte-chin-e amoodi (shoroo va payan), bedoon-e box va bedoon-e neveshte.
v1.4 – target 3R: baad az BUY/SELL, khatte TP khodkar rooye 3R ast va ba jabeja kardan-e SL/entry hamrah miayad. Agar TP ra khodet bekeshi, hamanja mimanad (ghabl ya baad az CONFIRM). Adad-e R dar fild-e "TP R" ghabel-e taghir ast.
v1.4 – kandel-haye TF-e bala/paein: hala samt-e raast-e chart, kenar-e scale-e gheimat neshan dade mishavand va ba zoom/scroll ja-be-ja mishavand.
v1.4 – tanzim-e zaman rooye panel: (1) "Fill = now" ra bezan. (2) tarikh ra be shekl-e `YYYY.MM.DD HH:MM` benevis (baraye vaght-e New York akharash ` NY` bezar) va Enter bezan; panel minevisad "time OK". (3) "Restart here" = shoroo-ye replay az oonja (trade-ha baste bashand); ya dar khaneye "Go to" benevis va "Go >>" bezan ta ba sorat-e MAX ta oonja beravad (trade-ha baz mimanand). (4) PLAY.
v1.5 – reset-e hesab (backtest-e jadid): zir-e khaneye Start: dokmeye Reset acct, khaneye Bal va dokmeye Reset on restart. (1) Dar Bal mablagh-e balance ra benevis (pishfarz 10000). (2) Tarikh-e jadid ra dar Start benevis. (3) Reset on restart ra ON kon va Restart here ra bezan — ya Reset acct ra do bar (dar 4 sanie) bezan va baad Restart here. (4) PLAY. Trade-haye baz bedoon-e sood/zarar hazf mishavand (faghat dar events.csv sabt mishavand). Journal pak nemishavad: `journal.csv` va `events.csv` be `journal_session_<tarikh>.csv` / `events_session_<tarikh>.csv` taghir-e esm midahand va session-e jadid ba file-e taze shoroo mishavad. Agar file dar Excel baz bashad, archive nemishavad (payam-e narenji).
v1.6 – ARRAYS: pishfarz hame khamoosh. Klik rooye har khane = faghat haman array dar haman timeframe roushan/khamoosh. Klik rooye esm-e array (satr) ya esm-e TF (sotoon) hich chiz ra roushan nemikonad, faghat aan satr/sotoon ra khamoosh mikonad. "All ON" joda baghi mande.
v1.6 – panel: hame neveshte-ha be pahnaye panel andaze mishavand (khatte zaman/status va khatte zard-e `YYYY.MM.DD HH:MM` dige biroon nemizanand). Payam-ha do khat hastand. Font ba W+ bozorg nemishavad. Agar jaii roo-ye ham biyoftad, dar tab-e Experts neveshte mishavad (`InpPanelSelfCheck`).
v1.6 – kandel-haye TF-e bala/paein: barchasb koochik-tar (`InpMiniLabelSize` = 7) va do khatti (TF / zaman-e baghi-mande). Barchasb-e TF-e bala-tar bala-ye high, barchasb-e TF-e paein-tar zir-e low ba fasele-ye 6 pixel; dige rooye kandel nemiofte.
v1.6 – Start / Go / Fill = now (tozih):
Start + "Restart here" = replay az haman lahze dobare shoroo mishavad. Trade-ha bayad baste bashand. Baad az shoroo, replay pause ast; PLAY bezan.
Go to + "Go >>" = ba sorat-e MAX ta aan zaman jelo miravad; trade-haye baz baz mimanand va SL/TP check mishavand. Agar zaman ghabl az zaman-e fe'li bashad, az anja dobare shoroo mishavad.
"Fill = now" = zaman-e fe'li-e replay ra dar har do khane minevisad (Go to = 1 saat baad) ta faghat ragham-haye lazem ra avaz koni.
Format: `YYYY.MM.DD HH:MM` (vaght-e server); baraye vaght-e New York akharash ` NY` bezar (masalan `2024.03.15 08:30 NY`). Enter faghat check mikonad ("time OK"); jabejaii ba dokme anjam mishavad. Mouse ra rooye har dokme/khane negah dar ta tozih (tooltip) biyayad.
v1.7 – safheye PLAN (be jaye TAGS): 4 zir-safhe: BIAS · ENTRY · TARGET · MANAGE. Har goroh be tartib-e olaviyat ast (1 = mohemtarin). Har mored yek satr: `[1] [entekhab] [TF] [prob] [Up] [x]`.
+ add = mored-e jadid. Klik rooye type/TF/dalil = jadval-e entekhab baz mishavad. Up = olaviyat-e bala-tar, x = hazf, Clear = pak kardan-e goroh.
prob baraye hame: High / Med / Low.
BIAS: Bull/Bear + TF, va ta 4 dalil-e bias: HTF array reaction, >75% cover / No 75% cover (ba joziyat: 1–5 kandel + close > open / close > close / no close), Return to last-leg PDA, Drive complete (3-drive ya 2-drive), TM (bargasht, hunt-e pivot, bargasht be masir va saghf/kaf-e jadid; har do pivot dar yek TF ya pivot-e hunt-shode dar TF-e paein-tar), Path clearing (3-drive ya CP = 3 drive ya bishtar ba ravand vali saghf/kaf-ha az ham fasele nemigirand; ba swing-e jadid ya bedoon-e aan). Dalil-e jadid ra dar input `InpBiasReasonsExtra` (ba virgool) ezafe kon.
ENTRY: ta 4 array-e vakonesh (be tartib) va ta 4 confirm (BOS/MSS/CHoCH + AGR/CON + TF). R:R-e har senario ham injast.
TARGET: ta 4 target: array + TF + prob + Firm / Low-prob + zaman: dakhel-e baze-ye NY (khotoot-e noghte-chin), kharej az baze, hamoon rooz, rooz-e baad, roozha-ye baad.
MANAGE: ta 3 stop (stop-e TF-e paein / stop-e pivot-e asli / stop-e jabeja-shode + dalil) va ta 3 partial-e barname-rizi-shode (dalil, array, darsad va R). Setup, Notes, "Apply plan to selected".
M30 dar hame-ye list-haye TF hast.
v1.9 – se modele vorood (Normal / AGGR / V-AGGR): ba BUY/SELL har se dast-e khat keshide mishavad; se dokme (`Normal: ON/off`, `AGGR: ON/off`, `V-AGGR: ON/off`) moshakhas mikonand kodam didé mishavad va kodam ba CONFIRM baz mishavad. Pishfarz: AGGR roshan. CONFIRM baraye har modele roshan yek order-e vaghei baz mikonad va har order tamam-e Risk%-e panel ra migirad (risk taghsim nemishavad). AGGR = 0.5 va V-AGGR = 0.25 barabar-e fasele-ye SL-e Normal (`InpAggrFactor` / `InpVAggrFactor`); har khat ra mitavan drag kard (label minevisad "manual").
Har se model baraye har trade dar journal neveshte mishavad, hatta model-hayi ke trade nashodand (normal_* / aggr_* / vaggr_* + `model` + `other_models`). Model-haye trade-nashode be balance dast nemizanand.
CON (senario-ye v1.7) hazf shod; AGR be AGGR taghir-e nam dad.
PLAN > BIAS: ehtemal-e bias (High/Med/Low). Default-haye v1.9: 6 dalil-e bias, 7 array-e reaction, 4 radif-e MSS (M5 ON, M15 ON, M30 OFF, H1 OFF), 7 target, 1 stop, 1 partial-e 50% dar R2 ba multi-select-e array-ha. Har group ta 16 item (Stops 3) ba safhe-bandi; har group Defaults va Clear darad; dokme-ye shomare va "x" item ra khamoosh mikonad (hazf nemishavad). "First Touch" hazf shod.
Sharp Candle: dokme dar PLAN > BIAS, bad click rooy-e candle; TF, zaman, OHLC, darsad-e pooshesh-e ta 5 candle-e badi, close beyond open (haman TF ya 1-2 TF payin-tar), swing/block-e manba, se halat-e Cover 75% va gozine-ye vorood sabt mishavad.
Ejray-e khodkar (`InpAutoRun`, roshan) + yaddavar ba dokme-ye Run baraye mavared-e ghazavati. Covering Candle (50% + BE) va dokme-ye "CP here" piyade shod.
London / New York: nam-e do panjere-dar-hame-ja; red news rooy-e chart ba kelid-e mostaghel va +/- 30 daghighe.
REVIEW: natije-ye pishfarz-e har item, dokme-ye Confirm, behtarin noghte-ye vorood (bad-tarin gheymat pas az vorood + R + nizdik-tarin array) va moghayese-ye se model; review.csv extend shod..
v1.7 – dalil dar hin-e trade: baad az Close 25/50/x% ya jabeja kardan-e SL (drag ya Breakeven) yek satr miayad: `Why? #12 25%  [<] [dalil] [>] [OK] [x]`. Darsad, R va meghdar-e jabejaii khodkar sabt mishavand; dalil ra entekhab kon va OK bezan (x = rad shodan).
v1.7 – safheye REVIEW: baraye har trade-e baste-shode, baraye har mored (Overall, bias, har dalil, har array, confirm, target, stop, partial): FAILED (kamelan shekast; bedoon-e "harakat-e bar-aks"), PART>FAIL+REV (movafaghiyat-e nesbi, baad shekast va harakat-e bar-aks), AS PLANNED (kamel tebgh-e naghshe), HUNT>PLAN (hunt shod va baad tebgh-e naghshe).
R-e baad az close khodkar sabt mishavad: az gheimat-e close ta zamani ke gheimat be stop-e trade berasad, ya ta saat 17:00 New York-e rooz-e kari-e baad. Baraye trade-i ke ba SL baste shode, ta haman saat andaze gerefte mishavad va neshan midahad aya baad az stop be TP reside ("hunt"). Agar khasti adad ra khodet benevis (Enter); khali ya `auto` = adad-e khodkar.
Hame chiz dar `review.csv` zakhire mishavad.
v1.7 – adad-e 30 dar panel: khaneye kenar-e "Close 25% / Close 50%" ke adad-e 30 darad, darsad-e delkhah baraye dokmeye samt-e raast-esh ast. Hala dokme minevisad "Close 30%". Agar 40 benevisi va Enter bezani, dokme "Close 40%" mishavad va 40% az position-e entekhab-shode ra mibandad.
v1.7 – M30: sotoon-e jadid dar ARRAYS, va dar kandel-haye TF-e bala/paein (masalan rooye M15: M30 va M5).