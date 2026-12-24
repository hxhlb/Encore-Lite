"""Writes out what Apple's @Model macro adds to a class, for the tests: the command line tools have no SwiftData macros.
usage: expand.py in.swift > out.swift        (one property per line; #Predicate is not handled)"""
import re
import sys

lines, out, model = open(sys.argv[1]).read().split('\n'), [], None
for line in lines:
    start = re.match(r'(\s*)@Model\s+(.*class\s+(\w+))\s*\{', line)
    if start:
        model = dict(name=start[3], indent=start[1], props=[])
        out.append('%s%s: SwiftData.PersistentModel, Observation.Observable {' % (start[1], start[2]))
        continue
    if model and line.startswith(model['indent'] + '}'):
        n = model['name']
        out.append('''    private var _$backingData: any SwiftData.BackingData<%(n)s> = %(n)s.createBackingData()
    var persistentBackingData: any SwiftData.BackingData<%(n)s> { get { _$backingData } set { _$backingData = newValue } }
    static var schemaMetadata: [SwiftData.Schema.PropertyMetadata] {
        return [%(m)s]
    }
    required init(backingData: any SwiftData.BackingData<%(n)s>) {
%(i)s
        self.persistentBackingData = backingData
    }
    private let _$observationRegistrar = Observation.ObservationRegistrar()
    struct _SwiftDataNoType {}
}''' % dict(n=n, i='\n'.join('        __%s = _SwiftDataNoType()' % p[0] for p in model['props']),
            m=', '.join(model.get('extra', []) + ['SwiftData.Schema.PropertyMetadata(name: "%s", keypath: \\%s.%s, defaultValue: %s, metadata: %s)' % (p[0], n, p[0], p[1], p[2]) for p in model['props']])))
        model = None
        continue
    if model:
        extra = re.match(r'\s*#(Unique|Index)<\w+>\((.*)\)\s*$', line)
        if extra:
            model.setdefault('extra', []).append('SwiftData.Schema.PropertyMetadata(name: "", keypath: \\%s.persistentModelID, defaultValue: nil, metadata: SwiftData.Schema.%s<%s>(%s))' % (model['name'], extra[1], model['name'], extra[2]))
            continue
        prop = re.match(r'\s*(?:@(Attribute|Relationship)(\(.*?\))?\s+)?var (\w+): ([^={]+?)(?:\s*=\s*(.+))?$', line)
        if prop:
            kind, args, name, kind_, value = prop.groups()
            meta = 'SwiftData.Schema.%s%s' % (kind, args or '()') if kind else 'nil'
            model['props'].append((name, value or 'nil', meta))
            transform = 'Transformable' if meta and 'transformable' in meta else ''
            get, put = ('getTransformableValue', 'setTransformableValue') if transform else ('getValue', 'setValue')
            out.append('''    var %(n)s: %(t)s%(v)s {
        @storageRestrictions(accesses: _$backingData, initializes: __%(n)s)
        init(initialValue) { _$backingData.%(p)s(forKey: \\.%(n)s, to: initialValue); __%(n)s = _SwiftDataNoType() }
        get { _$observationRegistrar.access(self, keyPath: \\.%(n)s); return self.%(g)s(forKey: \\.%(n)s) }
        set { _$observationRegistrar.withMutation(of: self, keyPath: \\.%(n)s) { self.%(p)s(forKey: \\.%(n)s, to: newValue) } }
    }
    private var __%(n)s: _SwiftDataNoType = _SwiftDataNoType()''' % dict(n=name, t=kind_, v='', g=get, p=put))
            continue
    out.append(line)
print('\n'.join(out))
