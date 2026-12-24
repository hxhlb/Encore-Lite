#!/usr/bin/env python3
"""Write shims/mobile/SymbolFallbacks.inc: for each system symbol newer than iOS 16.0 the nearest one iOS 16.0 has.

    build_symbol_fallbacks.py <name_availability.plist of iOS 16>

The newer names come from this Mac's CoreGlyphs. A name loses its badge, its shape and its last words until iOS 16 has it; what
is new altogether is in NEAREST. Names that are only renamed are in SymbolNames.inc."""
import collections
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAC = '/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/name_availability.plist'
SCRIPTS = set('ar hi he ja ko th zh rtl el ru bn gu kn ml mr or pa si ta te my km mni sat traditional'.split())
SHAPES = ('inverse', 'dashed', 'fill', 'circle', 'square', 'rectangle', 'slash')
NEAREST = dict(pair.split('=') for pair in '''
    accessibility=figure.wave; air=wind; airplaneseat=airplane; apple.books.pages=book; apple.classical.pages=music.note.list;
    apple.image.playground=photo; apple.intelligence=sparkles; apple.meditate=brain.head.profile; apple.podcasts.pages=mic;
    apple.writing.tools=pencil.and.outline; appwindow.swipe=macwindow; arcade.stick=gamecontroller; arrow.circlepath=arrow.triangle.2.circlepath;
    arrow.trianglehead.2=arrow.triangle.2.circlepath; arrow.trianglehead.bottomleft.capsulepath.clockwise=arrow.triangle.capsulepath;
    arrow.trianglehead.turn.up.right=arrow.turn.up.right; arrowkeys=dpad; arrowshape.down=arrow.down; arrowshape.up=arrow.up; audio.jack=cable.connector;
    australian.football=football; australiandollarsign=dollarsign; base.unit=cube; batteryblock=battery.100; beats=earbuds; beziercurve=scribble;
    blood.pressure.cuff=heart.text.square; bubble=bubble.left; bubble.and.pencil=square.and.pencil; cable.coaxial=cable.connector; carseat=car;
    cat=pawprint; characters.lowercase=textformat.abc; chart.dots.scatter=chart.xyaxis.line; chart.line.text.clipboard=chart.line.uptrend.xyaxis;
    chevron.compact.backward=chevron.compact.left; chevron.compact.forward=chevron.compact.right; chineseyuanrenminbisign=yensign; coat=tshirt;
    convertible.side=car; cup.and.heat.waves=cup.and.saucer; danishkronesign=banknote; degreesign=thermometer; digitalcrown=applewatch;
    distribute.horizontal=rectangle.split.3x1; distribute.vertical=rectangle.split.1x2; dog=pawprint; dot.crosshair=scope; dot.scope=scope;
    drone=airplane; duffle.bag=bag; earbud=earbuds; engine=car; environments=globe; eurozonesign=eurosign; ev.charger=bolt.car; ev.plug=bolt.car;
    field.of.view=camera; figure=person; figure.2=person.2; figure.child=person; figure.field.hockey=figure.hockey; figure.ice.hockey=figure.hockey;
    figure.ice.skating=figure.skating; figure.outdoor.rowing=figure.rower; figure.outdoor.soccer=figure.soccer; finder=folder; fire.extinguisher=flame;
    fireworks=sparkles; flashlight.off=flashlight.off.fill; flashlight.on=flashlight.on.fill; flashlight.slash=flashlight.off.fill; flask=testtube.2;
    fluid=drop; formfitting.gamecontroller=gamecontroller; gearshift=gearshape; graph.2d=chart.xyaxis.line; graph.3d=chart.xyaxis.line;
    guidepoint=signpost.right; gym.bag=bag; hand.palm.facing=hand.raised; hand.pinch=hand.point.up.left; hand.rays=hand.raised; handbag=bag;
    hanger=tshirt; hat=tshirt; hazardsign=exclamationmark.triangle; head.profile=person.crop.circle; headlight=car; headset=headphones;
    heat.element.windshield=car; heat.waves=thermometer.sun; helmet=shield; horn=speaker.wave.2; hydrogen=drop; inhaler=lungs;
    inset.filled=rectangle.split.2x1; jacket=tshirt; kph=speedometer; lane=road.lanes; laser.burst=burst; lb=scalemass; left=arrow.left; licenseplate=car;
    light.overhead=light.max; lightrail=tram; lightspectrum=waveform; lines.measurement.vertical=ruler; long.text.page.and.pencil=square.and.pencil;
    macbook=laptopcomputer; malaysianringgitsign=banknote; matter.logo=homekit; mecca=location; moonrise=moon; moonset=moon; moped=scooter;
    motorcycle=scooter; mountain.2=photo; movieclapper=film; mph=speedometer; mug=cup.and.saucer; music.pages=music.note.list;
    norwegiankronesign=banknote; oilcan=drop; opticid=eye; paint.bucket.classic=paintbrush; peruviansolessign=banknote; pet.carrier=pawprint;
    pi=x.squareroot; pickup.side=car; point.bottomleft=point.topleft.down.curvedto.point.bottomright.up;
    point.forward.to.point.capsulepath=point.topleft.down.curvedto.point.bottomright.up; point.topright=point.topleft.down.curvedto.point.bottomright.up;
    polishzlotysign=banknote; powercord=powerplug; powermeter=gauge; progress.indicator=hourglass; rainbow=cloud.sun.rain; receipt=doc.plaintext;
    right=arrow.right; righttriangle=triangle; ring=circle; road.lane=road.lanes; robotic.vacuum=wind; rugbyball=football; service.dog=pawprint;
    shoe=figure.walk; signpost=signpost.right; singaporedollarsign=dollarsign; siri=waveform; skateboard=figure.skating; skis=figure.skiing.downhill;
    slider.horizontal.2=slider.horizontal.3; slider.horizontal.below=slider.horizontal.3; smartphone=iphone; snowboard=figure.snowboarding; sos=phone;
    spatial.capture=viewfinder; spoon.serving=fork.knife; squareroot=x.squareroot; steeringwheel=car; storefront=bag; stroke.line.diagonal=line.diagonal;
    stroller=figure.and.child.holdinghands; sun.lefthalf=circle.lefthalf.filled; sun.rain=cloud.sun.rain; sun.righthalf=circle.righthalf.filled;
    sun.snow=cloud.snow; sunglasses=eyeglasses; surfboard=figure.surfing; suv.side=car; swedishkronasign=banknote; swiftdata=externaldrive;
    swirl=circle.righthalf.filled; tachometer=speedometer; taillight.fog=car; text=text.alignleft; text.below.folder=folder;
    text.line.2.summary=text.alignleft; text.line.3.summary=text.alignleft; text.line.magnify=doc.text.magnifyingglass; tire=car; tirepressure=car;
    translate=character.bubble; tree=leaf; triangleshape=triangle; truck.pickup.side=car; vision.pro=eyeglasses; visionpro=eyeglasses;
    voiceover=speaker.wave.2; wallet.bifold=creditcard; wallet.sensor=creditcard; wand.and.outline=wand.and.stars; warninglight=light.beacon.max;
    watch.analog=applewatch; waterbottle=drop; wave.3.down=water.waves; wave.3.up=water.waves; wheelchair=figure.roll; widget=square.grid.2x2;
    windshield=car; yieldsign=exclamationmark.triangle
'''.replace('\n', ' ').split('; ') for pair in [pair.strip()])
NEAREST.update({f'{i}.calendar': 'calendar' for i in range(1, 32)})
NEAREST.update({f'{i}.lane': 'road.lanes' for i in range(1, 13)})


