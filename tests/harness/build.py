#!/usr/bin/env python3
"""Build and run the offline harness for MT5Replay v1.9.

The harness compiles the *real* sources (MT5Replay_v1.9/RP_*.mqh) against a small
MQL5 emulation layer (tests/harness/mql5_stub.h) and calls the Expert Advisor's own
self-test, RpSelfTest().  It exists because MetaTrader cannot run in CI without a
broker account: this runs the same assertions that PLAN > MANAGE > Self-test runs.

Only the MQL5 *declaration syntax* is rewritten, on a copy in build/:
  * `TYPE name[];`            -> `MqlArray<TYPE> name;`   (MQL5 dynamic array)
  * `C'r,g,b'`                -> `0xBBGGRRu`              (MQL5 colour literal)
Nothing else in the sources is touched, and the originals are never modified.

Usage: python3 tests/harness/build.py [--keep]
Exit code 0 = the harness compiled and every assertion passed.
"""
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SRC = os.path.join(ROOT, 'MT5Replay_v1.9')
BUILD = os.path.join(HERE, 'build')

# every module except RP_Panel.mqh (the GUI) - the same order as MT5Replay.mq5
MODULES = ['RP_ICT', 'RP_Sessions', 'RP_Common', 'RP_Plan', 'RP_Feed', 'RP_Trade',
           'RP_Analysis', 'RP_Journal', 'RP_Review', 'RP_State', 'RP_Draw',
           'RP_Extras', 'RP_Rules', 'RP_SelfTest']

ARRAY_RE = re.compile(r'^(\s*)([A-Za-z_]\w*)\s+((?:[A-Za-z_]\w*\s*\[\s*\]\s*,?\s*)+);', re.M)
COLOR_RE = re.compile(r"C'(\d{1,3}),(\d{1,3}),(\d{1,3})'")
DATE_RE = re.compile(r"D'(\d{4})\.(\d{1,2})\.(\d{1,2})(?:\s+(\d{1,2}):(\d{1,2}))?'")


def to_cpp_dates(text):
    import calendar
    def repl(m):
        y, mo, d = (int(m.group(i)) for i in (1, 2, 3))
        hh = int(m.group(4) or 0)
        mi = int(m.group(5) or 0)
        return '((datetime)%dLL)' % calendar.timegm((y, mo, d, hh, mi, 0, 0, 0, 0))
    return DATE_RE.sub(repl, text)


def to_cpp_array_decls(text):
    def repl(m):
        indent, type_, names = m.group(1), m.group(2), m.group(3)
        out = []
        for part in names.split(','):
            part = part.strip()
            if not part:
                continue
            name = part.replace('[', '').replace(']', '').strip()
            out.append('%sMqlArray<%s> %s;' % (indent, type_, name))
        return '\n'.join(out)
    return ARRAY_RE.sub(repl, text)


def to_cpp_colors(text):
    def repl(m):
        r, g, b = (int(m.group(i)) for i in (1, 2, 3))
        return '0x%06Xu' % ((b << 16) | (g << 8) | r)   # MQL5 colours are BGR
    return COLOR_RE.sub(repl, text)


FIXED_INIT_RE = re.compile(r'([A-Za-z_]\w*)\s+([A-Za-z_]\w*)\s*\[[^\]]*\]\s*=\s*\{(.*?)\}\s*;', re.S)
FIXED_RE = re.compile(r'^([ \t]*)([A-Za-z_]\w*)\s+([A-Za-z_]\w*)\s*\[([^\]]+)\]\s*;', re.M)
KEYWORDS = {'return', 'if', 'else', 'for', 'while', 'switch', 'case', 'sizeof', 'delete',
            'new', 'do', 'const', 'static', 'break', 'continue', 'void'}


def to_cpp_fixed_arrays(text):
    def rep_init(m):
        type_, name, body = m.group(1), m.group(2), m.group(3)
        return 'MqlArray<%s> %s=MkArr<%s>({%s});' % (type_, name, type_, body)

    def rep(m):
        indent, type_, name, size = m.group(1), m.group(2), m.group(3), m.group(4)
        if type_ in KEYWORDS or not re.match(r'^[\w\s*+()]+$', size):
            return m.group(0)
        return '%sMqlArray<%s> %s=MkResized<%s>(%s);' % (indent, type_, name, type_, size)
    text = FIXED_INIT_RE.sub(rep_init, text)
    return FIXED_RE.sub(rep, text)


