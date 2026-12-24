#!/usr/bin/env python3
"""Two checks of build/mobile/EncoreApps16.dylib that a build does not do itself.

  compat_check.py lost OLD.dylib     Apple's names an earlier release provided and this build does not. Apps adapted with that
                                     release are bound to them, so the list has to be empty before a release.
  compat_check.py skipped APP...     Requirements that the apps implement for protocols iOS 16 has, but does not know that
                                     requirement of. Its runtime leaves them out without a word, so an app can lose what it
                                     says there (ShapeStyle.resolve(in:) was one) while no name is missing. APP is a folder
                                     with decrypted binaries.
"""
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import macho  # noqa: E402
import rewrite_app as ra  # noqa: E402

LIBRARY = Path(__file__).resolve().parent.parent / 'build/mobile/EncoreApps16.dylib'


def exports(path):
    lines = subprocess.run(['nm', '-gjU', str(path)], capture_output=True, text=True, check=True).stdout.splitlines()
    return {line.split(' (')[0] for line in lines if line.strip()}


def readable(names):
    out = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(names), capture_output=True, text=True).stdout
    return dict(zip(names, out.split('\n')))


def lost(old):
    ios = set().union(*(ra.ios16_exports(p) for p in ra.reexported_libraries(LIBRARY)))
    names = sorted(n for n in exports(old) - exports(LIBRARY) - ios if 'ncore' not in n)
    for name, text in readable(names).items():
        print(text[:200])
    print(len(names), 'names lost')
    return bool(names)


def skipped(folders):
    known = set()
    for stub in Path(ra.IOS16_TBDS).glob('*.tbd'):
        known |= ra.ios16_exports('/usr/lib/' + stub.name[:-4]) if stub.name.endswith('.dylib.tbd') else \
            ra.ios16_exports('/System/Library/Frameworks/%s.framework/%s' % (stub.stem, stub.stem))
    users = defaultdict(set)
    for folder in folders:
        for f in Path(folder).rglob('*'):
            if not f.is_file() or not macho.is_thin_arm64_macho(str(f)):
                continue
            try:
                entries = macho.parse_imports(f.read_bytes())['entries']
            except ValueError:
                continue
            for e in entries:
                n = e['name']
                if n.endswith(('Tq', 'Tl', 'Tn')) and n not in known and any(n[:i] + 'Mp' in known for i in range(5, len(n))):
                    users[n].add(f.name)
    for name, text in sorted(readable(sorted(users)).items(), key=lambda x: -len(users[x[0]])):
        print('%4d  %s' % (len(users[name]), text[:220]))
    return 0


if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[1] not in ('lost', 'skipped'):
        sys.exit(__doc__)
    sys.exit(lost(sys.argv[2]) if sys.argv[1] == 'lost' else skipped(sys.argv[2:]))