def simpler(name):
    """The name and simpler ones, nearest first."""
    seen, queue = set(), collections.deque([tuple(name.split('.'))])
    while queue:
        parts = queue.popleft()
        if not parts or parts in seen:
            continue
        seen.add(parts)
        yield '.'.join(parts)
        if 'badge' in parts:
            i = parts.index('badge')
            queue.extend([parts[:i] + (('fill',) if parts[-1] == 'fill' else ()), parts[:i]])
        for shape in SHAPES:
            queue.extend(parts[:i] + parts[i + 1:] for i in range(len(parts) - 1, 0, -1) if parts[i] == shape)
        if len(parts) > 1 and parts[-1] != 'fill':
            queue.append(parts[:-1])


def main():
    phone, mac = (plistlib.load(open(path, 'rb')) for path in (sys.argv[1], MAC))
    release = lambda table, name: tuple(map(int, table['year_to_release'][table['symbols'][name]]['iOS'].split('.')))
    old = {name for name in phone['symbols'] if release(phone, name) <= (16, 0)}
    renamed = dict(re.findall(r'\{"([^"]+)", "([^"]+)"\}', (ROOT / 'shims/mobile/SymbolNames.inc').read_text()))
    keys, pairs = sorted(NEAREST, key=len, reverse=True), []
    for name in sorted(mac['symbols'], key=str.encode):
        if name in old or name in renamed or SCRIPTS & set(name.split('.')):
            continue
        names = list(simpler(name))
        found = next((renamed.get(n, n) for n in names if n in old or n in renamed), None)
        if not found:
            key, start = next(((k, n) for n in names for k in keys if n == k or n.startswith(k + '.')), (None, None))
            found = key and next((n for n in simpler(NEAREST[key] + start[len(key):]) if n in old), None)
        if found:
            pairs.append((name, found))
    text, offsets, size = [], [], 0
    for name, found in pairs:
        offsets.append(size)
        text.append(f'    "{name}\\0{found}\\0"')
        size += len(name) + len(found) + 2
    out = ROOT / 'shims/mobile/SymbolFallbacks.inc'
    out.write_text('// Generated by scripts/build_symbol_fallbacks.py: a symbol iOS 16.0 lacks, then the nearest one it has.\n'
                   'static const char EncoreFallbackText[] =\n' + '\n'.join(text) + ';\n'
                   'static const uint32_t EncoreFallbacks[] = {\n    ' +
                   ',\n    '.join(', '.join(map(str, offsets[i:i + 20])) for i in range(0, len(offsets), 20)) + '\n};\n')
    print(len(pairs), 'symbols,', size, 'bytes')


if __name__ == '__main__':
    main()
