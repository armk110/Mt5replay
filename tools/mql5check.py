#!/usr/bin/env python3
"""Offline static checker for the MT5Replay MQL5 sources.

No MQL5 compiler is available in this environment, so this performs the checks
that catch the mistakes a hand-written C-like port makes:

  * unbalanced braces / parentheses / brackets
  * missing #include files
  * duplicate function / struct / enum definitions
  * calls to functions with the wrong number of arguments
  * calls to functions that are neither defined nor a known MQL5 builtin
  * use of identifiers that are never declared (globals, locals, enums, defines)

Usage:  python3 tools/mql5check.py MT5Replay_v1.9/MT5Replay.mq5
"""
import os
import re
import sys

TYPE_WORDS = {
    'void', 'bool', 'char', 'uchar', 'short', 'ushort', 'int', 'uint', 'long',
    'ulong', 'float', 'double', 'string', 'color', 'datetime', 'struct', 'enum',
    'class', 'const', 'static', 'input', 'sinput', 'virtual', 'override', 'final',
    'template', 'typename', 'new', 'delete', 'return', 'if', 'else', 'for',
    'while', 'do', 'switch', 'case', 'default', 'break', 'continue', 'sizeof',
    'operator', 'public', 'private', 'protected', 'extern', 'true', 'false',
}

