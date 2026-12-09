//
//  LocalZipArchive.swift
//  DanceMirror
//
//  Minimal ZIP store/extract support for local backups.
//

import Foundation

enum LocalZipArchive {
    static func createArchive(from sourceDirectory: URL, to archiveURL: URL) throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: archiveURL.path) {
            try fileManager.removeItem(at: archiveURL)
        }
        try fileManager.createDirectory(
            at: archiveURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let files = try collectFiles(in: sourceDirectory)
        var centralDirectory = Data()
        fileManager.createFile(atPath: archiveURL.path, contents: nil)
        let output = try FileHandle(forWritingTo: archiveURL)
        defer { try? output.close() }
        var writtenByteCount: UInt64 = 0

        for fileURL in files {
            let relativePath = relativeArchivePath(for: fileURL, baseDirectory: sourceDirectory)
            let nameData = Data(relativePath.utf8)
            let fileInfo = try checksumAndSize(of: fileURL)
            let fileSize = try checkedUInt32(fileInfo.size)
            let localHeaderOffset = try checkedUInt32(writtenByteCount)

            var localHeader = Data()
            localHeader.appendUInt32LE(0x04034b50)
            localHeader.appendUInt16LE(20)
            localHeader.appendUInt16LE(0)
            localHeader.appendUInt16LE(0)
            localHeader.appendUInt16LE(0)
            localHeader.appendUInt16LE(0)
            localHeader.appendUInt32LE(fileInfo.crc32)
            localHeader.appendUInt32LE(fileSize)
            localHeader.appendUInt32LE(fileSize)
            localHeader.appendUInt16LE(UInt16(nameData.count))
            localHeader.appendUInt16LE(0)
            localHeader.append(nameData)
            write(localHeader, to: output, writtenByteCount: &writtenByteCount)
            try streamFile(fileURL, to: output, writtenByteCount: &writtenByteCount)

            centralDirectory.appendUInt32LE(0x02014b50)
            centralDirectory.appendUInt16LE(20)
            centralDirectory.appendUInt16LE(20)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt32LE(fileInfo.crc32)
            centralDirectory.appendUInt32LE(fileSize)
            centralDirectory.appendUInt32LE(fileSize)
            centralDirectory.appendUInt16LE(UInt16(nameData.count))
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt16LE(0)
            centralDirectory.appendUInt32LE(0)
            centralDirectory.appendUInt32LE(localHeaderOffset)
            centralDirectory.append(nameData)
        }

        let centralDirectoryOffset = try checkedUInt32(writtenByteCount)
        write(centralDirectory, to: output, writtenByteCount: &writtenByteCount)

        var endOfCentralDirectory = Data()
        endOfCentralDirectory.appendUInt32LE(0x06054b50)
        endOfCentralDirectory.appendUInt16LE(0)
        endOfCentralDirectory.appendUInt16LE(0)
        endOfCentralDirectory.appendUInt16LE(UInt16(files.count))
        endOfCentralDirectory.appendUInt16LE(UInt16(files.count))
        endOfCentralDirectory.appendUInt32LE(try checkedUInt32(UInt64(centralDirectory.count)))
        endOfCentralDirectory.appendUInt32LE(centralDirectoryOffset)
        endOfCentralDirectory.appendUInt16LE(0)
        write(endOfCentralDirectory, to: output, writtenByteCount: &writtenByteCount)
    }

    static func extractArchive(from archiveURL: URL, to destinationDirectory: URL) throws {
        let data = try Data(contentsOf: archiveURL)
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        let entries = try readCentralDirectoryEntries(from: data)
        for entry in entries {
            guard !entry.name.contains(".."), !entry.name.hasPrefix("/") else {
                throw ArchiveError.unsafePath(entry.name)
            }

            let localOffset = Int(entry.localHeaderOffset)
            guard data.uint32LE(at: localOffset) == 0x04034b50 else {
                throw ArchiveError.invalidArchive
            }

            let compressionMethod = data.uint16LE(at: localOffset + 8)
            guard compressionMethod == 0 else {
                throw ArchiveError.unsupportedCompression
            }

            let nameLength = Int(data.uint16LE(at: localOffset + 26))
            let extraLength = Int(data.uint16LE(at: localOffset + 28))
            let contentOffset = localOffset + 30 + nameLength + extraLength
            let contentEnd = contentOffset + Int(entry.uncompressedSize)
            guard contentEnd <= data.count else {
                throw ArchiveError.invalidArchive
            }

            let outputURL = destinationDirectory.appendingPathComponent(entry.name)
            try fileManager.createDirectory(
                at: outputURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            let fileData = data.subdata(in: contentOffset..<contentEnd)
            guard CRC32.checksum(fileData) == entry.crc32 else {
                throw ArchiveError.checksumMismatch(entry.name)
            }
            try fileData.write(to: outputURL, options: .atomic)
        }
    }

    private static func collectFiles(in directory: URL) throws -> [URL] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: Array(keys)
        ) else {
            return []
        }

        var files: [URL] = []
        for case let fileURL as URL in enumerator {
            let values = try fileURL.resourceValues(forKeys: keys)
            if values.isRegularFile == true {
                files.append(fileURL)
            }
        }
        return files.sorted { $0.path < $1.path }
    }

    private static func relativeArchivePath(for fileURL: URL, baseDirectory: URL) -> String {
        StoragePathResolver.storedPath(for: fileURL, baseDirectory: baseDirectory)
            .replacingOccurrences(of: "\\", with: "/")
    }

    private static func checksumAndSize(of fileURL: URL) throws -> (crc32: UInt32, size: UInt64) {
        let input = try FileHandle(forReadingFrom: fileURL)
        defer { try? input.close() }

        var crc: UInt32 = 0xffffffff
        var size: UInt64 = 0
        while true {
            let chunk = input.readData(ofLength: 1024 * 1024)
            if chunk.isEmpty { break }
            size += UInt64(chunk.count)
            crc = CRC32.update(crc, with: chunk)
        }
        return (crc ^ 0xffffffff, size)
    }

    private static func streamFile(_ fileURL: URL, to output: FileHandle, writtenByteCount: inout UInt64) throws {
        let input = try FileHandle(forReadingFrom: fileURL)
        defer { try? input.close() }

        while true {
            let chunk = input.readData(ofLength: 1024 * 1024)
            if chunk.isEmpty { break }
            write(chunk, to: output, writtenByteCount: &writtenByteCount)
        }
    }

    private static func write(_ data: Data, to output: FileHandle, writtenByteCount: inout UInt64) {
        output.write(data)
        writtenByteCount += UInt64(data.count)
    }

    private static func checkedUInt32(_ value: UInt64) throws -> UInt32 {
        guard value <= UInt64(UInt32.max) else {
            throw ArchiveError.archiveTooLarge
        }
        return UInt32(value)
    }

    private static func readCentralDirectoryEntries(from data: Data) throws -> [CentralDirectoryEntry] {
        guard let eocdOffset = findEndOfCentralDirectory(in: data) else {
            throw ArchiveError.invalidArchive
        }

        let entryCount = Int(data.uint16LE(at: eocdOffset + 10))
        var offset = Int(data.uint32LE(at: eocdOffset + 16))
        var entries: [CentralDirectoryEntry] = []

        for _ in 0..<entryCount {
            guard data.uint32LE(at: offset) == 0x02014b50 else {
                throw ArchiveError.invalidArchive
            }

            let crc = data.uint32LE(at: offset + 16)
            let uncompressedSize = data.uint32LE(at: offset + 24)
            let nameLength = Int(data.uint16LE(at: offset + 28))
            let extraLength = Int(data.uint16LE(at: offset + 30))
            let commentLength = Int(data.uint16LE(at: offset + 32))
            let localHeaderOffset = data.uint32LE(at: offset + 42)
            let nameStart = offset + 46
            let nameEnd = nameStart + nameLength
            guard nameEnd <= data.count,
                  let name = String(data: data.subdata(in: nameStart..<nameEnd), encoding: .utf8) else {
                throw ArchiveError.invalidArchive
            }

            entries.append(CentralDirectoryEntry(
                name: name,
                crc32: crc,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: localHeaderOffset
            ))

            offset = nameEnd + extraLength + commentLength
        }

        return entries
    }

    private static func findEndOfCentralDirectory(in data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let minimumOffset = max(0, data.count - 65_557)
        var offset = data.count - 22
        while offset >= minimumOffset {
            if data.uint32LE(at: offset) == 0x06054b50 {
                return offset
            }
            offset -= 1
        }
        return nil
    }
}

