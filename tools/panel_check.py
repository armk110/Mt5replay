#!/usr/bin/env python3
"""Static audit of the MT5Replay panel wiring.

Checks, without MetaEditor:

  * every button created with a literal id is handled in HandleButton()
    (`id=="NAME"` or a prefix test `StringFind(id,"PRE")==0` with NAME
    starting with PRE)
  * every handler prefix matches a created button id or a dynamic id family
  * every tooltip points at a created control (or a dynamic family)
  * every edit box with a literal id is read somewhere (ReadEdit / ENDEDIT)

Ids built from variables (`PBtnId(g,s,6)`, `"ACELL"+...`, `"TREM"+...`) are
dynamic families: they are detected from the literal prefix that is
concatenated inside the create call and reported separately, because they
cannot be resolved by a static check.

Usage:  python3 tools/panel_check.py MT5Replay_v1.9 [MT5Replay.mq5]
Exit code 0 = every statically known control is wired.
"""
import os
import re
import sys

CREATE_RE = re.compile(r'\b(PBtn|PEdit|PToggle|PLabel|PRect)\s*\(\s*"([A-Za-z0-9_]+)"')
DYN_RE = re.compile(r'\b(PBtn|PEdit|PToggle|PLabel)\s*\(\s*"([A-Za-z0-9_]+)"\s*\+')
# any literal that is concatenated somewhere (id builders such as PBtnId return "PS"+...)
CONCAT_RE = re.compile(r'"([A-Za-z0-9_]+)"\s*\+')
TIP_RE = re.compile(r'\bPTip\s*\(\s*"([A-Za-z0-9_]+)"\s*[,)]')
TIP_DYN_RE = re.compile(r'\bPTip\s*\(\s*"([A-Za-z0-9_]+)"\s*\+')
EXACT_RE = re.compile(r'\bid\s*==\s*"([A-Za-z0-9_]+)"')
PREFIX_RE = re.compile(r'StringFind\s*\(\s*id\s*,\s*"([A-Za-z0-9_]+)"\s*\)\s*==\s*0')


def handler_body(src):
    m = re.search(r'\nbool\s+HandleButton\s*\([^)]*\)\s*\n?\s*\{', src)
    if not m:
        return ''
    start = src.index('{', m.start())
    depth = 0
    for i in range(start, len(src)):
        if src[i] == '{':
            depth += 1
        elif src[i] == '}':
            depth -= 1
            if depth == 0:
                return src[start:i]
    return src[start:]


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else 'MT5Replay_v1.9'
    main_file = sys.argv[2] if len(sys.argv) > 2 else 'MT5Replay.mq5'
    paths = [os.path.join(folder, 'RP_Panel.mqh'), os.path.join(folder, main_file)]
    src = ''
    for p in paths:
        with open(p, encoding='utf-8', errors='replace') as fh:
            src += fh.read() + '\n'

    body = handler_body(src)
    if not body:
        print('panel_check: HandleButton() not found')
        return 2

    buttons, edits, others = [], [], []
    for kind, name in CREATE_RE.findall(src):
        if kind == 'PBtn' and name not in buttons:
            buttons.append(name)
        elif kind == 'PEdit' and name not in edits:
            edits.append(name)
        elif kind not in ('PBtn', 'PEdit') and name not in others:
            others.append(name)

    dyn = sorted({m.group(2) for m in DYN_RE.finditer(src)} |
                 {m.group(1) for m in CONCAT_RE.finditer(src)})
    exact = set(EXACT_RE.findall(body))
    prefixes = PREFIX_RE.findall(body)

    problems = []

    def is_dynamic(name):
        return any(name.startswith(d) for d in dyn)

    for name in buttons:
        if name in exact or any(name.startswith(p) for p in prefixes):
            continue
        if is_dynamic(name):
            continue
        problems.append('button %-14s is created but never handled in HandleButton()' % name)

    for p in prefixes:
        if any(n.startswith(p) for n in buttons) or any(d.startswith(p) for d in dyn):
            continue
        problems.append('handler prefix "%-8s" matches no created button id' % p)

    tip_dyn = {m.group(1) for m in TIP_DYN_RE.finditer(src)}
    tips = TIP_RE.findall(src)
    for t in tips:
        short = t
        for pre in ('RP_B_', 'RP_E_', 'RP_T_', 'RP_A_', 'RP_P_', 'RP_L_'):
            if short.startswith(pre):
                short = short[len(pre):]
                break
        if short in buttons or short in edits or short in others:
            continue
        if any(short.startswith(d) for d in dyn) or any(short.startswith(d) for d in tip_dyn):
            continue
        problems.append('tooltip %-18s points at no created control' % t)

    for e in edits:
        # the id is used by ReadEdit("<id>") or by an ENDEDIT test on "RP_E_<id>"
        uses = len(re.findall(r'"%s"' % re.escape(e), src)) + len(re.findall(r'"RP_E_%s"' % re.escape(e), src))
        if uses < 2:
            problems.append('edit box %-14s is created but never read' % e)

    print('panel check: %s' % os.path.join(folder, 'RP_Panel.mqh'))
    print('  literal buttons           : %d' % len(buttons))
    print('  literal edit boxes        : %d' % len(edits))
    print('  other literal controls    : %d' % len(others))
    print('  dynamic id families       : %s' % (', '.join(dyn) if dyn else '-'))
    print('  handler branches exact    : %d' % len(exact))
    print('  handler branches prefix   : %d' % len(prefixes))
    print('  tooltips                  : %d' % len(tips))
    if problems:
        print('\n'.join('  ERROR: ' + p for p in problems))
        print('panel check FAILED (%d problems)' % len(problems))
        return 1
    print('panel check OK')
    return 0


if __name__ == '__main__':
    sys.exit(main())
