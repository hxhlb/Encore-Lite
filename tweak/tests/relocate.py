#!/usr/bin/env python3
"""Check the rootful form of rewritten apps: the libraries that would belong in /System are loaded from /usr/lib/encore-lite.

  relocate.py [bundle id ...]

Rewrites each app as before 0.3.2 and with --relocate. Only the paths of those libraries may differ. Rewriting an app that was patched
either way must give the same as patching it now. Needs the package built (tweak/build.py).
"""
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from embed_macho import commands  # noqa: E402
from parity_macho import APPS, COMPAT_LIB, DATA, ROOT, TOOL, findings, ra  # noqa: E402

MOVED = {'/System/Library/Frameworks/%s.framework/%s' % (n, n): '/usr/lib/encore-lite/' + n for n in ('ImagePlayground', 'ContactProvider')}


def machos(folder):
    return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob('*') if p.is_file() and p.read_bytes()[:4] == b'\xcf\xfa\xed\xfe'}


def names(data):
    return [c[2] for c in commands(data)[0] if isinstance(c, tuple)]


def check(identifier):
    work = ROOT / 'local/rewrite' / identifier
    app = next((work / 'decrypted/Payload').glob('*.app'))
    bad = []
    with tempfile.TemporaryDirectory() as folder:
        d = Path(folder)
        (d / 'findings.tsv').write_text(findings(work)[3])
        common = [DATA, COMPAT_LIB, '--tbds', ra.IOS16_TBDS, '--findings', d / 'findings.tsv']

        def rewrite(source, out, *more):
            subprocess.run([TOOL, 'rewrite', source, d / out, *common, *more], check=True, stdout=subprocess.DEVNULL)
            return machos(d / out)
        old, new = rewrite(app, 'old'), rewrite(app, 'new', '--relocate', 'yes')
        count = 0
        for rel, data in new.items():
            before = old.get(rel) or (app / rel).read_bytes()
            count += any(n in MOVED for n in names(before))
            if any(n in MOVED for n in names(data)) or [MOVED.get(n, n) for n in names(before)] != names(data):
                bad.append(rel + ': paths')
            a, b = (commands(x) for x in (before, data))
            first = a[2]
            if b[1] > first or before[first:] != data[first:] or [c[:2] if isinstance(c, tuple) else c for c in a[0]] != [c[:2] if isinstance(c, tuple) else c for c in b[0]]:
                bad.append(rel + ': more than paths')
        bad += [rel + ': left out' for rel in set(old) - set(new)]
        for start, made in (('old', old), ('new', new)):
            patched = d / ('app-' + start)
            subprocess.run(['cp', '-Rc', app, patched], check=True)
            shutil.copytree(d / start, patched, dirs_exist_ok=True)
            again = rewrite(patched, 'again-' + start, '--again', 'yes', '--relocate', 'yes')
            for rel, data in new.items():
                if names(again.get(rel, made.get(rel, b'') or (patched / rel).read_bytes())) != names(data):
                    bad.append('%s: updating from %s' % (rel, start))
    return identifier, len(new), count, bad


if __name__ == '__main__':
    failed = 0
    with ProcessPoolExecutor(6) as pool:
        for identifier, files, count, bad in pool.map(check, sys.argv[1:] or APPS):
            print('%-34s %3d binaries, %d load a moved library, wrong: %s' % (identifier, files, count, bad[:4] or 'none'), flush=True)
            failed += bool(bad)
    sys.exit(bool(failed))
