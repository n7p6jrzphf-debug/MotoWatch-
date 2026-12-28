import Foundation
import WatchConnectivity

/// 아이폰에서 계산한 안내 상태를 워치로 보낸다.
/// - applicationContext: 워치 앱이 나중에 열려도 마지막 상태를 받는다.
/// - sendMessage: 워치 앱이 켜져 있으면 즉시 반영한다.
final class PhoneSessionManager: NSObject, WCSessionDelegate {
    static let shared = PhoneSessionManager()

    private var pendingState: NavigationState?

    override private init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ state: NavigationState) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            pendingState = state
            return
        }
        guard let data = try? JSONEncoder().encode(state) else { return }
        let payload: [String: Any] = ["navigationState": data]

        try? session.updateApplicationContext(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if activationState == .activated, let pendingState {
            self.pendingState = nil
            send(pendingState)
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // 다른 워치로 전환한 경우 새 세션을 다시 활성화한다.
        WCSession.default.activate()
    }
}
