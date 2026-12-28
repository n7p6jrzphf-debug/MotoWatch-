import WatchKit

/// 화면을 보지 않아도 방향을 구분할 수 있도록 탭 횟수를 다르게 한다.
/// - 직진/완만한 방향: 1회
/// - 좌회전: 2회
/// - 우회전: 3회
/// - 유턴: 긴 경고 패턴
/// - 도착: 성공 패턴
enum Haptics {
    static func play(for maneuver: ManeuverKind) {
        let device = WKInterfaceDevice.current()
        switch maneuver {
        case .straight, .slightLeft, .slightRight, .waypoint:
            device.play(.click)
        case .left:
            playClicks(count: 2)
        case .right:
            playClicks(count: 3)
        case .uTurn:
            device.play(.failure)
        case .destination:
            device.play(.success)
        }
    }

    /// 단속카메라 접근 경고. 회전 안내와 구분되도록 알림 패턴을 두 번 울린다.
    static func playCameraWarning() {
        let device = WKInterfaceDevice.current()
        device.play(.notification)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            device.play(.notification)
        }
    }

    private static func playClicks(count: Int) {
        for index in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.28) {
                WKInterfaceDevice.current().play(.click)
            }
        }
    }
}
