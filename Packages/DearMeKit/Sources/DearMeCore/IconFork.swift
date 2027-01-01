import Foundation

/// Puts a picture on a file as its custom icon, the way Finder's Get Info does: the icon goes into the file's
/// resource fork, and a flag in the file's Finder info says it is there.
///
/// `NSWorkspace.setIcon` does the same, and it is what tells Finder to redraw. But it always stores a full set of
/// sizes and the large ones twice, which made every note weigh about 250 KB. So `NoteFile` lets it go first and
/// then writes the fork again from here, with only the sizes handed in.
nonisolated enum IconFork {
    /// One size of the icon: the icns name of its slot and the picture as PNG.
    struct Picture {
        let slot: String
        let png: Data
    }

    /// An icns file holding the given pictures.
    static func icns(_ pictures: [Picture]) -> Data {
        var body = Data()
        for picture in pictures {
            body.append(Data(picture.slot.utf8))
            body.append(bigEndian(UInt32(8 + picture.png.count)))
            body.append(picture.png)
        }
        return Data("icns".utf8) + bigEndian(UInt32(8 + body.count)) + body
    }

    /// A resource fork with one resource in it: the icon, under the number Finder looks for.
    static func resourceFork(holding icns: Data) -> Data {
        let dataOffset: UInt32 = 256
        let dataLength = UInt32(4 + icns.count)
        let mapOffset = dataOffset + dataLength
        let mapLength: UInt32 = 50
        let header = bigEndian(dataOffset) + bigEndian(mapOffset) + bigEndian(dataLength) + bigEndian(mapLength)

        var fork = header
        fork.append(Data(count: Int(dataOffset) - header.count))
        fork.append(bigEndian(UInt32(icns.count)))
        fork.append(icns)

        var map = header                       // a copy of the header
        map.append(Data(count: 8))             // next map, file number, attributes
        map.append(bigEndian(UInt16(28)))      // where the type list starts
        map.append(bigEndian(UInt16(50)))      // where the name list would start: there are no names
        map.append(bigEndian(UInt16(0)))       // one type (counted from zero)
        map.append(Data("icns".utf8))
        map.append(bigEndian(UInt16(0)))       // one resource of it (counted from zero)
        map.append(bigEndian(UInt16(10)))      // its entry, counted from the type list
        map.append(bigEndian(UInt16(bitPattern: customIconID)))
        map.append(bigEndian(UInt16(0xffff)))  // no name
        map.append(Data(count: 4))             // attributes, and its place in the data: the very start
        map.append(Data(count: 4))             // reserved
        fork.append(map)
        return fork
    }

    /// Writes the icon onto the file. Returns false if the file system refused.
    static func set(icns: Data, on url: URL) -> Bool {
        let fork = resourceFork(holding: icns)
        // A resource fork is not cut short by writing a shorter one over it, so an older, longer fork goes first.
        removexattr(url.path, forkName, 0)
        let written = fork.withUnsafeBytes { setxattr(url.path, forkName, $0.baseAddress, fork.count, 0, 0) }
        guard written == 0 else { return false }

        // Finder info is 32 bytes; bytes 8 and 9 are its flags.
        var info = [UInt8](repeating: 0, count: 32)
        _ = getxattr(url.path, infoName, &info, info.count, 0, 0)
        info[8] |= UInt8(hasCustomIcon >> 8)
        return setxattr(url.path, infoName, info, info.count, 0, 0) == 0
    }

    static let forkName = "com.apple.ResourceFork"
    static let infoName = "com.apple.FinderInfo"
    /// The resource number of a file's custom icon.
    static let customIconID: Int16 = -16455
    /// The Finder flag that says "this file has a custom icon".
    static let hasCustomIcon: UInt16 = 0x0400

    private static func bigEndian<T: FixedWidthInteger>(_ value: T) -> Data {
        withUnsafeBytes(of: value.bigEndian) { Data($0) }
    }
}
