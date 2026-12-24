#!/usr/bin/env python3
"""What apps would miss on an earlier iOS 16 than the test phone's: names the newer system exports and the older one does not.

  older_gaps.py OLDER_CACHE FOLDER...

OLDER_CACHE is the main file of that version's shared cache (dyld_shared_cache_arm64e, in the system cryptex of an IPSW), FOLDER has
decrypted or adapted apps. Names our library provides are left out. A strong import that is left is a call to address 0 there: Grok
stopped at launch on iOS 16.0 with one, because only the apps at hand had been looked at. Look at every app a report is about.
"""
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / 'scripts'), str(ROOT / 'scripts/modern/relink27')]
import dsc  # noqa: E402
import macho  # noqa: E402

NEWER = ROOT / 'build/ios16-cache/dyld_shared_cache_arm64'
LIBRARY = ROOT / 'build/mobile/EncoreApps16.dylib'


def exports(cache):
    c = dsc.Cache(str(cache))
    return {n: p.rsplit('/', 1)[-1] for p in c.by_path for n in c.by_path[p].exports()
            if p.startswith(('/System/Library/Frameworks/', '/usr/lib/')) or p.endswith('/ActivityKit')}


def imports(path):
    try:
        return path, [(e['name'], e['weak'], e['libpath'] or '') for e in macho.parse_imports(Path(path).read_bytes())['entries']]
    except ValueError:      # no chained fixups
        return path, []


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    files = [str(p) for folder in sys.argv[2:] for p in Path(folder).rglob('*') if p.is_file() and macho.is_thin_arm64_macho(str(p))]
    with ProcessPoolExecutor(5) as pool:
        older, newer = pool.map(exports, [sys.argv[1], NEWER])
        found = {}
        for path, names in pool.map(imports, files, chunksize=8):
            for name, weak, library in names:
                if library.startswith(('/System/', '/usr/lib/')) and name in newer and name not in older:
                    found.setdefault((name, bool(weak)), set()).add(Path(path).name)
    ours = {line.split(' (')[0] for line in subprocess.run(['nm', '-gjU', str(LIBRARY)], capture_output=True, text=True).stdout.splitlines()}
    left = sorted((weak, newer[name], name, apps) for (name, weak), apps in found.items() if name not in ours)
    text = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(x[2] for x in left), capture_output=True, text=True).stdout.split('\n')
    for (weak, library, _name, apps), line in zip(left, text):
        print('%-7s %-24s %s  [%s]' % ('checked' if weak else 'STRONG', library, line[:170], ', '.join(sorted(apps)[:4])))
    print(sum(not x[0] for x in left), 'strong,', sum(x[0] for x in left), 'that the apps check for')


if __name__ == '__main__':
    main()
