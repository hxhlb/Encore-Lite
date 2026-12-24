#!/usr/bin/env python3
"""Generate shims/mobile/NewerSelectors.inc: every Objective-C method the SDK's headers mark as added in iOS 16.1 to 18.

AppSelectorGaps.m answers them with zero where an object does not have them, so that an app that sends one without checking
goes on instead of ending with "unrecognized selector". Sorted, because it is searched.

    python3 scripts/gen_newer_selectors.py   # needs the macOS SDK with its iOSSupport frameworks
"""
import os
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'shims/mobile/NewerSelectors.inc'
SDK = Path(subprocess.check_output(['xcrun', '--show-sdk-path'], text=True).strip())
FROM, UNTIL = (16, 1), (19, 0)
AVAILABLE = re.compile(r'(?:API_AVAILABLE|NS_AVAILABLE_IOS|API_DEPRECATED(?:_WITH_REPLACEMENT)?|PK_API_AVAILABLE|WK_API_AVAILABLE)\s*\(.*?\bios\s*\(\s*(\d+)(?:\.(\d+))?')
LEVEL = re.compile(r'\b(?:NS|CF|API|UI)_\w*AVAILABLE_IOS\((\d+)[_.](\d+)\)')


def version(text):
    m = AVAILABLE.search(text) or LEVEL.search(text)
    return (int(m[1]), int(m[2] or 0)) if m else None


def newer(v):
    return v and FROM <= v < UNTIL


def strip(text):
    text = re.sub(r'/\*.*?\*/', ' ', text, flags=re.S)
    return re.sub(r'//[^\n]*', '', text)


def attributes_removed(text):
    # Availability and other macros, with their balanced parentheses.
    out, i = [], 0
    macro = re.compile(r'\b(?:[A-Z][A-Z0-9_]{3,}|__\w+__|__attribute__)\s*(\()?')
    while True:
        m = macro.search(text, i)
        if not m:
            return ''.join(out) + text[i:]
        out.append(text[i:m.start()])
        i = m.end()
        if m[1]:
            depth = 1
            while i < len(text) and depth:
                depth += {'(': 1, ')': -1}.get(text[i], 0)
                i += 1


def selectors(header):
    text = strip(header.read_text(errors='replace'))
    if 'ios(1' not in text and '_IOS(1' not in text:
        return
    for block in re.finditer(r'(?P<before>[^;}]{0,600}?)@(?:interface|protocol)\s+(?P<head>[^\n{;]*)(?P<body>.*?)@end', text, re.S):
        category = '(' in block['head'].split('<')[0]
        whole = version(block['before'].split('@end')[-1] + ' ' + block['head']) if category else None
        for item in re.finditer(r'(?:^|[;\n])\s*((?:[-+]\s*\(|@property).*?);', block['body'], re.S):
            declaration = item[1]
            v = version(declaration) or whole
            if not newer(v):
                continue
            plain = ' '.join(attributes_removed(declaration).split())
            if plain.startswith('@property'):
                m = re.match(r'@property\s*(?:\(([^)]*)\))?\s*(.*)$', plain)
                options, rest = m[1] or '', m[2]
                block_name = re.search(r'\(\s*\^\s*(?:_?\w+\s+)*(\w+)\s*\)', rest)
                name = block_name[1] if block_name else (re.findall(r'(\w+)\s*$', rest) or [None])[0]
                if not name:
                    continue
                getter = re.search(r'getter\s*=\s*(\w+)', options)
                yield getter[1] if getter else name
                if 'readonly' not in options:
                    setter = re.search(r'setter\s*=\s*([\w:]+)', options)
                    yield setter[1] if setter else 'set%s%s:' % (name[0].upper(), name[1:])
            else:
                rest = plain[plain.index('('):]
                depth = i = 0
                while i < len(rest):
                    depth += {'(': 1, ')': -1}.get(rest[i], 0)
                    i += 1
                    if not depth:
                        break
                rest = rest[i:]
                flat, depth = '', 0
                for ch in rest:
                    if ch == '(':
                        depth += 1
                    if not depth:
                        flat += ch
                    if ch == ')':
                        depth -= 1
                parts = re.findall(r'(\w+)?\s*:', flat)
                if parts:
                    yield ''.join((p or '') + ':' for p in parts)
                else:
                    m = re.match(r'\s*(\w+)', flat)
                    if m:
                        yield m[1]


def main():
    found = set()
    # WebKit is in the cryptex folder. EXTRA_SDK names an iPhoneOS SDK, for the frameworks a Mac does not have.
    extra = [Path(p) / 'System/Library/Frameworks' for p in os.environ.get('EXTRA_SDK', '').split(':') if p]
    for folder in (SDK / 'System/iOSSupport/System/Library/Frameworks', SDK / 'System/Library/Frameworks',
                   SDK / 'System/Cryptexes/OS/System/Library/Frameworks', *extra):
        for header in folder.rglob('*.h'):
            if any(p in header.parts for p in ('Matter.framework', 'AppKit.framework', 'Kernel.framework')):
                continue
            found |= {s for s in selectors(header) if s}
    # What an init returns has to be an object, and a factory's result is used: only the listed ones are known to be safe.
    known = set(re.findall(r'"([^"]+)"', (ROOT / 'shims/mobile/AppSelectorGaps.inc').read_text()))
    found = {s for s in found if not s.startswith(('init', '__'))} | known
    OUT.write_text('// Generated by scripts/gen_newer_selectors.py: methods added in iOS 16.1 to 18, sorted.\n'
                   + ''.join('    "%s",\n' % s for s in sorted(found, key=lambda s: s.encode())))
    print(len(found), 'selectors,', len(found - known), 'beyond the surveyed ones')


main()
