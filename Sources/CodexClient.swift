import Foundation

struct UsageSnapshot: Sendable {
    var limits: LimitReport?
    var daily: UsageReport?
}

enum ClientError: LocalizedError {
    case missingCLI
    case unavailable

    var errorDescription: String? {
        switch self {
        case .missingCLI: "Install the Codex CLI and sign in to ChatGPT."
        case .unavailable: "Could not load usage. Check that Codex is signed in to ChatGPT and try again."
        }
    }
}

enum CodexClient {
    static func fetch() async throws -> UsageSnapshot {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result { try fetchSynchronously() })
            }
        }
    }

    private static func fetchSynchronously() throws -> UsageSnapshot {
        let executable = try locateCLI()
        let child = Process()
        let input = Pipe()
        let output = Pipe()
        child.executableURL = executable
        child.arguments = ["app-server"]
        child.environment = ProcessInfo.processInfo.environment.merging([
            "PATH": executable.deletingLastPathComponent().path + ":/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        ]) { _, updated in updated }
        child.standardInput = input
        child.standardOutput = output
        child.standardError = FileHandle.nullDevice
        try child.run()
        let timeout = DispatchWorkItem {
            if child.isRunning { child.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 15, execute: timeout)
        defer {
            timeout.cancel()
            try? input.fileHandleForWriting.close()
            if child.isRunning { child.terminate() }
        }

        func send(_ message: [String: Any]) throws {
            var data = try JSONSerialization.data(withJSONObject: message)
            data.append(10)
            try input.fileHandleForWriting.write(contentsOf: data)
        }

        try send([
            "id": 0, "method": "initialize",
            "params": ["clientInfo": ["name": "weekly_usage", "version": "1.0"]]
        ])
        var snapshot = UsageSnapshot()
        var pending: Set<Int> = [1, 2]
        var buffer = Data()
        let decoder = JSONDecoder()
        while !pending.isEmpty {
            let chunk = output.fileHandleForReading.availableData
            if chunk.isEmpty { break }
            buffer.append(chunk)
            while let newline = buffer.firstIndex(of: 10) {
                let line = Data(buffer[..<newline])
                buffer.removeSubrange(...newline)
                guard let response = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      let id = response["id"] as? Int else { continue }
                if id == 0 {
                    guard response["result"] != nil else { throw ClientError.unavailable }
                    try send(["method": "initialized"])
                    try send(["id": 1, "method": "account/rateLimits/read"])
                    try send(["id": 2, "method": "account/usage/read"])
                    continue
                }

                guard pending.remove(id) != nil,
                      let payload = response["result"],
                      let data = try? JSONSerialization.data(withJSONObject: payload) else { continue }
                if id == 1 { snapshot.limits = try? decoder.decode(LimitReport.self, from: data) }
                if id == 2 { snapshot.daily = try? decoder.decode(UsageReport.self, from: data) }
            }
        }

        guard snapshot.limits != nil || snapshot.daily != nil else { throw ClientError.unavailable }
        return snapshot
    }

    private static func locateCLI() throws -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let environment = ProcessInfo.processInfo.environment
        var paths = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        paths += ["/opt/homebrew/bin", "/usr/local/bin", home.appendingPathComponent(".local/bin").path]
        let nvm = home.appendingPathComponent(".nvm/versions/node")
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: nvm.path)) ?? []
        paths += versions.sorted { $0.compare($1, options: .numeric) == .orderedDescending }
            .map { nvm.appendingPathComponent($0).appendingPathComponent("bin").path }
        for directory in paths {
            let executable = URL(fileURLWithPath: directory).appendingPathComponent("codex")
            if FileManager.default.isExecutableFile(atPath: executable.path) { return executable }
        }
        throw ClientError.missingCLI
    }
}
