# Repository memory - MT5Replay

## Layout
* `MT5Replay_v1.9/` - current EA (`MT5Replay.mq5` + `RP_*.mqh`). `MT5Replay_v1.8/` is the
  untouched backup: never edit it, never delete it.
* `Mt5replay rules new &old1.9.txt` - primary specification (Persian). `docs/strategy_rules_fa_v1.9.md`
  is only the fallback for requirements the primary does not cover.
* `docs/v1.9_implementation_report.md` - requirement-by-requirement record, conflicts, and the
  list of what could not be tested.

## Verification without MetaEditor
There is no MQL5 compiler in this sandbox. Every change must pass all three checkers:

```
python3 tools/mql5check.py MT5Replay_v1.9/MT5Replay.mq5   # syntax/identifier/arity audit
python3 tools/spec_check.py  MT5Replay_v1.9              # banned/renamed identifiers
python3 tools/panel_check.py MT5Replay_v1.9              # control wiring + spec 9.10 plan apply
```

* `tools/mql5check.py` keeps a table of MQL5 builtins; a *wrong* "unknown function" report means
  the builtin table is missing a real function (`StringToTime`, `FileReadArray`, ...), not that
  the code is wrong. Verify against the MQL5 reference before touching the code.
* The MQL5 rules the checkers cannot see: declare a function before use across modules
  (`#include` order matters, `RP_Common.mqh` carries the cross-module prototypes), MQL5 has no
  default arguments for structs, and `FileOpen` twice on one file in the same program is avoided.
* Runtime logic is verified by `RpSelfTest()` (PLAN > MANAGE > self-test) - ~95 assertions on
  plan defaults, model factors/R, REVIEW defaults, journal and review.csv column counts, the
  Covering Candle predicates and the DST transitions.

## Known environment blocker
MetaTrader 5/MetaEditor under Wine (`wine64 10.0`, portable install) stops on the modal box
"A debugger has been found running in your system" for `MetaEditor64.exe` and `terminal64.exe`.
Reproduced with `WINEDEBUG=-all`, no `TracerPid`, empty `LD_PRELOAD`, two fresh prefixes and
`GlobalFlag=0`. Evidence: `docs/evidence/metaeditor_wine_debugger_blocker.png`. Do not claim a
MetaEditor compile or an MT5 run happened here.
