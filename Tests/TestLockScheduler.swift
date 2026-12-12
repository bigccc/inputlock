import Combine
import Foundation

@testable import lockinput

@MainActor
final class TestLockScheduler: LockScheduler {
    private struct Event {
        let deadline: Date
        let execute: () -> Void
    }

    private var events: [UUID: Event] = [:]
    private(set) var now = Date(timeIntervalSinceReferenceDate: 1000)
    var pendingCount: Int { events.count }

    func schedule(after delay: TimeInterval, _ action: @escaping () -> Void) -> AnyCancellable {
        precondition(delay > 0)
        let id = UUID()
        events[id] = Event(deadline: now.addingTimeInterval(delay), execute: action)
        return AnyCancellable { [weak self] in self?.events[id] = nil }
    }

    func advance(_ seconds: TimeInterval) {
        let end = now.addingTimeInterval(seconds)
        while let next = events.min(by: { $0.value.deadline < $1.value.deadline }),
            next.value.deadline <= end
        {
            events[next.key] = nil
            now = next.value.deadline
            next.value.execute()
        }
        now = end
    }
}