BUILTIN_FUNCS = {
    # constants / math
    'MathAbs', 'MathMax', 'MathMin', 'MathRound', 'MathFloor', 'MathCeil',
    'MathSqrt', 'MathPow', 'MathLog', 'MathExp', 'MathMod', 'MathRand',
    'MathSrand', 'MathArcsin', 'MathArccos', 'MathArctan', 'MathSin', 'MathCos',
    'MathTan', 'MathIsValidNumber', 'NormalizeDouble', 'fabs', 'fmax', 'fmin',
    # strings / conversion
    'StringFormat', 'StringLen', 'StringSubstr', 'StringFind', 'StringSplit',
    'StringReplace', 'StringTrimLeft', 'StringTrimRight', 'StringToUpper',
    'StringToLower', 'StringGetCharacter', 'StringSetCharacter', 'StringToDouble',
    'StringToInteger', 'StringConcatenate', 'StringTrim', 'StringInit',
    'IntegerToString', 'DoubleToString', 'TimeToString', 'CharToString',
    'StringToTime',
    'CharArrayToString', 'StringToCharArray', 'StringGetCharacter',
    'ColorToString', 'StringToColor', 'EnumToString', 'StringBufferLen',
    # arrays
    'ArrayResize', 'ArraySize', 'ArraySetAsSeries', 'ArrayCopy', 'ArrayFree',
    'ArrayInitialize', 'ArrayFill', 'ArraySort', 'ArrayMaximum', 'ArrayMinimum',
    'ArrayRange', 'ArrayRemove', 'ArrayInsert', 'ArrayBsearch', 'ArrayIsSeries',
    # time
    'TimeCurrent', 'TimeLocal', 'TimeGMT', 'TimeTradeServer', 'TimeToStruct',
    'StructToTime', 'TimeDay', 'TimeHour', 'TimeMinute', 'TimeSeconds',
    'TimeYear', 'TimeMonth', 'TimeDayOfWeek', 'TimeDayOfYear', 'TimeGMTOffset',
    # symbol / account
    'SymbolInfoDouble', 'SymbolInfoInteger', 'SymbolInfoString', 'SymbolInfoTick',
    'SymbolSelect', 'SymbolIsSynchronized', 'SymbolInfoSessionQuote',
    'AccountInfoDouble', 'AccountInfoInteger', 'AccountInfoString',
    # chart
    'ChartID', 'ChartSymbol', 'ChartPeriod', 'ChartRedraw', 'ChartSetInteger',
    'ChartGetInteger', 'ChartSetDouble', 'ChartGetDouble', 'ChartSetString',
    'ChartGetString', 'ChartFirst', 'ChartNext', 'ChartOpen', 'ChartClose',
    'ChartSetSymbolPeriod', 'ChartXYToTimePrice', 'ChartTimePriceToXY',
    'ChartNavigate', 'ChartWindowFind', 'ChartApplyTemplate', 'ChartSaveTemplate',
    'ChartIndicatorAdd', 'ChartIndicatorDelete', 'ChartIndicatorName',
    # objects
    'ObjectCreate', 'ObjectDelete', 'ObjectFind', 'ObjectSetInteger',
    'ObjectSetDouble', 'ObjectSetString', 'ObjectGetInteger', 'ObjectGetDouble',
    'ObjectGetString', 'ObjectGetTimeByValue', 'ObjectGetValueByTime',
    'ObjectMove', 'ObjectsDeleteAll', 'ObjectsTotal', 'ObjectName',
    'ObjectGetChartID', 'ObjectSetTime', 'ObjectGetType',
    # files
    'FileOpen', 'FileClose', 'FileWriteString', 'FileWrite', 'FileReadString',
    'FileReadNumber', 'FileIsEnding', 'FileIsLineEnding', 'FileSeek',
    'FileReadArray', 'FileWriteArray', 'FileReadStruct', 'FileWriteStruct',
    'FileSize', 'FileMove', 'FileCopy', 'FileDelete', 'FileIsExist',
    'FileFlush', 'FileTell', 'FileReadStruct', 'FileWriteStruct',
    'FolderCreate', 'FolderDelete',
    # events / timer
    'EventSetMillisecondTimer', 'EventSetTimer', 'EventKillTimer',
    # printing
    'Print', 'PrintFormat', 'Comment', 'Alert', 'PlaySound', 'SendNotification',
    'SendMail', 'ResetLastError', 'GetLastError', 'GetTickCount', 'GetTickCount64',
    'Sleep', 'TerminalInfoInteger', 'TerminalInfoString', 'TerminalInfoDouble',
    'MQLInfoInteger', 'MQLInfoString',
    # trading (unused but safe)
    'OrderSend', 'OrderCalcMargin', 'PositionSelect', 'PositionsTotal',
    'OrderSelect', 'OrdersTotal', 'HistorySelect',
    # text
    'TextSetFont', 'TextGetSize', 'TextOut',
    # calendar
    'CalendarValueHistory', 'CalendarEventById', 'CalendarCountryById',
    'CalendarEventHistory', 'CalendarValueById',
    # copy
    'CopyRates', 'CopyTicks', 'CopyTicksRange', 'CopyTime', 'CopyOpen',
    'CopyHigh', 'CopyLow', 'CopyClose', 'CopySpread', 'CopyBuffer',
    'Bars', 'SeriesInfoInteger', 'iATR', 'iClose', 'iHigh', 'iLow',
    'iMA', 'iRSI', 'iOpen', 'iTime', 'iBarShift', 'IndicatorCreate',
    'IndicatorRelease', 'PeriodSeconds', 'Period',
    # misc
    'ZeroMemory', 'CheckPointer', 'DebugBreak', 'EXPERT', 'TimeToStruct',
    'GetPointer', 'ColorToARGB',
    'CustomSymbolCreate', 'CustomSymbolDelete', 'CustomSymbolSetDouble',
    'CustomSymbolSetInteger', 'CustomSymbolSetString', 'CustomSymbolCustom',
    'CustomRatesDelete', 'CustomRatesReplace', 'CustomRatesUpdate',
    'CustomTicksAdd', 'CustomTicksDelete', 'CustomTicksReplace',
    'SymbolExist', 'SymbolName', 'SymbolsTotal', 'UninitializeReason',
    'CryptEncode', 'WebRequest', 'ResourceCreate', 'GlobalVariableSet',
    'GlobalVariableGet', 'GlobalVariableDel', 'SeriesInfoInteger',
    'COPY_TICKS_INFO', 'COPY_TICKS_TRADE', 'COPY_TICKS_ALL',
    'CopyRates', 'ObjectSetString',
}

