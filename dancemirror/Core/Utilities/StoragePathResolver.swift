//
//  StoragePathResolver.swift
//  DanceMirror
//
//  Keeps stored file references portable across app sandbox changes.
//

import Foundation

enum StoragePathResolver {
    nonisolated static func storedPath(for fileURL: URL, baseDirectory: URL) -> String {
        let basePath = baseDirectory.standardizedFileURL.path
        let filePath = fileURL.standardizedFileURL.path
        let prefix = basePath.hasSuffix("/") ? basePath : basePath + "/"

        guard filePath.hasPrefix(prefix) else {
            return fileURL.lastPathComponent
        }

        return String(filePath.dropFirst(prefix.count))
    }

    nonisolated static func resolvedURL(for storedPath: String, baseDirectory: URL) -> URL {
        guard !storedPath.isEmpty else {
            return baseDirectory.appendingPathComponent(".__missing__")
        }

        let storedURL = URL(fileURLWithPath: storedPath)

        if storedURL.isFileURL && storedPath.hasPrefix("/") {
            if FileManager.default.fileExists(atPath: storedURL.path) {
                return storedURL
            }

            return baseDirectory.appendingPathComponent(storedURL.lastPathComponent)
        }

        return baseDirectory.appendingPathComponent(storedPath)
    }
}
