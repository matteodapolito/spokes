import Foundation

/// Runs a command line tool and returns its standard output.
enum ProcessRunner {
    struct Failure: LocalizedError {
        let status: Int32
        let message: String
        var errorDescription: String? { message.isEmpty ? "The command failed (\(status))." : message }
    }

    static func run(
        _ executable: String,
        arguments: [String],
        input: String? = nil,
        environment: [String: String] = [:]
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(filePath: executable)
            process.arguments = arguments
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }

            let stdout = Pipe()
            let stderr = Pipe()
            let stdin = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr
            process.standardInput = stdin

            process.terminationHandler = { process in
                let output = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                let errors = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                if process.terminationStatus == 0 {
                    continuation.resume(returning: output.trimmingCharacters(in: .newlines))
                } else {
                    let message = errors.trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(throwing: Failure(status: process.terminationStatus, message: message))
                }
            }

            do {
                try process.run()
                if let input { stdin.fileHandleForWriting.write(Data(input.utf8)) }
                try? stdin.fileHandleForWriting.close()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
