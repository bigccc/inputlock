import Combine
import Foundation

/// All lock requests, notifications and timers run on the main thread.
protocol LockScheduler {
    var now: Date { get }
    func schedule(after delay: TimeInterval, _ action: @escaping () -> Void) -> AnyCancellable
}

struct MainRunLoopScheduler: LockScheduler {
    var now: Date { Date() }

    func schedule(after delay: TimeInterval, _ action: @escaping () -> Void) -> AnyCancellable {
        let timer = Timer(timeInterval: delay, repeats: false) { _ in action() }
        timer.tolerance = min(0.3, delay * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        return AnyCancellable { timer.invalidate() }
    }
}
