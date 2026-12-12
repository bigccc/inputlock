import Foundation

struct ForegroundApplication: Hashable {
    let processID: Int32
    let name: String
}

enum LockPause: Equatable {
    case manual
    case until(Date)
    case application(ForegroundApplication)

    func hasEnded(now: Date, foreground: ForegroundApplication?) -> Bool {
        switch self {
        case .manual:
            return false
        case .until(let deadline):
            return now >= deadline
        case .application(let app):
            guard let foreground else { return false }
            return app.processID != foreground.processID
        }
    }
}
