# Repository memory - MT5Replay

## Layout
* `MT5Replay_v1.9/` - current EA (`MT5Replay.mq5` + `RP_*.mqh`). `MT5Replay_v1.8/` is the
  untouched backup: never edit it, never delete it.
* `Mt5replay rules new &old1.9.txt` - primary specification (Persian). `docs/strategy_rules_fa_v1.9.md`
  is only the fallback for requirements the primary does not cover.
* `docs/v1.9_implementation_report.md` - requirement-by-requirement record, conflicts, and the
  list of what could not be tested.

## Verification
`MT5Replay_v1.9/` is compiled and run for real on a Windows runner; the sandbox itself has
no MQL5 compiler. Push to `mt5replay-v1.9-final` and `.github/workflows/mql5-compile.yml`
does everything:

| job | what it proves |
|---|---|
| `compile` | `MetaEditor64 /portable /compile` on the EA: must print `0 errors, 0 warnings` |
| `mt5-runtime` | `terminal64.exe` runs the generated `RP_SelfTestRun` script: `RpSelfTest()` inside MT5 must print `failed=0` |
| `selftest` | `tests/harness` compiles the same `RP_*.mqh` as C++ and runs the self-test + functional checks on Linux |
| `mt5-tester` | tries a Strategy Tester run; MT5 refuses without a broker account (reports only) |

Locally, every change must still pass:

```
python3 tools/mql5check.py MT5Replay_v1.9/MT5Replay.mq5   # syntax/identifier/arity audit
python3 tools/spec_check.py  MT5Replay_v1.9              # banned/renamed identifiers
python3 tools/panel_check.py MT5Replay_v1.9              # control wiring + spec 9.10 plan apply
python3 tests/harness/build.py                           # runs RpSelfTest() + 28 functional checks
```

* `tools/mql5check.py` keeps a table of MQL5 builtins; a *wrong* "unknown function" report means
  the builtin table is missing a real function (`StringToTime`, `FileReadArray`, ...), not that
  the code is wrong. Verify against the MQL5 reference before touching the code.
* `tests/harness` is a real compiler for the modules: it translates the MQL5 sources to C++
  (`to_cpp_*` helpers in `build.py`, stubs in `mql5_stub.h`) and links them. It catches what
  MetaEditor catches (types, missing members, arity) *and* runs the code. `extra_checks.h`
  holds the functional checks (plan save/load, CSV writers, torn tail, atomic save, sessions).
  The GUI (`RP_Panel.mqh`, `RP_Draw.mqh`) and `OnTick` are not part of it.
* `RpSelfTest()` is the in-terminal suite: 91 assertions on plan defaults, model factors/R,
  REVIEW defaults, journal and review.csv column counts, the Covering Candle predicates and
  the DST transitions. Assertion call sites: 92; one sits behind `ArraySize(g_closed)>0` and
  only runs after a trade has closed.
* The MQL5 rules the checkers cannot see: declare a function before use across modules
  (`#include` order matters, `RP_Common.mqh` carries the cross-module prototypes), MQL5 has no
  default arguments for structs, and `FileOpen` twice on one file in the same program is avoided.

## Wine is not a way to compile
MetaTrader 5/MetaEditor under Wine (`wine64 10.0`, portable install) stops on the modal box
"A debugger has been found running in your system" for `MetaEditor64.exe` and `terminal64.exe`,
with `WINEDEBUG=-all`, no `TracerPid`, empty `LD_PRELOAD`, two fresh prefixes and `GlobalFlag=0`.
Evidence: `docs/evidence/metaeditor_wine_debugger_blocker.png`. Use the Windows runner instead.