BUILTIN_VARS = {
    '_Symbol', '_Period', '_Digits', '_Point', '_LastError', '_IsExpert',
    '_IsTesting', '_IsVisualMode', '_IsOptimization', '_RandomSeed', '_StopFlag',
    '_UninitReason', '_Point', '_AppliedTo', 'INVALID_HANDLE', 'WHOLE_ARRAY',
    'EMPTY_VALUE', 'DBL_MAX', 'DBL_MIN', 'INT_MAX', 'INT_MIN', 'UINT_MAX',
    'ULONG_MAX', 'LONG_MAX', 'CHAR_MAX', 'CHAR_MIN', 'M_PI', 'NULL', 'clrNONE',
    'INIT_SUCCEEDED', 'INIT_FAILED', 'INIT_PARAMETERS_INCORRECT',
    'REASON_CHARTCHANGE', 'REASON_CHARTCLOSE', 'REASON_PARAMETERS',
    'REASON_REMOVE', 'REASON_RECOMPILE', 'REASON_ACCOUNT', 'REASON_TEMPLATE',
    'REASON_INITFAILED', 'REASON_CLOSE', 'REASON_PROGRAM',
    'SERIES_LASTBAR_DATE', 'SERIES_SYNCHRONIZED', 'SERIES_BARS_COUNT',
    'SYMBOL_DIGITS', 'SYMBOL_POINT', 'SYMBOL_TRADE_TICK_VALUE',
    'SYMBOL_TRADE_TICK_SIZE', 'SYMBOL_TRADE_CONTRACT_SIZE',
    'SYMBOL_VOLUME_STEP', 'SYMBOL_VOLUME_MIN', 'SYMBOL_VOLUME_MAX',
    'SYMBOL_CURRENCY_BASE', 'SYMBOL_CURRENCY_PROFIT', 'SYMBOL_SPREAD',
    'SYMBOL_TRADE_STOPS_LEVEL', 'SYMBOL_FILLING_MODE', 'SYMBOL_VISIBLE',
    'SYMBOL_SELECT', 'SYMBOL_TRADE_TICK_VALUE_PROFIT', 'SYMBOL_PATH',
    'CHART_BRING_TO_TOP', 'CHART_SHOW_ASK_LINE', 'CHART_SHOW_BID_LINE',
    'CHART_SHIFT', 'CHART_AUTOSCROLL', 'CHART_EVENT_OBJECT_DELETE',
    'CHART_HEIGHT_IN_PIXELS', 'CHART_WIDTH_IN_PIXELS', 'CHART_PRICE_MAX',
    'CHART_PRICE_MIN', 'CHART_COLOR_BACKGROUND', 'CHART_SCALE',
    'CHART_FIRST_VISIBLE_BAR', 'CHART_SHIFT_SIZE', 'CHART_FOREGROUND',
    'CHARTEVENT_OBJECT_CLICK', 'CHARTEVENT_CLICK', 'CHARTEVENT_OBJECT_DRAG',
    'CHARTEVENT_CHART_CHANGE', 'CHARTEVENT_OBJECT_ENDEDIT',
    'CHARTEVENT_KEYDOWN', 'CHARTEVENT_MOUSE_MOVE',
    'OBJ_BUTTON', 'OBJ_EDIT', 'OBJ_LABEL', 'OBJ_RECTANGLE_LABEL',
    'OBJ_RECTANGLE', 'OBJ_TREND', 'OBJ_HLINE', 'OBJ_VLINE', 'OBJ_TEXT',
    'OBJ_ARROW', 'OBJ_LABEL',
    'OBJPROP_CORNER', 'OBJPROP_XDISTANCE', 'OBJPROP_YDISTANCE', 'OBJPROP_XSIZE',
    'OBJPROP_YSIZE', 'OBJPROP_FONT', 'OBJPROP_FONTSIZE', 'OBJPROP_TEXT',
    'OBJPROP_COLOR', 'OBJPROP_BGCOLOR', 'OBJPROP_BORDER_COLOR',
    'OBJPROP_BORDER_TYPE', 'OBJPROP_STATE', 'OBJPROP_SELECTABLE',
    'OBJPROP_SELECTED', 'OBJPROP_HIDDEN', 'OBJPROP_ZORDER', 'OBJPROP_PRICE',
    'OBJPROP_TIME', 'OBJPROP_STYLE', 'OBJPROP_WIDTH', 'OBJPROP_BACK',
    'OBJPROP_FILL', 'OBJPROP_RAY_RIGHT', 'OBJPROP_RAY_LEFT', 'OBJPROP_ANCHOR',
    'OBJPROP_TOOLTIP', 'OBJPROP_READONLY', 'OBJPROP_ALIGN', 'OBJPROP_ANGLE',
    'OBJPROP_SCALE', 'OBJPROP_LEVELS', 'OBJPROP_LEVELVALUE',
    'CORNER_LEFT_UPPER', 'CORNER_RIGHT_UPPER', 'CORNER_LEFT_LOWER',
    'CORNER_RIGHT_LOWER', 'ANCHOR_LEFT', 'ANCHOR_RIGHT', 'ANCHOR_TOP',
    'ANCHOR_BOTTOM', 'ANCHOR_LEFT_LOWER', 'ANCHOR_LEFT_UPPER',
    'ANCHOR_RIGHT_LOWER', 'ANCHOR_RIGHT_UPPER', 'ANCHOR_CENTER',
    'ALIGN_LEFT', 'ALIGN_CENTER', 'ALIGN_RIGHT',
    'BORDER_FLAT', 'BORDER_RAISED', 'BORDER_SUNKEN',
    'STYLE_SOLID', 'STYLE_DOT', 'STYLE_DASH', 'STYLE_DASHDOT',
    'STYLE_DASHDOTDOT', 'STYLE_DOUBLE',
    'FILE_READ', 'FILE_WRITE', 'FILE_TXT', 'FILE_ANSI', 'FILE_UNICODE',
    'FILE_CSV', 'FILE_BIN', 'FILE_SHARE_READ', 'FILE_SHARE_WRITE',
    'FILE_COMMON', 'FILE_REWRITE', 'FILE_APPEND', 'SEEK_END', 'SEEK_SET',
    'SEEK_CUR', 'FILE_END',
    'TIME_DATE', 'TIME_MINUTES', 'TIME_SECONDS', 'TIME_DATE_MINUTES',
    'PERIOD_CURRENT', 'PERIOD_M1', 'PERIOD_M2', 'PERIOD_M3', 'PERIOD_M4',
    'PERIOD_M5', 'PERIOD_M6', 'PERIOD_M10', 'PERIOD_M12', 'PERIOD_M15',
    'PERIOD_M20', 'PERIOD_M30', 'PERIOD_H1', 'PERIOD_H2', 'PERIOD_H3',
    'PERIOD_H4', 'PERIOD_H6', 'PERIOD_H8', 'PERIOD_H12', 'PERIOD_D1',
    'PERIOD_W1', 'PERIOD_MN1',
    'clrWhite', 'clrBlack', 'clrRed', 'clrGreen', 'clrBlue', 'clrYellow',
    'clrAqua', 'clrMagenta', 'clrGray', 'clrSilver', 'clrMaroon', 'clrOlive',
    'clrNavy', 'clrTeal', 'clrPurple', 'clrLime', 'clrGold', 'clrOrange',
    'clrPink', 'clrBrown', 'clrCyan', 'clrDarkOrange', 'clrHotPink',
    'clrDodgerBlue', 'clrMediumSeaGreen', 'clrIndianRed', 'clrKhaki',
    'clrTomato', 'clrSandyBrown', 'clrMediumOrchid', 'clrSlateBlue',
    'clrLightSeaGreen', 'clrMediumPurple', 'clrDeepSkyBlue', 'clrLimeGreen',
    'clrDarkSlateGray', 'clrDimGray', 'clrGainsboro', 'clrLightGray',
    'clrSteelBlue', 'clrRoyalBlue', 'clrSeaGreen', 'clrCrimson',
    'clrDarkRed', 'clrFireBrick', 'clrGoldenrod', 'clrDarkGoldenrod',
    'clrChocolate', 'clrPeru', 'clrSalmon', 'clrCoral', 'clrOrchid',
    'clrPlum', 'clrViolet', 'clrTurquoise', 'clrPowderBlue', 'clrSkyBlue',
    'clrCornflowerBlue', 'clrMidnightBlue', 'clrDarkBlue', 'clrDarkGreen',
    'clrDarkOliveGreen', 'clrDarkKhaki', 'clrBeige', 'clrIvory',
    'clrWheat', 'clrTan', 'clrRosyBrown', 'clrSienna', 'clrDarkCyan',
    'clrDarkMagenta', 'clrDarkViolet', 'clrBlueViolet', 'clrGreenYellow',
    'clrChartreuse', 'clrLawnGreen', 'clrPaleGreen', 'clrSpringGreen',
    'clrMediumSpringGreen', 'clrDarkTurquoise', 'clrLightCyan',
    'clrAliceBlue', 'clrGhostWhite', 'clrWhiteSmoke', 'clrHoneydew',
    'clrOldLace', 'clrLinen', 'clrSeashell', 'clrMistyRose', 'clrLavender',
    'clrThistle', 'clrSnow', 'clrFloralWhite', 'clrAzure', 'clrMintCream',
    'clrAntiqueWhite', 'clrBisque', 'clrBlanchedAlmond', 'clrBurlyWood',
    'clrNavajoWhite', 'clrMoccasin', 'clrPeachPuff', 'clrPapayaWhip',
    'clrLemonChiffon', 'clrLightGoldenrodYellow', 'clrLightYellow',
    'clrCornSilk', 'clrPaleGoldenrod', 'clrDarkSeaGreen',
    'clrLightGreen', 'clrPaleTurquoise', 'clrAquamarine',
    'clrMediumAquamarine', 'clrMediumTurquoise', 'clrLightSkyBlue',
    'clrLightSteelBlue', 'clrLightSlateGray', 'clrSlateGray',
    'ENUM_TIMEFRAMES', 'ENUM_LINE_STYLE', 'ENUM_ANCHOR_POINT', '_', 'group',
    'SERIES_FIRSTDATE', 'SERIES_SERVER_FIRSTDATE', 'TICK_FLAG_BID',
    'TICK_FLAG_ASK', 'TICK_FLAG_LAST', 'TICK_FLAG_VOLUME',
    'ENUM_OBJECT', 'ENUM_ALIGN_MODE', 'ENUM_BORDER_TYPE',
    'ENUM_ACCOUNT_INFO_DOUBLE', 'ENUM_SYMBOL_INFO_DOUBLE',
    'CHART_END', 'CHART_BEGIN', 'CHART_PRICE_FIRST', 'CHART_PRICE_LAST',
    'CHART_WINDOW_IS_VISIBLE', 'CHART_WINDOWS_TOTAL', 'CHART_VISIBLE_BARS',
    'CHART_IS_OBJECT', 'CHART_COMMENT', 'CHART_MODE', 'CHART_SCALEFIX',
    'CHART_COLOR_FOREGROUND', 'CHART_COLOR_GRID', 'CHART_COLOR_CANDLE_BULL',
    'CALENDAR_IMPORTANCE_HIGH', 'CALENDAR_IMPORTANCE_MODERATE',
    'CALENDAR_IMPORTANCE_LOW', 'CALENDAR_IMPORTANCE_NONE',
    'MqlRates', 'MqlTick', 'MqlDateTime', 'MqlCalendarValue',
    'MqlCalendarEvent', 'MqlCalendarCountry',
}