private struct CentralDirectoryEntry {
    let name: String
    let crc32: UInt32
    let uncompressedSize: UInt32
    let localHeaderOffset: UInt32
}

private enum ArchiveError: Error, LocalizedError {
    case invalidArchive
    case unsupportedCompression
    case unsafePath(String)
    case checksumMismatch(String)
    case archiveTooLarge

    var errorDescription: String? {
        switch self {
        case .invalidArchive:
            return "备份文件格式无效"
        case .unsupportedCompression:
            return "备份文件使用了不支持的压缩格式"
        case .unsafePath(let path):
            return "备份文件包含不安全路径: \(path)"
        case .checksumMismatch(let path):
            return "备份文件校验失败: \(path)"
        case .archiveTooLarge:
            return "备份文件过大，暂不支持超过 4GB 的单个 zip"
        }
    }
}

private enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        var crc = UInt32(index)
        for _ in 0..<8 {
            crc = (crc & 1) == 1 ? (0xedb88320 ^ (crc >> 1)) : (crc >> 1)
        }
        return crc
    }

    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        crc = update(crc, with: data)
        return crc ^ 0xffffffff
    }

    static func update(_ crc: UInt32, with data: Data) -> UInt32 {
        var crc = crc
        for byte in data {
            let index = Int((crc ^ UInt32(byte)) & 0xff)
            crc = table[index] ^ (crc >> 8)
        }
        return crc
    }
}

private extension Data {
    mutating func appendUInt16LE(_ value: UInt16) {
        append(UInt8(value & 0x00ff))
        append(UInt8((value & 0xff00) >> 8))
    }

    mutating func appendUInt32LE(_ value: UInt32) {
        append(UInt8(value & 0x000000ff))
        append(UInt8((value & 0x0000ff00) >> 8))
        append(UInt8((value & 0x00ff0000) >> 16))
        append(UInt8((value & 0xff000000) >> 24))
    }

    func uint16LE(at offset: Int) -> UInt16 {
        UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func uint32LE(at offset: Int) -> UInt32 {
        UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
    }
}
