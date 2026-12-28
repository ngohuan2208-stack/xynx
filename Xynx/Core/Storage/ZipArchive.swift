import Foundation
import zlib

struct ZipEntry: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let compressedSize: UInt32
    let uncompressedSize: UInt32
    let compressionMethod: UInt16
    let crc32: UInt32
    let isEncrypted: Bool
    let localHeaderOffset: UInt32

    var isDirectory: Bool { name.hasSuffix("/") }
}

enum ZipError: LocalizedError {
    case invalidArchive
    case unsupportedCompression(UInt16)
    case encryptedEntry(String)
    case decompressionFailed(String)
    case unsafePath(String)

    var errorDescription: String? {
        switch self {
        case .invalidArchive:
            return "Tệp không phải định dạng ZIP hợp lệ."
        case .unsupportedCompression(let method):
            return "Không hỗ trợ phương thức nén ZIP (\(method))."
        case .encryptedEntry(let name):
            return "Tệp nén được mã hóa (cần mật khẩu): \(name)."
        case .decompressionFailed(let name):
            return "Giải nén thất bại cho tệp: \(name)."
        case .unsafePath(let name):
            return "Đường dẫn không an toàn trong tệp nén: \(name)."
        }
    }
}

/// Pure Swift + system `zlib` ZIP reader/extractor supporting STORED (0) and DEFLATE (8).
enum ZipArchive {
    private static let eocdSignature: UInt32 = 0x06054b50
    private static let centralDirSignature: UInt32 = 0x02014b50
    private static let localHeaderSignature: UInt32 = 0x04034b50

    static func listEntries(at archiveURL: URL) throws -> [ZipEntry] {
        let data = try Data(contentsOf: archiveURL, options: [.mappedIfSafe])
        return try parseCentralDirectory(in: data)
    }

    static func extract(archiveURL: URL, to destinationURL: URL) throws -> [ZipEntry] {
        let data = try Data(contentsOf: archiveURL, options: [.mappedIfSafe])
        let entries = try parseCentralDirectory(in: data)
        let fm = FileManager.default
        let canonicalDest = destinationURL.standardizedFileURL

        try fm.createDirectory(at: canonicalDest, withIntermediateDirectories: true)

        for entry in entries {
            let safeRelative = sanitizeRelativePath(entry.name)
            guard !safeRelative.isEmpty else { continue }

            let targetURL = canonicalDest.appendingPathComponent(safeRelative).standardizedFileURL
            guard targetURL.path.hasPrefix(canonicalDest.path) else {
                throw ZipError.unsafePath(entry.name)
            }

            if entry.isDirectory {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }

            if entry.isEncrypted {
                throw ZipError.encryptedEntry(entry.name)
            }

            let fileData = try readEntryData(entry, from: data)
            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fileData.write(to: targetURL, options: .atomic)
        }

        return entries
    }

    static func hasEncryptedEntries(at archiveURL: URL) -> Bool {
        guard let entries = try? listEntries(at: archiveURL) else { return false }
        return entries.contains(where: \.isEncrypted)
    }

