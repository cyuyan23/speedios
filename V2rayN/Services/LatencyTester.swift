import Foundation
import Network

/// Measures TCP handshake latency to a node. This is a reachability estimate,
/// not a full proxy handshake; real end-to-end latency depends on the proxy core.
enum LatencyTester {

    static func measure(to node: ProxyNode, timeout: TimeInterval = 3) async throws -> Int {
        guard let port = NWEndpoint.Port(rawValue: UInt16(clamping: node.port)) else {
            throw URLError(.unsupportedURL)
        }

        let connection = NWConnection(host: NWEndpoint.Host(node.address), port: port, using: .tcp)
        let startedAt = Date()
        let box = ContinuationBox()

        return try await withCheckedThrowingContinuation { continuation in
            box.set(continuation)

            let timer = DispatchSource.makeTimerSource(queue: .global())
            timer.schedule(deadline: .now() + timeout)
            timer.setEventHandler {
                box.resume(throwing: URLError(.timedOut))
                connection.cancel()
            }
            timer.resume()

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let milliseconds = Int(Date().timeIntervalSince(startedAt) * 1000)
                    box.resume(returning: milliseconds)
                    connection.cancel()
                case .failed(let error):
                    box.resume(throwing: error)
                case .cancelled:
                    box.resume(throwing: URLError(.cancelled))
                default:
                    break
                }
            }
            connection.start(queue: .global())
        }
    }
}

private final class ContinuationBox {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Int, Error>?
    private var isFinished = false

    func set(_ continuation: CheckedContinuation<Int, Error>) {
        lock.lock()
        self.continuation = continuation
        lock.unlock()
    }

    func resume(returning value: Int) {
        lock.lock()
        guard !isFinished else { lock.unlock(); return }
        isFinished = true
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume(returning: value)
    }

    func resume(throwing error: Error) {
        lock.lock()
        guard !isFinished else { lock.unlock(); return }
        isFinished = true
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume(throwing: error)
    }
}