ARRAY_PARAM_RE = re.compile(r'([A-Za-z_]\w*)\s*(const\s+)?&\s*([A-Za-z_]\w*)\s*\[\s*\]')


def to_cpp_array_params(text):
    return ARRAY_PARAM_RE.sub(lambda m: 'MqlArray<%s%s> &%s' % (m.group(2) or '', m.group(1), m.group(3)), text)


LIT_LEFT_RE = re.compile(r'"((?:[^"\\\n]|\\.)*)"\s*\+')
LIT_RIGHT_RE = re.compile(r'\+\s*"((?:[^"\\\n]|\\.)*)"')


TERNARY_LIT_RE = re.compile(r'\?\s*"((?:[^"\\\n]|\\.)*)"\s*:\s*"((?:[^"\\\n]|\\.)*)"')


def to_cpp_string_literals(text):
    text = LIT_LEFT_RE.sub(lambda m: 'string("%s")+' % m.group(1), text)
    text = LIT_RIGHT_RE.sub(lambda m: '+string("%s")' % m.group(1), text)
    text = TERNARY_LIT_RE.sub(lambda m: '? string("%s") : string("%s")' % (m.group(1), m.group(2)), text)
    return text


def transform(text):
    text = to_cpp_dates(text)
    text = to_cpp_string_literals(text)
    text = to_cpp_array_params(text)
    text = to_cpp_colors(text)
    text = to_cpp_fixed_arrays(text)
    return to_cpp_array_decls(text)


CPP_TYPE = {'int': 'int', 'double': 'double', 'bool': 'bool', 'string': 'string',
            'color': 'color', 'datetime': 'datetime'}


FUNC_RE = re.compile(r'^([A-Za-z_][A-Za-z0-9_*&\s<>]*?)\s+([A-Za-z_]\w*)\s*\(([^;{}]*)\)\s*(?:\{|$)', re.M)
DEFAULT_ARG_RE = re.compile(r'\s*=\s*[^,()]+')


def prototypes(module_texts):
    decls, seen = [], set()
    for text in module_texts:
        for m in FUNC_RE.finditer(text):
            ret, name, params = m.group(1).strip(), m.group(2), m.group(3)
            if ret in ('return', 'else', 'case', 'new', 'delete') or ret.endswith('.'):
                continue
            if name in seen or name in ('if', 'for', 'while', 'switch'):
                continue
            seen.add(name)
            params = DEFAULT_ARG_RE.sub('', params).strip()
            decls.append('%s %s(%s);' % (ret, name, params))
    return decls


def inputs_from_mq5(path):
    """Turn the EA's `input` lines into plain globals with the same defaults."""
    out = []
    with open(path, encoding='utf-8', errors='replace') as fh:
        for line in fh:
            m = re.match(r'\s*input\s+(?!group\b)([A-Za-z_]\w*)\s+([A-Za-z_]\w*)\s*=\s*(.+?);', line)
            if not m:
                continue
            type_, name, value = m.group(1), m.group(2), m.group(3).strip()
            value = to_cpp_colors(value)
            cpp = CPP_TYPE.get(type_, 'long long')      # every MQL5 enum becomes an integer
            if type_ == 'string':
                value = 'string(%s)' % value
            out.append('%s %s=%s;' % (cpp, name, value))
    return out


