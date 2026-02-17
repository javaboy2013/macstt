import Foundation
import MacSTTCore

struct EnvironmentVariableAPIKeySource: APIKeySource {
    private let variableName: String
    private let environment: [String: String]

    init(
        variableName: String = "OPENAI_API_KEY",
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        self.variableName = variableName
        self.environment = environment
    }

    func readAPIKey() -> String? {
        environment[variableName]
    }
}

struct ShellProfileAPIKeySource: APIKeySource {
    private let paths: [String]
    private let fileManager: FileManager

    init(
        paths: [String] = [
            "~/.zshrc",
            "~/.zprofile",
            "~/.bashrc",
            "~/.bash_profile",
            "~/.profile"
        ],
        fileManager: FileManager = .default
    ) {
        self.paths = paths
        self.fileManager = fileManager
    }

    func readAPIKey() -> String? {
        for rawPath in paths {
            let path = expandedPath(rawPath)
            guard fileManager.fileExists(atPath: path),
                  let content = try? String(contentsOfFile: path, encoding: .utf8) else {
                continue
            }

            for line in content.split(separator: "\n", omittingEmptySubsequences: false) {
                if let parsed = parseAPIKey(from: String(line)) {
                    return parsed
                }
            }
        }

        return nil
    }

    private func expandedPath(_ path: String) -> String {
        (path as NSString).expandingTildeInPath
    }

    private func parseAPIKey(from line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else {
            return nil
        }

        var normalized = trimmed
        if normalized.hasPrefix("export ") {
            normalized.removeFirst("export ".count)
            normalized = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let equalsIndex = normalized.firstIndex(of: "=") else {
            return nil
        }

        let name = normalized[..<equalsIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        guard name == "OPENAI_API_KEY" else {
            return nil
        }

        var value = String(normalized[normalized.index(after: equalsIndex)...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let quote = value.first, quote == "\"", value.last == "\"" {
            value.removeFirst()
            value.removeLast()
        } else if let quote = value.first, quote == "'", value.last == "'" {
            value.removeFirst()
            value.removeLast()
        }

        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