    private static func parseCentralDirectory(in data: Data) throws -> [ZipEntry] {
        guard data.count >= 22 else { throw ZipError.invalidArchive }

        let minOffset = max(0, data.count - 65557)
        var eocdOffset: Int?
        var idx = data.count - 22
        while idx >= minOffset {
            if readUInt32LE(data, at: idx) == eocdSignature {
                eocdOffset = idx
                break
            }
            if idx == 0 { break }
            idx -= 1
        }

        guard let eocd = eocdOffset else { throw ZipError.invalidArchive }

        let totalEntries = Int(readUInt16LE(data, at: eocd + 10))
        let cdOffset = Int(readUInt32LE(data, at: eocd + 16))
        guard cdOffset >= 0 && cdOffset <= data.count else { throw ZipError.invalidArchive }

        var entries: [ZipEntry] = []
        entries.reserveCapacity(totalEntries)

        var cursor = cdOffset
        for _ in 0..<totalEntries {
            guard cursor + 46 <= data.count,
                  readUInt32LE(data, at: cursor) == centralDirSignature else {
                throw ZipError.invalidArchive
            }

            let flags = readUInt16LE(data, at: cursor + 8)
            let method = readUInt16LE(data, at: cursor + 10)
            let crc = readUInt32LE(data, at: cursor + 16)
            let compSize = readUInt32LE(data, at: cursor + 20)
            let uncompSize = readUInt32LE(data, at: cursor + 24)
            let nameLen = Int(readUInt16LE(data, at: cursor + 28))
            let extraLen = Int(readUInt16LE(data, at: cursor + 30))
            let commentLen = Int(readUInt16LE(data, at: cursor + 32))
            let localOffset = readUInt32LE(data, at: cursor + 42)

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd + extraLen + commentLen <= data.count else {
                throw ZipError.invalidArchive
            }

            let nameData = data.subdata(in: nameStart..<nameEnd)
            let name = String(data: nameData, encoding: .utf8) ?? String(data: nameData, encoding: .isoLatin1) ?? ""

            entries.append(ZipEntry(
                name: name,
                compressedSize: compSize,
                uncompressedSize: uncompSize,
                compressionMethod: method,
                crc32: crc,
                isEncrypted: (flags & 0x0001) != 0,
                localHeaderOffset: localOffset
            ))

            cursor = nameEnd + extraLen + commentLen
        }

        return entries
    }

    private static func readEntryData(_ entry: ZipEntry, from data: Data) throws -> Data {
        let offset = Int(entry.localHeaderOffset)
        guard offset + 30 <= data.count,
              readUInt32LE(data, at: offset) == localHeaderSignature else {
            throw ZipError.invalidArchive
        }

        let nameLen = Int(readUInt16LE(data, at: offset + 26))
        let extraLen = Int(readUInt16LE(data, at: offset + 28))
        let dataStart = offset + 30 + nameLen + extraLen
        let dataEnd = dataStart + Int(entry.compressedSize)

        guard dataStart >= 0 && dataEnd <= data.count else {
            throw ZipError.invalidArchive
        }

        let compressed = data.subdata(in: dataStart..<dataEnd)

        switch entry.compressionMethod {
        case 0:
            return compressed
        case 8:
            return try inflateRawDeflate(compressed, expectedSize: Int(entry.uncompressedSize), entryName: entry.name)
        default:
            throw ZipError.unsupportedCompression(entry.compressionMethod)
        }
    }

    private static func inflateRawDeflate(_ compressed: Data, expectedSize: Int, entryName: String) throws -> Data {
        guard !compressed.isEmpty else { return Data() }

        var stream = z_stream()
        let initStatus = inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard initStatus == Z_OK else {
            throw ZipError.decompressionFailed(entryName)
        }
        defer { inflateEnd(&stream) }

        var output = Data(capacity: max(expectedSize, compressed.count * 2))
        let chunkSize = 32 * 1024
        var buffer = [UInt8](repeating: 0, count: chunkSize)

        var status: Int32 = Z_OK
        compressed.withUnsafeBytes { rawInput in
            guard let basePtr = rawInput.bindMemory(to: Bytef.self).baseAddress else {
                status = Z_DATA_ERROR
                return
            }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: basePtr)
            stream.avail_in = uInt(compressed.count)

            repeat {
                buffer.withUnsafeMutableBytes { rawOut in
                    guard let outPtr = rawOut.bindMemory(to: Bytef.self).baseAddress else {
                        status = Z_MEM_ERROR
                        return
                    }
                    stream.next_out = outPtr
                    stream.avail_out = uInt(chunkSize)
                    status = inflate(&stream, Z_NO_FLUSH)
                }

                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(contentsOf: buffer[0..<produced])
                }
            } while status == Z_OK
        }

        guard status == Z_STREAM_END else {
            throw ZipError.decompressionFailed(entryName)
        }

        return output
    }

    private static func sanitizeRelativePath(_ raw: String) -> String {
        raw.split(separator: "/")
            .filter { !$0.isEmpty && $0 != "." && $0 != ".." }
            .joined(separator: "/")
    }

    private static func readUInt16LE(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
