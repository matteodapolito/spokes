import Testing

@testable import SpokesNetworking

@Suite struct ServerSentEventParserTests {
    private func parse(_ lines: [String]) -> [ServerSentEvent] {
        var parser = ServerSentEventParser()
        var events = lines.compactMap { parser.feed($0) }
        if let last = parser.finish() { events.append(last) }
        return events
    }

    @Test func parsesNamedEvents() {
        let events = parse(["event: delta", #"data: {"text":"Hi"}"#, "", "event: done", "data: {}", ""])
        #expect(
            events == [
                ServerSentEvent(event: "delta", data: #"{"text":"Hi"}"#),
                ServerSentEvent(event: "done", data: "{}"),
            ])
    }

    @Test func joinsMultilineData() {
        #expect(parse(["data: a", "data: b", ""]) == [ServerSentEvent(event: "message", data: "a\nb")])
    }

    @Test func ignoresCommentsAndEmptyFrames() {
        #expect(parse([": keep-alive", "", ""]).isEmpty)
    }

    @Test func flushesAnUnterminatedEvent() {
        #expect(parse(["event: done", "data: {}"]) == [ServerSentEvent(event: "done", data: "{}")])
    }
}
