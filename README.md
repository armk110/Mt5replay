# Mt5replay

MT5 Replay Trading Simulator - an MQL5 Expert Advisor that replays history on a custom
symbol and simulates trading on it.

## Versions in this repository

| folder | state |
|---|---|
| `MT5Replay_v1.9/` | **current** - three entry models Normal / AGGR / V-AGGR, automatic execution + reminders, Covering Candle, CP here, Sharp Candle recorder, red news on the chart, REVIEW with default outcomes / Confirm / better entry, v1.9 journal and review CSV |
| `MT5Replay_v1.8/` | previous version, kept unchanged as the backup |

## Documents

* `Mt5replay rules new &old1.9.txt` - current specification (primary reference)
* `docs/strategy_rules_fa_v1.9.md` - the previous specification
* `docs/v1.9_implementation_report.md` - requirement-by-requirement implementation,
  verification results, conflicts and what was not tested
* `MT5Replay_v1.9/README.txt` - user manual of the current version

## Checks

```
python3 tools/mql5check.py MT5Replay_v1.9/MT5Replay.mq5
python3 tools/spec_check.py MT5Replay_v1.9
python3 tools/panel_check.py MT5Replay_v1.9
```

`mql5check.py` parses the whole translation unit (the .mq5 plus every include) and
reports unknown functions / identifiers / argument counts / unbalanced blocks;
`spec_check.py` asserts the tables, TF ranges and switches the specification fixes;
`panel_check.py` proves that every panel button reaches a handler, every tooltip points at
a real control and every edit box is read. All three are clean for v1.9.

Inside MetaTrader the same rules are checked again by the built-in self-test
(PLAN > MANAGE > "Self-test the tables and formulas", or `InpSelfTestOnStart=true`).

**The EA was not compiled in MetaEditor and not run in MetaTrader 5 here** (no MQL5
compiler in this environment). Press F7 once in MetaEditor before use.
