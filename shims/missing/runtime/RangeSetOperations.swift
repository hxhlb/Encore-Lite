// Collections of iOS 18 that work with several ranges at once. In the module of RangeSet.swift (ABI name Swift).
extension Collection {
    public func indices(where predicate: (Element) throws -> Bool) rethrows -> EncoreRangeSet::RangeSet<Index> {
        var found: [Range<Index>] = [], index = startIndex
        while index != endIndex {
            let next = self.index(after: index)
            if try predicate(self[index]) {
                if let last = found.last, last.upperBound == index { found[found.count - 1] = last.lowerBound..<next } else { found.append(index..<next) }
            }
            index = next
        }
        return EncoreRangeSet::RangeSet(found)
    }
}
extension Collection where Element: Equatable {
    public func indices(of element: Element) -> EncoreRangeSet::RangeSet<Index> { indices(where: { $0 == element }) }
}
extension MutableCollection {
    /// Gathers the elements before and after the insertion point, each side in its order.
    @discardableResult public mutating func moveSubranges(_ subranges: EncoreRangeSet::RangeSet<Index>, to insertionPoint: Index) -> Range<Index> {
        var chosen: [Element] = [], before: [Element] = [], after: [Element] = [], index = startIndex
        while index != endIndex {
            if subranges.contains(index) { chosen.append(self[index]) } else if index < insertionPoint { before.append(self[index]) } else { after.append(self[index]) }
            formIndex(after: &index)
        }
        var place = startIndex, start = startIndex
        for element in before { self[place] = element; formIndex(after: &place) }
        start = place
        for element in chosen { self[place] = element; formIndex(after: &place) }
        let end = place
        for element in after { self[place] = element; formIndex(after: &place) }
        return start..<end
    }
}
extension RangeReplaceableCollection {
    public mutating func removeSubranges(_ subranges: EncoreRangeSet::RangeSet<Index>) {
        guard !subranges.isEmpty else { return }
        var kept = Self(), index = startIndex
        while index != endIndex {
            if !subranges.contains(index) { kept.append(self[index]) }
            formIndex(after: &index)
        }
        self = kept
    }
}
extension MutableCollection where Self: RangeReplaceableCollection {
    public mutating func removeSubranges(_ subranges: EncoreRangeSet::RangeSet<Index>) {
        guard !subranges.isEmpty else { return }
        var place = startIndex, index = startIndex
        while index != endIndex {
            if !subranges.contains(index) { self[place] = self[index]; formIndex(after: &place) }
            formIndex(after: &index)
        }
        removeSubrange(place..<endIndex)
    }
}
extension String {
    /// Text only if the code units are valid.
    public init?<Encoding: _UnicodeEncoding>(validating codeUnits: some Sequence<Encoding.CodeUnit>, as encoding: Encoding.Type) {
        var parser = Encoding.ForwardParser(), units = codeUnits.makeIterator(), text = ""
        while true {
            switch parser.parseScalar(from: &units) {
            case .valid(let scalar): text.unicodeScalars.append(Encoding.decode(scalar))
            case .emptyInput: self = text; return
            case .error: return nil
            }
        }
    }
    public init?<Encoding: _UnicodeEncoding>(validating codeUnits: some Sequence<Int8>, as encoding: Encoding.Type) where Encoding.CodeUnit == UInt8 {
        self.init(validating: codeUnits.lazy.map { UInt8(bitPattern: $0) }, as: encoding)
    }
}
