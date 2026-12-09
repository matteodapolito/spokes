import Foundation

/// One server-sent event.
public struct ServerSentEvent: Equatable, Sendable {
    public let event: String
    public let data: String

    public init(event: String, data: String) {
        self.event = event
        self.data = data
    }
}

/// Turns SSE lines into events (https://html.spec.whatwg.org/multipage/server-sent-events.html).
/// Pure, unit-tested; fed line by line from `URLSession.AsyncBytes.lines`.
public struct ServerSentEventParser: Sendable {
    private var event = "message"
    private var data: [String] = []

    public init() {}

    /// Feed one line (without its newline). Returns an event when a blank line ends one.
    public mutating func feed(_ line: String) -> ServerSentEvent? {
        if line.isEmpty {
            defer { reset() }
            return data.isEmpty ? nil : ServerSentEvent(event: event, data: data.joined(separator: "\n"))
        }
        if line.hasPrefix(":") { return nil }
        let field: Substring
        var value: Substring
        if let colon = line.firstIndex(of: ":") {
            field = line[..<colon]
            value = line[line.index(after: colon)...]
            if value.hasPrefix(" ") { value = value.dropFirst() }
        } else {
            field = Substring(line)
            value = ""
        }
        switch field {
        case "event": event = String(value)
        case "data": data.append(String(value))
        default: break
        }
        return nil
    }

    /// Call at end of stream: returns a last event not followed by a blank line.
    public mutating func finish() -> ServerSentEvent? {
        feed("")
    }

    private mutating func reset() {
        event = "message"
        data = []
    }
}

extension URLSession.AsyncBytes {
    /// Server-sent events from a byte stream. `lines` drops blank lines, so frames are split here.
    public func serverSentEvents() -> AsyncThrowingStream<ServerSentEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var parser = ServerSentEventParser()
                var line = Data()
                do {
                    for try await byte in self {
                        if byte == UInt8(ascii: "\n") {
                            let text = String(decoding: line, as: UTF8.self).trimmingCharacters(in: ["\r"])
                            if let event = parser.feed(text) { continuation.yield(event) }
                            line.removeAll(keepingCapacity: true)
                        } else {
                            line.append(byte)
                        }
                    }
                    if !line.isEmpty, let event = parser.feed(String(decoding: line, as: UTF8.self)) {
                        continuation.yield(event)
                    }
                    if let event = parser.finish() { continuation.yield(event) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