BUILTIN_STRUCTS = {'MqlCalendarCountry', 'MqlCalendarEvent', 'MqlCalendarValue',
                   'MqlDateTime', 'MqlRates', 'MqlTick', 'MqlCalendarUnit'}

MODIFIERS = {'const', 'static', 'input', 'sinput', 'extern', 'virtual',
             'override', 'final'}


def strip_comments(src):
    out = []
    i = 0
    n = len(src)
    state = None  # None, 'line', 'block', 'str'
    while i < n:
        c = src[i]
        nxt = src[i + 1] if i + 1 < n else ''
        if state is None:
            if c == '/' and nxt == '/':
                state = 'line'
                i += 2
                out.append('  ')
                continue
            if c == '/' and nxt == '*':
                state = 'block'
                i += 2
                out.append('  ')
                continue
            if c == '"':
                state = 'str'
                out.append(c)
                i += 1
                continue
            if c == "'":
                state = 'chr'
                out.append(c)
                i += 1
                continue
            out.append(c)
            i += 1
        elif state == 'line':
            if c == '\n':
                state = None
                out.append('\n')
            else:
                out.append(' ')
            i += 1
        elif state == 'block':
            if c == '*' and nxt == '/':
                state = None
                i += 2
                out.append('  ')
            else:
                out.append('\n' if c == '\n' else ' ')
                i += 1
        elif state == 'str':
            out.append(c)
            if c == '\\':
                if i + 1 < n:
                    out.append(nxt)
                    i += 2
                    continue
            elif c == '"':
                state = None
            i += 1
        elif state == 'chr':
            out.append(c)
            if c == '\\':
                if i + 1 < n:
                    out.append(nxt)
                    i += 2
                    continue
            elif c == "'":
                state = None
            i += 1
    return ''.join(out)


