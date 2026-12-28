import Foundation

enum ManeuverKind: String, Codable, CaseIterable {
    case straight
    case left
    case right
    case slightLeft
    case slightRight
    case uTurn
    case destination
    case waypoint

    var symbolName: String {
        switch self {
        case .straight: return "arrow.up"
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        case .slightLeft: return "arrow.up.left"
        case .slightRight: return "arrow.up.right"
        case .uTurn: return "arrow.uturn.left"
        case .destination: return "flag.checkered"
        case .waypoint: return "mappin.circle.fill"
        }
    }

    var koreanName: String {
        switch self {
        case .straight: return "직진"
        case .left: return "좌회전"
        case .right: return "우회전"
        case .slightLeft: return "왼쪽 방향"
        case .slightRight: return "오른쪽 방향"
        case .uTurn: return "유턴"
        case .destination: return "목적지 도착"
        case .waypoint: return "경유지"
        }
    }

    /// Kakao Mobility guidance `type` 값을 워치에서 한눈에 보이는 종류로 줄인다.
    static func fromKakaoType(_ type: Int) -> ManeuverKind {
        switch type {
        case 1, 8, 24: return .left
        case 2, 9, 25: return .right
        case 3: return .uTurn
        case 5, 6, 11, 12, 17, 18, 21, 22: return .slightLeft
        case 13, 14, 19, 20, 23: return .slightRight
        case 101: return .destination
        case 1000: return .waypoint
        default: return .straight
        }
    }
}

struct Coordinate: Codable, Equatable, Hashable {
    var latitude: Double
    var longitude: Double
}

enum CameraKind: String, Codable {
    case speed
    case signal
    case signalSpeed
    case section
    case other

    var koreanName: String {
        switch self {
        case .speed: return "과속 단속카메라"
        case .signal: return "신호 단속카메라"
        case .signalSpeed: return "신호·과속 단속카메라"
        case .section: return "구간단속카메라"
        case .other: return "단속카메라"
        }
    }
}

enum CaptureDirection: String, Codable {
    case rear
    case front
    case unknown

    var koreanName: String {
        switch self {
        case .rear: return "후방"
        case .front: return "전방"
        case .unknown: return "방향 미상"
        }
    }
}

enum SectionPosition: String, Codable {
    case start
    case end
    case unknown

    var koreanName: String {
        switch self {
        case .start: return "구간 시작"
        case .end: return "구간 종료"
        case .unknown: return "구간"
        }
    }
}

struct SpeedCamera: Codable, Equatable, Identifiable {
    var id: String
    var coordinate: Coordinate
    var kind: CameraKind
    var speedLimitKmh: Int?
    var name: String
    /// 후방(후면) 단속 여부. 공공데이터에 명시 항목이 없어
    /// 확인되지 않은 카메라는 unknown으로 둔다.
    var captureDirection: CaptureDirection? = nil
    /// 구간단속 전용: 구간 길이(미터)와 시점/종점 구분.
    var sectionLengthMeters: Double? = nil
    var sectionPosition: SectionPosition? = nil

    var isRearFacing: Bool { captureDirection == .rear }

    var displayName: String {
        if isRearFacing {
            return "후방 \(kind.koreanName)"
        }
        return kind.koreanName
    }
}

struct CameraAlert: Codable, Equatable {
    var camera: SpeedCamera
    var distanceMeters: Double

    var distanceText: String {
        if distanceMeters >= 1_000 {
            return String(format: "%.1f km", distanceMeters / 1_000)
        }
        return "\(max(0, Int((distanceMeters / 10).rounded()) * 10)) m"
    }
}

/// 구간단속 구간 안에서 실시간으로 계산한 평균속도 상태.
struct SectionAlert: Codable, Equatable {
    var cameraName: String
    var speedLimitKmh: Int
    var averageSpeedKmh: Double
    var remainingMeters: Double
    /// 남은 구간을 이 속도 이하로 가야 최종 평균이 제한속도를 넘지 않는다.
    var recommendedMaxSpeedKmh: Double
    var elapsedSeconds: Double

    var isOverAverageLimit: Bool {
        averageSpeedKmh > Double(speedLimitKmh)
    }

    var remainingText: String {
        if remainingMeters >= 1_000 {
            return String(format: "%.1f km", remainingMeters / 1_000)
        }
        return "\(max(0, Int(remainingMeters))) m"
    }
}

struct NavigationState: Codable, Equatable {
    var isNavigating: Bool
    var destinationName: String
    var maneuverID: Int
    var maneuver: ManeuverKind
    var guidance: String
    var roadName: String
    var distanceToManeuverMeters: Double
    var remainingDistanceMeters: Double
    var remainingDurationSeconds: Double
    var speedKmh: Double
    var updatedAt: Date
    /// 워치 지도 표시용. routeCoordinates는 전송량을 줄이기 위해
    /// 매 GPS 업데이트가 아니라 안내 지점이 바뀔 때만 채워 보낼 수 있다.
    var currentCoordinate: Coordinate? = nil
    var nextManeuverCoordinate: Coordinate? = nil
    var destinationCoordinate: Coordinate? = nil
    var headingDegrees: Double = 0
    var routeCoordinates: [Coordinate] = []
    /// 경로 주변 단속카메라. routeCoordinates와 마찬가지로
    /// 안내 지점이 바뀔 때만 채워 보내고, 워치는 이전 목록을 유지한다.
    var cameras: [SpeedCamera] = []
    var cameraAlert: CameraAlert? = nil
    var sectionAlert: SectionAlert? = nil

    static let idle = NavigationState(
        isNavigating: false,
        destinationName: "",
        maneuverID: -1,
        maneuver: .straight,
        guidance: "아이폰에서 목적지를 선택하세요",
        roadName: "",
        distanceToManeuverMeters: 0,
        remainingDistanceMeters: 0,
        remainingDurationSeconds: 0,
        speedKmh: 0,
        updatedAt: Date()
    )

    var distanceText: String {
        if distanceToManeuverMeters >= 1_000 {
            return String(format: "%.1f km", distanceToManeuverMeters / 1_000)
        }
        let rounded = max(0, Int((distanceToManeuverMeters / 10).rounded()) * 10)
        return "\(rounded) m"
    }

    var remainingText: String {
        let km = remainingDistanceMeters / 1_000
        let minutes = max(0, Int((remainingDurationSeconds / 60).rounded()))
        if km >= 1 {
            return String(format: "%.1f km · %d분", km, minutes)
        }
        return "\(Int(remainingDistanceMeters)) m · \(minutes)분"
    }

    var etaText: String {
        let eta = Date().addingTimeInterval(remainingDurationSeconds)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "a h:mm"
        return formatter.string(from: eta)
    }
}

struct Place: Identifiable, Hashable {
    let id: String
    let name: String
    let address: String
    let longitude: Double
    let latitude: Double
}

struct RouteGuide: Identifiable, Hashable {
    let id: Int
    let name: String
    let longitude: Double
    let latitude: Double
    let type: Int
    let guidance: String

    var maneuver: ManeuverKind { .fromKakaoType(type) }
}

struct PlannedRoute {
    let destination: Place
    let distanceMeters: Double
    let durationSeconds: Double
    let guides: [RouteGuide]
    /// 경로선 좌표. 프로토타입에서는 경로 이탈 감지에 사용한다.
    let polyline: [(longitude: Double, latitude: Double)]
}
