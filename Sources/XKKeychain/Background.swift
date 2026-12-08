import Dispatch

/// Runs blocking work on a background queue and waits for its result without blocking the caller.
///
/// Use this for keychain operations, which block their thread while the person authenticates.
func performInBackground<Result: Sendable>(_ work: @escaping @Sendable () throws -> Result) async throws -> Result {
    try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            continuation.resume(with: Swift.Result { try work() })
        }
    }
}

/// A value that moves to the background work of an operation while the caller waits for the operation.
///
/// Use this only for a value that the caller does not use while the operation runs, such as an authentication context.
struct WaitingCallerValue<Value>: @unchecked Sendable {
    let value: Value
}
