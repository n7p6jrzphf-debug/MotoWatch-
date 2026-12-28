import Foundation

enum DemoRoute {
    /// 강남 일대를 단순화한 데모 경로선. 실제 앱에서는 카카오 경로 좌표가 들어간다.
    static let routeCoordinates: [Coordinate] = [
        Coordinate(latitude: 37.5006, longitude: 127.0364),
        Coordinate(latitude: 37.4999, longitude: 127.0320),
        Coordinate(latitude: 37.4993, longitude: 127.0280),
        Coordinate(latitude: 37.4982, longitude: 127.0276),
        Coordinate(latitude: 37.4955, longitude: 127.0274),
        Coordinate(latitude: 37.4923, longitude: 127.0272),
        Coordinate(latitude: 37.4908, longitude: 127.0235),
        Coordinate(latitude: 37.4895, longitude: 127.0190),
        Coordinate(latitude: 37.4888, longitude: 127.0145),
        Coordinate(latitude: 37.4875, longitude: 127.0105)
    ]

    static let cameras: [SpeedCamera] = [
        SpeedCamera(
            id: "demo-camera-1",
            coordinate: Coordinate(latitude: 37.4982, longitude: 127.0276),
            kind: .signalSpeed,
            speedLimitKmh: 50,
            name: "강남역 사거리",
            captureDirection: .rear
        ),
        SpeedCamera(
            id: "demo-camera-2",
            coordinate: Coordinate(latitude: 37.4895, longitude: 127.0190),
            kind: .speed,
            speedLimitKmh: 60,
            name: "서초대로",
            captureDirection: .rear
        ),
        SpeedCamera(
            id: "demo-section-start",
            coordinate: Coordinate(latitude: 37.4923, longitude: 127.0272),
            kind: .section,
            speedLimitKmh: 50,
            name: "강남대로 구간단속 시작",
            captureDirection: .rear,
            sectionLengthMeters: 2_400,
            sectionPosition: .start
        ),
        SpeedCamera(
            id: "demo-section-end",
            coordinate: Coordinate(latitude: 37.4875, longitude: 127.0105),
            kind: .section,
            speedLimitKmh: 50,
            name: "강남대로 구간단속 종료",
            captureDirection: .rear,
            sectionLengthMeters: 2_400,
            sectionPosition: .end
        )
    ]

    static let states: [NavigationState] = [
        make(id: 1, cameraAlert: nil, maneuver: .straight, guidance: "직진", road: "테헤란로", distance: 820, remaining: 6_400, duration: 1_080, speed: 42, currentIndex: 0, nextIndex: 3, heading: 265),
        make(id: 2, cameraAlert: CameraAlert(camera: cameras[0], distanceMeters: 300), maneuver: .right, guidance: "우회전", road: "강남대로", distance: 300, remaining: 5_600, duration: 960, speed: 38, currentIndex: 2, nextIndex: 3, heading: 255),
        make(id: 3, cameraAlert: CameraAlert(camera: cameras[0], distanceMeters: 80), maneuver: .right, guidance: "우회전", road: "강남대로", distance: 80, remaining: 5_300, duration: 900, speed: 24, currentIndex: 3, nextIndex: 3, heading: 190),
        make(id: 4, cameraAlert: nil, maneuver: .left, guidance: "좌회전", road: "서초대로", distance: 450, remaining: 4_200, duration: 720, speed: 45, currentIndex: 5, nextIndex: 6, heading: 185, sectionAlert: SectionAlert(cameraName: "강남대로 구간단속", speedLimitKmh: 50, averageSpeedKmh: 47, remainingMeters: 1_800, recommendedMaxSpeedKmh: 50, elapsedSeconds: 46)),
        make(id: 5, cameraAlert: CameraAlert(camera: cameras[1], distanceMeters: 450), maneuver: .slightRight, guidance: "오른쪽 방향", road: "반포대로", distance: 1_200, remaining: 2_800, duration: 480, speed: 51, currentIndex: 7, nextIndex: 8, heading: 250, sectionAlert: SectionAlert(cameraName: "강남대로 구간단속", speedLimitKmh: 50, averageSpeedKmh: 54, remainingMeters: 900, recommendedMaxSpeedKmh: 42, elapsedSeconds: 100)),
        make(id: 6, cameraAlert: nil, maneuver: .destination, guidance: "목적지 도착", road: "목적지", distance: 120, remaining: 120, duration: 60, speed: 18, currentIndex: 8, nextIndex: 9, heading: 245)
    ]

    private static func make(
        id: Int,
        cameraAlert: CameraAlert?,
        maneuver: ManeuverKind,
        guidance: String,
        road: String,
        distance: Double,
        remaining: Double,
        duration: Double,
        speed: Double,
        currentIndex: Int,
        nextIndex: Int,
        heading: Double,
        sectionAlert: SectionAlert? = nil
    ) -> NavigationState {
        NavigationState(
            isNavigating: true,
            destinationName: "데모 목적지",
            maneuverID: id,
            maneuver: maneuver,
            guidance: guidance,
            roadName: road,
            distanceToManeuverMeters: distance,
            remainingDistanceMeters: remaining,
            remainingDurationSeconds: duration,
            speedKmh: speed,
            updatedAt: Date(),
            currentCoordinate: routeCoordinates[currentIndex],
            nextManeuverCoordinate: routeCoordinates[nextIndex],
            destinationCoordinate: routeCoordinates.last,
            headingDegrees: heading,
            routeCoordinates: routeCoordinates,
            cameras: cameras,
            cameraAlert: cameraAlert,
            sectionAlert: sectionAlert
        )
    }
}
