import AVFoundation
import CoreLocation
import Foundation

@MainActor
final class NavigationEngine: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var currentLocation: CLLocation?
    @Published private(set) var state: NavigationState = .idle
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published var voiceEnabled = true
    /// 바이크는 후방(후면) 단속카메라만 표시한다.
    @Published var rearCameraOnly = true {
        didSet { refreshRouteCameras() }
    }

    let kakao = KakaoService()
    let cameraStore = CameraStore()

    private let locationManager = CLLocationManager()
    private let synthesizer = AVSpeechSynthesizer()
    private var route: PlannedRoute?
    private var nextGuideIndex = 0
    private var announcedThresholds: Set<String> = []
    private var announcedCameraThresholds: Set<String> = []
    private var routeCameras: [SpeedCamera] = []
    private var lastRerouteAt: Date?
    private var lastRouteSentGuideID: Int?
    private var demoTask: Task<Void, Never>?
    // 구간단속 평균속도 추적 상태
    private var activeSectionCamera: SpeedCamera?
    private var activeSectionEnteredAt: Date?
    private var activeSectionTraveledMeters: Double = 0
    private var lastSectionLocation: CLLocation?
    private var completedSectionIDs: Set<String> = []
    private var lastSectionVoiceAt: Date?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 5
        locationManager.activityType = .automotiveNavigation
        locationManager.pausesLocationUpdatesAutomatically = false
        authorizationStatus = locationManager.authorizationStatus
        _ = PhoneSessionManager.shared
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }

    func startLocationUpdates() {
        if authorizationStatus == .notDetermined {
            requestLocationPermission()
        }
        // 백그라운드 안내를 위해 Always 권한이 있으면 가장 좋지만,
        // 프로토타입에서는 When In Use + 백그라운드 위치 모드로도 동작을 확인할 수 있다.
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.showsBackgroundLocationIndicator = true
        locationManager.startUpdatingLocation()
    }

    private func refreshRouteCameras() {
        guard let route else { return }
        routeCameras = cameraStore.cameras(nearRoute: route.polyline, rearOnly: rearCameraOnly)
        lastRouteSentGuideID = nil
        if let currentLocation {
            updateState(with: currentLocation)
        }
    }

    func search(query: String) async -> [Place] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        isLoading = true
        defer { isLoading = false }
        do {
            return try await kakao.searchPlaces(query: trimmed)
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    func startNavigation(to destination: Place) async {
        guard let location = currentLocation else {
            errorMessage = "현재 위치를 아직 받지 못했습니다. 위치 권한과 GPS를 확인하세요."
            startLocationUpdates()
            return
        }
        stopDemo()
        isLoading = true
        defer { isLoading = false }
        do {
            let planned = try await kakao.fetchMotorcycleRoute(
                originLongitude: location.coordinate.longitude,
                originLatitude: location.coordinate.latitude,
                destination: destination
            )
            route = planned
            routeCameras = cameraStore.cameras(nearRoute: planned.polyline, rearOnly: rearCameraOnly)
            nextGuideIndex = 0
            announcedThresholds = []
            announcedCameraThresholds = []
            resetSectionTracking()
            lastRerouteAt = nil
            lastRouteSentGuideID = nil
            startLocationUpdates()
            updateState(with: location)
            speak("\(destination.name)까지 오토바이 경로 안내를 시작합니다.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopNavigation() {
        route = nil
        routeCameras = []
        resetSectionTracking()
        lastRouteSentGuideID = nil
        stopDemo()
        state = .idle
        PhoneSessionManager.shared.send(state)
        synthesizer.stopSpeaking(at: .immediate)
    }

    /// API 키나 실제 주행 없이 워치 화면·진동·음성을 확인하는 모드.
    func startDemo() {
        route = nil
        stopDemo()
        demoTask = Task { [weak self] in
            for demoState in DemoRoute.states {
                guard !Task.isCancelled, let self else { return }
                self.state = demoState
                PhoneSessionManager.shared.send(demoState)
                if let section = demoState.sectionAlert {
                    self.speak("구간단속 평균속도 \(Int(section.averageSpeedKmh.rounded()))킬로미터, 제한속도 \(section.speedLimitKmh)킬로미터, 남은 구간 \(section.remainingText)입니다.")
                } else if let alert = demoState.cameraAlert {
                    self.speak("\(alert.distanceText) 앞 \(alert.camera.displayName), 제한속도 \(alert.camera.speedLimitKmh ?? 0)킬로미터입니다.")
                } else {
                    self.speak("\(demoState.distanceText) 후 \(demoState.guidance)")
                }
                try? await Task.sleep(for: .seconds(3))
            }
            self?.state = .idle
            PhoneSessionManager.shared.send(.idle)
        }
    }

    private func stopDemo() {
        demoTask?.cancel()
        demoTask = nil
    }

    private func updateState(with location: CLLocation) {
        guard let route, !route.guides.isEmpty else { return }

        // 안내 지점에 충분히 가까워지면 다음 안내로 넘긴다.
        // 정식 버전에서는 경로선 투영(map matching)으로 교체해야 한다.
        while nextGuideIndex < route.guides.count {
            let guide = route.guides[nextGuideIndex]
            let guideLocation = CLLocation(latitude: guide.latitude, longitude: guide.longitude)
            if location.distance(from: guideLocation) <= 35,
               guide.maneuver != .destination {
                nextGuideIndex += 1
                announcedThresholds = []
            } else {
                break
            }
        }

        guard nextGuideIndex < route.guides.count else {
            finishNavigation()
            return
        }

        let guide = route.guides[nextGuideIndex]
        let guideLocation = CLLocation(latitude: guide.latitude, longitude: guide.longitude)
        let distanceToGuide = location.distance(from: guideLocation)
        let destinationLocation = CLLocation(
            latitude: route.destination.latitude,
            longitude: route.destination.longitude
        )
        let remainingDistance = max(distanceToGuide, location.distance(from: destinationLocation))
        let progress = route.distanceMeters > 0
            ? min(1, max(0, 1 - remainingDistance / route.distanceMeters))
            : 0
        let remainingDuration = route.durationSeconds * (1 - progress)
        let speedKmh = location.speed >= 0 ? location.speed * 3.6 : 0

        // 경로선은 안내 지점이 바뀔 때만 워치로 보낸다.
        // 워치는 routeCoordinates가 비어 있으면 이전 경로선을 유지한다.
        let shouldSendRoute = lastRouteSentGuideID != guide.id
        if shouldSendRoute {
            lastRouteSentGuideID = guide.id
        }

        let cameraAlert = cameraStore.nearestAlert(from: location, among: routeCameras)
        let sectionAlert = updateSectionAlert(location: location)

        state = NavigationState(
            isNavigating: true,
            destinationName: route.destination.name,
            maneuverID: guide.id,
            maneuver: guide.maneuver,
            guidance: guide.guidance.isEmpty ? guide.maneuver.koreanName : guide.guidance,
            roadName: guide.name,
            distanceToManeuverMeters: distanceToGuide,
            remainingDistanceMeters: remainingDistance,
            remainingDurationSeconds: remainingDuration,
            speedKmh: speedKmh,
            updatedAt: Date(),
            currentCoordinate: Coordinate(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            ),
            nextManeuverCoordinate: Coordinate(latitude: guide.latitude, longitude: guide.longitude),
            destinationCoordinate: Coordinate(
                latitude: route.destination.latitude,
                longitude: route.destination.longitude
            ),
            headingDegrees: location.course >= 0 ? location.course : 0,
            routeCoordinates: shouldSendRoute ? simplifiedRouteCoordinates(route.polyline) : [],
            cameras: shouldSendRoute ? routeCameras : [],
            cameraAlert: cameraAlert,
            sectionAlert: sectionAlert
        )
        PhoneSessionManager.shared.send(state)
        announceIfNeeded(distance: distanceToGuide, guide: guide)
        announceCameraIfNeeded(alert: cameraAlert, speedKmh: speedKmh)
        rerouteIfNeeded(location: location, route: route)
    }

    /// 워치 지도에 그릴 경로선을 최대 160개 좌표로 줄인다.
    private func simplifiedRouteCoordinates(
        _ polyline: [(longitude: Double, latitude: Double)]
    ) -> [Coordinate] {
        guard polyline.count > 160 else {
            return polyline.map { Coordinate(latitude: $0.latitude, longitude: $0.longitude) }
        }
        let stride = Double(polyline.count - 1) / 159.0
        return (0..<160).map { index in
            let point = polyline[Int((Double(index) * stride).rounded())]
            return Coordinate(latitude: point.latitude, longitude: point.longitude)
        }
    }

    private func announceIfNeeded(distance: Double, guide: RouteGuide) {
        for threshold in [500.0, 200.0, 50.0] where distance <= threshold {
            let key = "\(guide.id)-\(Int(threshold))"
            guard !announcedThresholds.contains(key) else { continue }
            announcedThresholds.insert(key)
            let distanceText = threshold >= 1_000 ? "\(Int(threshold / 1_000))킬로미터" : "\(Int(threshold))미터"
            speak("\(distanceText) 후 \(guide.guidance)")
            break
        }
    }

    private func announceCameraIfNeeded(alert: CameraAlert?, speedKmh: Double) {
        guard let alert else { return }
        for threshold in [500.0, 200.0] where alert.distanceMeters <= threshold {
            let key = "\(alert.camera.id)-\(Int(threshold))"
            guard !announcedCameraThresholds.contains(key) else { continue }
            announcedCameraThresholds.insert(key)
            let limitText = alert.camera.speedLimitKmh.map { ", 제한속도 \($0)킬로미터" } ?? ""
            let overspeedText: String
            if let limit = alert.camera.speedLimitKmh, speedKmh > Double(limit) {
                overspeedText = ". 현재 속도가 제한속도를 넘었습니다"
            } else {
                overspeedText = ""
            }
            let sectionText: String
            if alert.camera.kind == .section, let length = alert.camera.sectionLengthMeters {
                sectionText = ". 구간 길이 \(String(format: "%.1f", length / 1_000))킬로미터, 평균속도를 계산합니다"
            } else {
                sectionText = ""
            }
            speak("\(Int(threshold))미터 앞 \(alert.camera.displayName)\(limitText)입니다\(overspeedText)\(sectionText).")
            break
        }
    }

    private func resetSectionTracking() {
        activeSectionCamera = nil
        activeSectionEnteredAt = nil
        activeSectionTraveledMeters = 0
        lastSectionLocation = nil
        completedSectionIDs = []
        lastSectionVoiceAt = nil
    }

    /// 후방 구간단속 시작 지점을 지나면 평균속도 계산을 시작한다.
    /// 평균 = 지금까지 이동한 거리 / 진입 후 경과 시간.
    /// 권장 속도는 남은 구간을 그 속도 이하로 가야 최종 평균이
    /// 제한속도를 넘지 않는 값이며, 제한속도를 넘겨 안내하지 않는다.
    private func updateSectionAlert(location: CLLocation) -> SectionAlert? {
        if let camera = activeSectionCamera,
           let enteredAt = activeSectionEnteredAt,
           let length = camera.sectionLengthMeters,
           let limit = camera.speedLimitKmh {
            if let lastSectionLocation {
                let step = location.distance(from: lastSectionLocation)
                if step < 200 {
                    activeSectionTraveledMeters += step
                }
            }
            lastSectionLocation = location

            let elapsed = Date().timeIntervalSince(enteredAt)
            let remaining = length - activeSectionTraveledMeters
            let nearEndCamera = routeCameras.contains { candidate in
                candidate.kind == .section
                    && candidate.sectionPosition == .end
                    && location.distance(
                        from: CLLocation(
                            latitude: candidate.coordinate.latitude,
                            longitude: candidate.coordinate.longitude
                        )
                    ) <= 60
            }

            if remaining <= 0 || nearEndCamera {
                let finalAverage = elapsed > 0
                    ? length / elapsed * 3.6
                    : 0
                speak(
                    "구간단속이 종료됐습니다. 평균속도 \(Int(finalAverage.rounded()))킬로미터, 제한속도 \(limit)킬로미터입니다."
                )
                completedSectionIDs.insert(camera.id)
                activeSectionCamera = nil
                activeSectionEnteredAt = nil
                activeSectionTraveledMeters = 0
                lastSectionLocation = nil
                return nil
            }

            guard elapsed > 3 else { return nil }
            let average = activeSectionTraveledMeters / elapsed * 3.6
            let minimumTotalSeconds = length / (Double(limit) / 3.6)
            let allowedRemainingSeconds = minimumTotalSeconds - elapsed
            let recommended: Double
            if allowedRemainingSeconds > 0 {
                recommended = min(
                    Double(limit),
                    remaining / allowedRemainingSeconds * 3.6
                )
            } else {
                recommended = 0
            }

            if average > Double(limit),
               lastSectionVoiceAt == nil
                || Date().timeIntervalSince(lastSectionVoiceAt!) > 60 {
                lastSectionVoiceAt = Date()
                speak(
                    "구간 평균속도 \(Int(average.rounded()))킬로미터로 제한속도를 넘었습니다. 남은 구간은 시속 \(Int(recommended.rounded()))킬로미터 이하로 가세요."
                )
            }

            return SectionAlert(
                cameraName: camera.name,
                speedLimitKmh: limit,
                averageSpeedKmh: average,
                remainingMeters: max(0, remaining),
                recommendedMaxSpeedKmh: max(0, recommended),
                elapsedSeconds: elapsed
            )
        }

        // 구간 시작 지점 진입 감지 (후방 구간단속만 routeCameras에 들어온다)
        for camera in routeCameras where camera.kind == .section
            && camera.sectionPosition == .start
            && (camera.sectionLengthMeters ?? 0) > 0
            && camera.speedLimitKmh != nil
            && !completedSectionIDs.contains(camera.id) {
            let cameraLocation = CLLocation(
                latitude: camera.coordinate.latitude,
                longitude: camera.coordinate.longitude
            )
            if location.distance(from: cameraLocation) <= 60 {
                activeSectionCamera = camera
                activeSectionEnteredAt = Date()
                activeSectionTraveledMeters = 0
                lastSectionLocation = location
                lastSectionVoiceAt = Date()
                let lengthKm = (camera.sectionLengthMeters ?? 0) / 1_000
                speak(
                    "후방 구간단속이 시작됐습니다. 구간 길이 \(String(format: "%.1f", lengthKm))킬로미터, 제한속도 \(camera.speedLimitKmh ?? 0)킬로미터입니다. 평균속도를 계산합니다."
                )
                return nil
            }
        }
        return nil
    }

    private func rerouteIfNeeded(location: CLLocation, route: PlannedRoute) {
        guard !route.polyline.isEmpty else { return }
        if let lastRerouteAt, Date().timeIntervalSince(lastRerouteAt) < 30 { return }

        // 가장 가까운 경로 좌표와의 거리로 이탈을 추정한다.
        // 좌표 간격이 넓은 구간에서는 오탐이 있을 수 있어 임계값을 넉넉히 잡았다.
        let nearest = route.polyline.map {
            location.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))
        }.min() ?? 0

        guard nearest > 120 else { return }
        lastRerouteAt = Date()
        speak("경로를 벗어났습니다. 다시 탐색합니다.")
        Task { await startNavigation(to: route.destination) }
    }

    private func finishNavigation() {
        speak("목적지에 도착했습니다.")
        stopNavigation()
    }

    private func speak(_ text: String) {
        guard voiceEnabled else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "ko-KR")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }
}

extension NavigationEngine: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse
                || manager.authorizationStatus == .authorizedAlways {
                self.startLocationUpdates()
            }
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            self.currentLocation = location
            self.updateState(with: location)
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        Task { @MainActor in
            self.errorMessage = "위치를 받지 못했습니다: \(error.localizedDescription)"
        }
    }
}
