import Foundation

/// Single-entry ZIP32 writer. Input is capped at 16 MiB by LogArchiver.
struct ZIPWriter {
    func archive(_ data: Data) -> Data {
        let nameData = Data("events.jsonl".utf8)
        var archiveData = Data()
        var centralDirectory = Data()
        let crc = crc32(data)

        let deflated = Self.deflated(data)
        let payload = deflated ?? data
        let method = deflated == nil ? Self.methodStore : Self.methodDeflate

        // Local file header
        var localHeader = Data()
        localHeader.appendUInt32(0x04034b50) // signature
        localHeader.appendUInt16(20)          // version needed
        localHeader.appendUInt16(0)           // flags
        localHeader.appendUInt16(method)      // compression
        localHeader.appendUInt16(Self.modTime) // mod time
        localHeader.appendUInt16(Self.modDate) // mod date
        localHeader.appendUInt32(crc)         // crc32
        localHeader.appendUInt32(UInt32(payload.count))   // compressed size
        localHeader.appendUInt32(UInt32(data.count)) // uncompressed size
        localHeader.appendUInt16(UInt16(nameData.count))  // filename length
        localHeader.appendUInt16(0)           // extra field length

        archiveData.append(localHeader)
        archiveData.append(nameData)
        archiveData.append(payload)

        // Central directory entry
        var cdEntry = Data()
        cdEntry.appendUInt32(0x02014b50)  // signature
        cdEntry.appendUInt16(20)           // version made by
        cdEntry.appendUInt16(20)           // version needed
        cdEntry.appendUInt16(0)            // flags
        cdEntry.appendUInt16(method)       // compression
        cdEntry.appendUInt16(Self.modTime) // mod time
        cdEntry.appendUInt16(Self.modDate) // mod date
        cdEntry.appendUInt32(crc)
        cdEntry.appendUInt32(UInt32(payload.count))
        cdEntry.appendUInt32(UInt32(data.count))
        cdEntry.appendUInt16(UInt16(nameData.count))
        cdEntry.appendUInt16(0)            // extra field length
        cdEntry.appendUInt16(0)            // file comment length
        cdEntry.appendUInt16(0)            // disk number start
        cdEntry.appendUInt16(0)            // internal file attributes
        cdEntry.appendUInt32(0)            // external file attributes
        cdEntry.appendUInt32(0)       // relative offset

        cdEntry.append(nameData)
        centralDirectory.append(cdEntry)

        let cdOffset = UInt32(archiveData.count)
        archiveData.append(centralDirectory)

        // End of central directory
        var eocd = Data()
        eocd.appendUInt32(0x06054b50)                    // signature
        eocd.appendUInt16(0)                              // disk number
        eocd.appendUInt16(0)                              // disk with CD
        eocd.appendUInt16(1)            // entries on this disk
        eocd.appendUInt16(1)            // total entries
        eocd.appendUInt32(UInt32(centralDirectory.count)) // CD size
        eocd.appendUInt32(cdOffset)                       // CD offset
        eocd.appendUInt16(0)                              // comment length

        archiveData.append(eocd)

        return archiveData
    }

    // MARK: - Compression

    /// Коды методов сжатия из спецификации ZIP (APPNOTE, 4.4.5).
    private static let methodStore: UInt16 = 0
    private static let methodDeflate: UInt16 = 8

    // 1980-01-01, the earliest valid DOS date.
    private static let modTime: UInt16 = 0
    private static let modDate: UInt16 = 0x0021

    // NSData returns raw DEFLATE. Store incompressible records without modification.
    private static func deflated(_ data: Data) -> Data? {
        guard let compressed = try? (data as NSData).compressed(using: .zlib) as Data,
              compressed.count < data.count else { return nil }
        return compressed
    }

    // MARK: - CRC32

    /// Таблица побайтового CRC32: отражённый полином 0xEDB88320 (тот же, что у
    /// zlib и ZIP).
    private static let crcTable: [UInt32] = (0..<256).map { index in
        var crc = UInt32(index)
        for _ in 0..<8 {
            crc = crc & 1 != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1
        }
        return crc
    }

    /// CRC32 исходных (несжатых) данных записи.
    ///
    /// Табличный вариант вместо побитового: он считается по всему архиву, а тот
    /// на «Весь архив» бывает в десятки мегабайт. Побитовый цикл в debug-сборке
    /// (а Debug-меню только там и живёт) занимал около секунды на мегабайт и
    /// стоил на порядок дороже самого сжатия.
    private func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        data.withUnsafeBytes { bytes in
            Self.crcTable.withUnsafeBufferPointer { table in
                for byte in bytes {
                    crc = (crc >> 8) ^ table[Int((crc ^ UInt32(byte)) & 0xFF)]
                }
            }
        }
        return ~crc
    }
}

// MARK: - Data Helpers

private extension Data {

    mutating func appendUInt16(_ value: UInt16) {
        var v = value.littleEndian
        append(Data(bytes: &v, count: 2))
    }

    mutating func appendUInt32(_ value: UInt32) {
        var v = value.littleEndian
        append(Data(bytes: &v, count: 4))
    }
}