def main():
    keep = '--keep' in sys.argv
    if os.path.isdir(BUILD):
        shutil.rmtree(BUILD)
    os.makedirs(BUILD)

    for mod in MODULES:
        src = os.path.join(SRC, mod + '.mqh')
        with open(src, encoding='utf-8', errors='replace') as fh:
            text = fh.read()
        with open(os.path.join(BUILD, mod + '.mqh'), 'w', encoding='utf-8') as fh:
            fh.write(transform(text))

    inputs = inputs_from_mq5(os.path.join(SRC, 'MT5Replay.mq5'))

    structs = []
    seen_structs = set()
    for mod in MODULES:
        path = os.path.join(BUILD, mod + '.mqh')
        with open(path, encoding='utf-8') as fh:
            text = fh.read()
        pieces, out, i = [], list(text), 0
        while True:
            m = re.search(r'\bstruct\s+([A-Za-z_]\w*)\s*\{', text[i:])
            if not m:
                break
            name = m.group(1)
            start = i + m.start()
            brace = i + m.end() - 1
            depth = 0
            j = brace
            while j < len(text):
                if text[j] == '{':
                    depth += 1
                elif text[j] == '}':
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            end = j + 1
            while end < len(text) and text[end] in ' \t\r\n':
                end += 1
            if end < len(text) and text[end] == ';':
                end += 1
            body = text[start:end]
            if name not in seen_structs:
                seen_structs.add(name)
                structs.append(body)
            pieces.append(text[i:start])
            pieces.append('//--- struct %s is hoisted by build.py' % name)
            i = end
        pieces.append(text[i:])
        with open(path, 'w', encoding='utf-8') as fh:
            fh.write(''.join(pieces))

    module_texts = []
    for mod in MODULES:
        with open(os.path.join(BUILD, mod + '.mqh'), encoding='utf-8') as fh:
            module_texts.append(fh.read())
    protos = prototypes(module_texts)

    # MQL5 web colour names (clrDarkOrange, clrAqua, ...) used by the inputs
    body = '\n'.join(inputs)
    for mod in MODULES:
        with open(os.path.join(BUILD, mod + '.mqh'), encoding='utf-8') as fh:
            body += fh.read()
    colours = sorted(set(re.findall(r'\bclr[A-Z]\w*', body)))
    colour_defs = []
    for c in colours:
        h = abs(hash(c)) % 0xFFFFFF
        colour_defs.append('#define %s 0x%06Xu' % (c, h))
    decls = []
    assigns = []
    for line in inputs:
        type_, rest = line.split(' ', 1)
        name, value = rest.split('=', 1)
        decls.append('%s %s;' % (type_, name))
        assigns.append('   %s=%s;' % (name, value.rstrip(';')))

    main_cpp = ['// generated by tests/harness/build.py - do not edit',
                '#include "mql5_stub.h"',
                '',
                '//--- the EA inputs (declared before the modules that read them)',
                *decls,
                '',
                '',
                '//--- structs hoisted to the top (C++ needs the types before the prototypes)',
                *structs,
                '',
                '//--- prototypes: in MQL5 a function may be called before it is defined',
                *protos,
                *colour_defs,
                '']
    for mod in MODULES:
        main_cpp.append('#include "%s.mqh"' % mod)
    main_cpp.append('#include "extra_checks.h"')
    main_cpp.append('')
    main_cpp.append('void HarnessInputsInit()')
    main_cpp.append('  {')
    main_cpp.extend(assigns)
    main_cpp.append('  }')
    main_cpp += ['',
                 'int main()',
                 '  {',
                 '   HarnessInputsInit();',
                 '   Print("[HARNESS] MT5Replay v1.9 self-test, offline");',
                 '   int failed=RpSelfTest();',
                 '   Print("[HARNESS] ",IntegerToString(g_stPass)," passed, ",IntegerToString(g_stFail)," failed");',
                 '   int xfailed=HarnessExtraChecks();',
                 '   return ((failed+xfailed)==0 ? 0 : 1);',
                 '  }',
                 '']
    with open(os.path.join(BUILD, 'harness_main.cpp'), 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(main_cpp))

    exe = os.path.join(BUILD, 'selftest')
    cmd = ['g++', '-std=c++17', '-O0', '-g0', '-w', '-fpermissive',
           '-I', BUILD, '-I', HERE,
           os.path.join(BUILD, 'harness_main.cpp'),
           os.path.join(HERE, 'mql5_stub.cpp'),
           '-ffunction-sections', '-fdata-sections', '-Wl,--gc-sections',
           '-o', exe]
    print('[build] ' + ' '.join(cmd))
    rc = subprocess.call(cmd)
    if rc != 0:
        print('[build] compilation FAILED')
        return 2
    files_dir = os.path.join(HERE, 'harness_files')
    if os.path.isdir(files_dir):
        shutil.rmtree(files_dir)      # every run starts with an empty data folder
    os.makedirs(files_dir, exist_ok=True)
    print('[build] running the self-test')
    run = subprocess.run([exe], cwd=HERE, capture_output=True, text=True)
    sys.stdout.write(run.stdout)
    sys.stderr.write(run.stderr)
    if run.returncode == 0:
        print('[build] self-test PASSED')
    else:
        print('[build] self-test FAILED')
    if not keep:
        pass
    return 0 if run.returncode == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
