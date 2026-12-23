import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import TideKit

/// 1.0.1: small buoy files, and one location before the rest.
@Suite(.serialized) struct SlowLinkTests {
    final class Stub: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var answer: (String) throws -> (Int, String) = { _ in (404, "") }
        nonisolated(unsafe) static var asked: [String] = []
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}
        override func startLoading() {
            let path = request.url!.path
            Self.asked.append(path)
            do {
                let (status, text) = try Self.answer(path)
                client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(text.utf8))
                client?.urlProtocolDidFinishLoading(self)
            } catch { client?.urlProtocol(self, didFailWithError: error) }
        }
    }

    static let header = "#YY  MM DD hh mm WDIR WSPD GST  WVHT\n#yr  mo dy hr mn degT m/s  m/s     m\n"
    static let row = "2026 12 23 22 40 180 5.0 7.0 2.5\n"

    private func client(_ answer: @escaping (String) throws -> (Int, String)) -> NDBCClient {
        Stub.answer = answer
        Stub.asked = []
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [Stub.self]
        return NDBCClient(http: HTTPClient(session: URLSession(configuration: c)))
    }

    @Test func fiveDayFileIsEnough() async throws {
        let obs = try await client { _ in (200, Self.header + Self.row) }.observations(station: "nwpo3")
        #expect(obs.latest["WVHT"] != nil)
        #expect(Stub.asked == ["/data/5day2/NWPO3_5day.txt"])
    }

    @Test func missingOrEmptyFallsBack() async throws {
        for small in [(404, ""), (200, Self.header)] {
            let obs = try await client { $0.contains("5day2") ? small : (200, Self.header + Self.row) }.observations(station: "46050")
            #expect(obs.latest["WVHT"] != nil)
            #expect(Stub.asked == ["/data/5day2/46050_5day.txt", "/data/realtime2/46050.txt"])
        }
    }

    @Test func noBiggerDownloadAfterATimeout() async {
        await #expect(throws: URLError.self) {
            try await client { _ in throw URLError(.timedOut) }.spectral(station: "46050")
        }
        #expect(Stub.asked == ["/data/5day2/46050_5day.spec"])
    }

    @MainActor final class Log { var lines: [String] = [] }

    @MainActor @Test func openLocationLoadsFirst() async {
        let log = Log()
        await RefreshOrder.run(["a", "b", "c"], first: "b") { id in
            log.lines.append("start \(id)")
            await Task.yield()
            log.lines.append("end \(id)")
        }
        #expect(Array(log.lines.prefix(2)) == ["start b", "end b"])
        #expect(log.lines.count == 6)
    }

    @MainActor @Test func aStuckLocationDoesNotBlockTheRest() async {
        let log = Log()
        await RefreshOrder.run(["a", "b"], first: "a", headStart: .milliseconds(10)) { id in
            if id == "a" { for _ in 0..<500 where !log.lines.contains("b") { try? await Task.sleep(for: .milliseconds(10)) } }
            log.lines.append(id)
        }
        #expect(log.lines == ["b", "a"])
    }

    @MainActor @Test func unknownFirstRefreshesEverything() async {
        let log = Log()
        await RefreshOrder.run(["a", "b"], first: "gone") { log.lines.append($0) }
        #expect(log.lines.sorted() == ["a", "b"])
    }
}
