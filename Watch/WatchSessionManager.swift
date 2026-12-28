import Foundation
import WatchConnectivity

@MainActor
final class WatchSessionManager: NSObject, ObservableObject {
    static let shared = WatchSessionManager()

    @Published private(set) var state: NavigationState = .idle
    @Published private(set) var isDemoRunning = false

    private var demoTask: Task<Void, Never>?

    override private init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func startDemo() {
        stopDemo()
        isDemoRunning = true
        demoTask = Task { [weak self] in
            for demoState in DemoRoute.states {
                guard !Task.isCancelled, let self else { return }
                self.apply(demoState)
                try? await Task.sleep(for: .seconds(3))
            }
            self?.isDemoRunning = false
            self?.state = .idle
        }
    }

    func stopDemo() {
        demoTask?.cancel()
        demoTask = nil
        isDemoRunning = false
    }

    private func apply(_ incomingState: NavigationState) {
        let previous = state
        var newState = incomingState
        // 경로선은 안내 지점이 바뀔 때만 전송되므로, 비어 있으면 이전 경로를 유지한다.
        if newState.isNavigating && newState.routeCoordinates.isEmpty {
            newState.routeCoordinates = previous.routeCoordinates
        }
        if newState.isNavigating && newState.cameras.isEmpty {
            newState.cameras = previous.cameras
        }
        state = newState

        // 새 단속카메라가 500m 안으로 들어오면 경고 진동.
        if let alert = newState.cameraAlert,
           alert.distanceMeters <= 500,
           previous.cameraAlert?.camera.id != alert.camera.id {
            Haptics.playCameraWarning()
        }

        // 구간 평균이 제한속도를 넘기 시작하면 경고 진동.
        if let section = newState.sectionAlert,
           section.isOverAverageLimit,
           previous.sectionAlert?.isOverAverageLimit != true {
            Haptics.playCameraWarning()
        }

        // 새 회전 지점이거나 100m 안으로 들어왔을 때만 진동한다.
        // 매 GPS 업데이트마다 울리면 주행 중 오히려 방해가 된다.
        let enteredAlertZone = previous.distanceToManeuverMeters > 100
            && newState.distanceToManeuverMeters <= 100
        if newState.isNavigating
            && (previous.maneuverID != newState.maneuverID || enteredAlertZone) {
            Haptics.play(for: newState.maneuver)
        }
    }

    private func decodeState(from payload: [String: Any]) {
        guard let data = payload["navigationState"] as? Data,
              let decoded = try? JSONDecoder().decode(NavigationState.self, from: data)
        else { return }
        stopDemo()
        apply(decoded)
    }
}

extension WatchSessionManager: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let context = session.receivedApplicationContext
        Task { @MainActor in
            self.decodeState(from: context)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        Task { @MainActor in
            self.decodeState(from: applicationContext)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any]
    ) {
        Task { @MainActor in
            self.decodeState(from: message)
        }
    }
}
