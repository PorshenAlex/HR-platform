import FoundationKitAPI

public actor RecordingSleeper: RetrySleeper {
    public private(set) var delays: [Duration] = []

    public init() {}

    public func sleep(for duration: Duration) throws {
        try Task.checkCancellation()
        delays.append(duration)
    }
}