IDENT = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')


class Unit:
    def __init__(self):
        self.text = ''            # concatenated translation unit
        self.files = []           # (path, start_offset, end_offset)
        self.defines = {}
        self.enums = {}           # enum type -> [members]
        self.structs = {}         # struct name -> [members]
        self.globals = set()
        self.vartypes = {}
        self.funcs = {}           # name -> list of (nparams, nrequired, file, line)
        self.errors = []

    def err(self, msg):
        self.errors.append(msg)


def read_with_includes(path, unit, seen, depth=0):
    if depth > 20:
        unit.err('include depth too deep at ' + path)
        return ''
    src = open(path, encoding='utf-8', errors='replace').read()
    src = strip_comments(src)
    d = os.path.dirname(path)
    out = []
    pos = 0
    for m in re.finditer(r'^\s*#include\s+"([^"]+)"', src, re.M):
        out.append(src[pos:m.start()])
        inc = os.path.join(d, m.group(1))
        if not os.path.exists(inc):
            unit.err('%s: missing include %s' % (os.path.basename(path), m.group(1)))
            pos = m.end()
            continue
        out.append('\n')
        out.append(read_with_includes(inc, unit, seen, depth + 1))
        pos = m.end()
    out.append(src[pos:])
    return ''.join(out)


def normalize(text):
    """keep offsets: replace strings/chars with placeholders of equal length"""
    out = list(text)
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n:
                if text[j] == '\\':
                    j += 2
                    continue
                if text[j] == '"':
                    break
                j += 1
            for k in range(i + 1, min(j, n)):
                if out[k] != '\n':
                    out[k] = '\x01'
            i = j + 1
        elif c == "'":
            j = i + 1
            while j < n:
                if text[j] == '\\':
                    j += 2
                    continue
                if text[j] == "'":
                    break
                j += 1
            i = j + 1
        else:
            i += 1
    return ''.join(out)


