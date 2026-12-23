import Foundation
import Testing
@testable import TideKit

@MainActor @Suite struct ReloadBatchTests {
    final class Count { var n = 0 }

    @Test func oneReloadForARound() async {
        let c = Count(), b = ReloadBatch { c.n += 1 }
        await b.run {
            for _ in 0..<16 { b.request(); await Task.yield() }
            #expect(c.n == 0)
        }
        #expect(c.n == 1)
    }

    @Test func noReloadWhenNothingIsNew() async {
        let c = Count(), b = ReloadBatch { c.n += 1 }
        await b.run {}
        #expect(c.n == 0)
    }

    @Test func aSingleRefreshReloadsAtOnce() {
        let c = Count(), b = ReloadBatch { c.n += 1 }
        b.request()
        #expect(c.n == 1)
    }

    /// Leaving the app mid-round sends what has arrived, and the end doesn't repeat it.
    @Test func leavingTheAppSendsTheWaitingReload() async {
        let c = Count(), b = ReloadBatch { c.n += 1 }
        await b.run {
            b.request()
            b.flush()
            #expect(c.n == 1)
        }
        #expect(c.n == 1)
    }

    /// Without network one location can take a long time: the others' data doesn't wait for it.
    @Test func aSlowLocationDoesNotHoldBackTheRest() async {
        let c = Count(), b = ReloadBatch(longestWait: .milliseconds(10)) { c.n += 1 }
        await b.run {
            b.request()
            for _ in 0..<500 where c.n == 0 { try? await Task.sleep(for: .milliseconds(10)) }
            #expect(c.n == 1)
            b.request()  // the slow one arrives
        }
        #expect(c.n == 2)
    }
}