def line_of(text, pos):
    return text.count('\n', 0, pos) + 1


def find_blocks(text, keyword):
    """yield (start_of_body, end_of_body, header_start) of keyword { ... }"""
    res = []
    for m in re.finditer(r'\b' + keyword + r'\b', text):
        b = text.find('{', m.end())
        if b < 0:
            continue
        # no ';' between keyword and '{'
        semi = text.find(';', m.end())
        if 0 <= semi < b:
            continue
        depth = 0
        j = b
        while j < len(text):
            if text[j] == '{':
                depth += 1
            elif text[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        res.append((b + 1, j, m.start()))
    return res


def parse(path):
    unit = Unit()
    unit.text = read_with_includes(path, unit, set())
    text = unit.text
    norm = normalize(text)

    # --- preprocessor defines
    for m in re.finditer(r'#define\s+([A-Za-z_][A-Za-z0-9_]*)(\([^)]*\))?', text):
        unit.defines[m.group(1)] = m.group(0)
    # blank out every preprocessor line (defines are recorded above)
    norm = re.sub(r'(?m)^[ \t]*#.*$', lambda m: ' ' * len(m.group(0)), norm)
    # colour literals C'r,g,b' are not declarations
    norm = re.sub(r"[CD]'[^']*'", lambda m: '\x01' * len(m.group(0)), norm)

    # --- enums
    for body_start, body_end, hdr in find_blocks(norm, 'enum'):
        head = text[max(0, hdr - 60):hdr]
        name_m = re.search(r'enum\s+([A-Za-z_][A-Za-z0-9_]*)', text[hdr:hdr + 80])
        members = []
        for mm in re.finditer(r'([A-Za-z_][A-Za-z0-9_]*)\s*(=|,|$)', text[body_start:body_end], re.M):
            members.append(mm.group(1))
        if name_m:
            unit.enums[name_m.group(1)] = members
        else:
            unit.enums.setdefault('', []).extend(members)

    # --- structs
    for body_start, body_end, hdr in find_blocks(norm, 'struct'):
        head = text[max(0, hdr - 60):hdr]
        name_m = re.search(r'struct\s+([A-Za-z_][A-Za-z0-9_]*)', text[hdr:hdr + 80])
        body = text[body_start:body_end]
        members = []
        for decl in body.split(';'):
            decl = decl.strip()
            if not decl:
                continue
            dm = re.search(r'([A-Za-z_][A-Za-z0-9_]*)\s*(\[[^\]]*\])?\s*$', decl)
            if dm:
                members.append(dm.group(1))
        if name_m:
            unit.structs[name_m.group(1)] = members

    # --- function definitions (brace at depth 0, header has parentheses)
    depth = 0
    i = 0
    n = len(norm)
    fn_spans = []
    while i < n:
        c = norm[i]
        if c == '{':
            depth += 1
        elif c == '}':
            depth -= 1
        elif depth == 0 and c == '(':
            # look back for the identifier
            j = i - 1
            while j >= 0 and norm[j] in ' \t\r\n':
                j -= 1
            end = j
            while j >= 0 and (norm[j].isalnum() or norm[j] == '_'):
                j -= 1
            name = norm[j + 1:end + 1]
            # closing paren
            k = i
            pdepth = 0
            while k < n:
                if norm[k] == '(':
                    pdepth += 1
                elif norm[k] == ')':
                    pdepth -= 1
                    if pdepth == 0:
                        break
                k += 1
            params = text[i + 1:k]
            after = norm[k + 1:k + 40]
            m2 = re.match(r'\s*(const\s*)?\{', after)
            if name and name not in TYPE_WORDS and m2:
                plist = split_args(params)
                for pdecl in plist:
                    pd = re.sub(r'\[[^\]]*\]', ' ', pdecl)
                    pd = pd.split('=')[0]
                    pm = re.findall(r'[A-Za-z_][A-Za-z0-9_]*', pd)
                    if len(pm) >= 2:
                        unit.globals.add(pm[-1])
                        unit.vartypes.setdefault(pm[-1], set()).add(pm[-2])
                required = sum(0 if '=' in p else 1 for p in plist if p.strip() != '' )
                total = len([p for p in plist if p.strip() != ''])
                if name in unit.funcs:
                    unit.err('duplicate function %s (line %d and %d)' %
                             (name, unit.funcs[name][0][3], line_of(norm, i)))
                unit.funcs.setdefault(name, []).append(
                    (total, required, os.path.basename(path), line_of(norm, i)))
                # body span
                b = norm.find('{', k)
                d2 = 0
                q = b
                while q < n:
                    if norm[q] == '{':
                        d2 += 1
                    elif norm[q] == '}':
                        d2 -= 1
                        if d2 == 0:
                            break
                    q += 1
                fn_spans.append((b + 1, q))
                i = k + 1
                continue
        i += 1

    # --- declarations of variables (globals + locals), heuristic but consistent
    decl_re = re.compile(
        r'(?:(?:^|[;{}()\n,])\s*)'
        r'((?:(?:const|static|input|sinput|extern)\s+)*[A-Za-z_][A-Za-z0-9_]*)\s+'
        r'([A-Za-z_][A-Za-z0-9_]*)\s*((?:\[[^\]]*\]\s*)*)(?==|;|,|\)|:)')
    def scan_declarators(pos):
        """add the names of ', name' declarators after the first one"""
        j = pos
        depth = 0
        while j < len(norm):
            c = norm[j]
            if c in '([{':
                depth += 1
            elif c in ')]}':
                if depth == 0:
                    return
                depth -= 1
            elif c == ';' and depth == 0:
                return
            elif c == ',' and depth == 0:
                mm = re.match(r',\s*([A-Za-z_][A-Za-z0-9_]*)\s*(?:\[[^\]]*\]\s*)*(?==|,|;|\))',
                              norm[j:])
                if mm:
                    unit.globals.add(mm.group(1))
                    j += mm.end()
                    continue
            j += 1

    for m in decl_re.finditer(norm):
        scan_declarators(m.end())
        typ = m.group(1).split()[-1]
        unit.vartypes.setdefault(m.group(2), set()).add(typ)
        if typ in {'return', 'if', 'else', 'for', 'while', 'switch', 'case',
                   'const', 'static', 'input', 'sinput', 'extern', 'void',
                   'new', 'delete', 'sizeof', 'operator', 'struct', 'enum'}:
            continue
        unit.globals.add(m.group(2))

    return unit, norm, fn_spans


def split_args(s):
    args = []
    depth = 0
    cur = ''
    for ch in s:
        if ch in '([{':
            depth += 1
        elif ch in ')]}':
            depth -= 1
        if ch == ',' and depth == 0:
            args.append(cur)
            cur = ''
        else:
            cur += ch
    if cur.strip():
        args.append(cur)
    return args


def check_calls(unit, norm):
    called = {}
    for m in re.finditer(r'([A-Za-z_][A-Za-z0-9_]*)\s*\(', norm):
        name = m.group(1)
        if name in TYPE_WORDS:
            continue
        # skip function definitions
        prev = norm[max(0, m.start() - 12):m.start()]
        if re.search(r'(void|bool|int|double|string|long|ulong|color|datetime|'
                     r'float|char|uint|short|ushort|uchar)\s+$', prev):
            continue
        # count args
        i = norm.find('(', m.start())
        depth = 0
        j = i
        while j < len(norm):
            if norm[j] == '(':
                depth += 1
            elif norm[j] == ')':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        raw = norm[i + 1:j]
        args = split_args(raw)
        nargs = len([a for a in args if a.strip() != ''])
        called.setdefault(name, []).append((nargs, line_of(norm, m.start())))
    for name, uses in sorted(called.items()):
        if name in unit.funcs:
            total, required, f, ln = unit.funcs[name][0]
            for nargs, line in uses:
                if not (required <= nargs <= total):
                    unit.err('line %d: %s() called with %d args, declared with %d..%d'
                             % (line, name, nargs, required, total))
        elif name in unit.enums or name in unit.structs or name in unit.defines:
            continue
        elif name in BUILTIN_FUNCS:
            continue
        else:
            for nargs, line in uses:
                unit.err('line %d: unknown function %s() (%d args)' % (line, name, nargs))


def check_balance(unit, norm):
    stack = []
    pairs = {')': '(', ']': '[', '}': '{'}
    for i, c in enumerate(norm):
        if c in '([{':
            stack.append((c, i))
        elif c in ')]}':
            if not stack:
                unit.err('line %d: unmatched %s' % (line_of(norm, i), c))
                return
            top, pos = stack.pop()
            if top != pairs[c]:
                unit.err('line %d: %s closes %s opened at line %d' %
                         (line_of(norm, i), c, top, line_of(norm, pos)))
                return
    if stack:
        c, pos = stack[0]
        unit.err('unclosed %s opened at line %d' % (c, line_of(norm, pos)))


def check_identifiers(unit, norm):
    known = set(unit.globals) | set(unit.defines) | set(unit.funcs) | \
        set(unit.structs) | set(unit.enums.keys()) | BUILTIN_VARS | TYPE_WORDS
    for members in unit.enums.values():
        known |= set(members)
    for members in unit.structs.values():
        known |= set(members)
    unknown = {}
    for m in re.finditer(r'(?<![\.\w])([A-Za-z_][A-Za-z0-9_]*)', norm):
        name = m.group(1)
        if name in known:
            continue
        if name.isupper():
            continue   # MQL5 constants / macros are upper case
        # skip if it is a call (already reported) or a struct member
        j = m.end()
        while j < len(norm) and norm[j] in ' \t':
            j += 1
        if j < len(norm) and norm[j] == '(':
            continue
        unknown.setdefault(name, []).append(line_of(norm, m.start()))
    for name, lines in sorted(unknown.items()):
        unit.err('undeclared identifier %s (lines %s)' %
                 (name, ','.join(str(x) for x in lines[:6])))


def check_members(unit, norm):
    for m in re.finditer(r'(?<![\w.])([A-Za-z_][A-Za-z0-9_]*)\s*(?:\[[^\]]*\])?\s*\.\s*([A-Za-z_][A-Za-z0-9_]*)', norm):
        var, member = m.group(1), m.group(2)
        types = unit.vartypes.get(var)
        if not types:
            continue
        if types & BUILTIN_STRUCTS:
            continue
        cand = [t for t in types if t in unit.structs]
        if not cand:
            continue
        if any(member in unit.structs[t] for t in cand):
            continue
        unit.err('line %d: %s.%s - struct %s has no member %s'
                 % (line_of(norm, m.start()), var, member, cand[0], member))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    unit, norm, spans = parse(path)
    check_balance(unit, norm)
    check_calls(unit, norm)
    check_identifiers(unit, norm)
    check_members(unit, norm)
    print('translation unit: %d chars, %d functions, %d structs, %d enums, %d defines'
          % (len(unit.text), len(unit.funcs), len(unit.structs),
             len(unit.enums), len(unit.defines)))
    if unit.errors:
        print('%d problem(s):' % len(unit.errors))
        for e in unit.errors:
            print('  ' + e)
        return 1
    print('static check OK')
    return 0


if __name__ == '__main__':
    sys.exit(main())
