import MapKit
import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var session: WatchSessionManager
    @State private var cameraPosition: MapCameraPosition = .automatic

    var body: some View {
        Group {
            if session.state.isNavigating {
                navigationView
            } else {
                idleView
            }
        }
        .background(Color.black)
    }

    private var idleView: some View {
        VStack(spacing: 10) {
            Image(systemName: "motorcycle.fill")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(.orange)
            Text("MotoWatch")
                .font(.headline)
            Text("아이폰에서\n목적지를 선택하세요")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button(session.isDemoRunning ? "데모 중지" : "데모 시작") {
                if session.isDemoRunning {
                    session.stopDemo()
                } else {
                    session.startDemo()
                }
            }
            .tint(.orange)
        }
        .padding(.horizontal, 8)
    }

    /// 지도 위에 안내 카드를 얹은 화면.
    /// 바탕 지도는 Apple Maps(MapKit), 오렌지 경로선은 카카오 이륜차 경로다.
    private var navigationView: some View {
        let state = session.state
        return ZStack {
            if state.currentCoordinate != nil {
                mapView(state: state)
                    .ignoresSafeArea()
            } else {
                arrowView(state: state)
            }

            VStack(spacing: 6) {
                HStack {
                    chip("\(Int(state.speedKmh.rounded())) km/h", systemImage: "speedometer")
                    Spacer()
                    chip(state.etaText, systemImage: "clock")
                }
                if let section = state.sectionAlert {
                    sectionBanner(section: section)
                } else if let alert = state.cameraAlert, alert.distanceMeters <= 700 {
                    cameraBanner(state: state, alert: alert)
                }
                Spacer()
                guidanceCard(state: state)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        }
        .onAppear { updateCamera() }
        .onChange(of: session.state.currentCoordinate) { _, _ in
            updateCamera()
        }
    }

    private func mapView(state: NavigationState) -> some View {
        Map(position: $cameraPosition, interactionModes: [.zoom]) {
            if state.routeCoordinates.count > 1 {
                MapPolyline(coordinates: state.routeCoordinates.map(\.clCoordinate))
                    .stroke(.orange, lineWidth: 6)
            }
            ForEach(state.cameras) { camera in
                Annotation(camera.displayName, coordinate: camera.coordinate.clCoordinate) {
                    VStack(spacing: 1) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(.red, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                        if camera.kind == .section, let position = camera.sectionPosition {
                            Text(position == .start ? "구간 시작" : "구간 종료")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.red, in: Capsule())
                        }
                        if let limit = camera.speedLimitKmh {
                            Text("\(limit)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.white, in: Capsule())
                        }
                    }
                    .shadow(radius: 3)
                }
            }
            if let next = state.nextManeuverCoordinate {
                Marker("다음 안내", coordinate: next.clCoordinate)
                    .tint(.orange)
            }
            if let destination = state.destinationCoordinate {
                Marker(state.destinationName, coordinate: destination.clCoordinate)
                    .tint(.red)
            }
            if let current = state.currentCoordinate {
                Annotation("현재 위치", coordinate: current.clCoordinate) {
                    // 지도 자체가 진행 방향을 위로 돌리므로 화살표는 위를 향한다.
                    Image(systemName: "location.north.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.blue, .white)
                        .shadow(radius: 3)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .mapControls {
            MapCompass()
        }
    }

    private func cameraBanner(state: NavigationState, alert: CameraAlert) -> some View {
        let isOverspeed = alert.camera.speedLimitKmh.map { state.speedKmh > Double($0) } ?? false
        return HStack(spacing: 7) {
            Image(systemName: "camera.fill")
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(alert.distanceText) 앞 \(alert.camera.displayName)")
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let limit = alert.camera.speedLimitKmh {
                    Text(isOverspeed ? "제한 \(limit) · 현재 \(Int(state.speedKmh.rounded())) km/h 과속" : "제한속도 \(limit) km/h")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(isOverspeed ? Color.red : Color.orange, in: RoundedRectangle(cornerRadius: 14))
    }

    private func sectionBanner(section: SectionAlert) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "timer")
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 0) {
                Text("구간 평균 \(Int(section.averageSpeedKmh.rounded())) / 제한 \(section.speedLimitKmh) km/h")
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(
                    section.isOverAverageLimit
                        ? "남은 \(section.remainingText) · \(Int(section.recommendedMaxSpeedKmh.rounded())) km/h 이하로"
                        : "남은 구간 \(section.remainingText)"
                )
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            section.isOverAverageLimit ? Color.red : Color.purple,
            in: RoundedRectangle(cornerRadius: 14)
        )
    }

    private func guidanceCard(state: NavigationState) -> some View {
        HStack(spacing: 10) {
            Image(systemName: state.maneuver.symbolName)
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(.orange)
                .frame(width: 44)
                .accessibilityLabel(state.maneuver.koreanName)

            VStack(alignment: .leading, spacing: 1) {
                Text("\(state.distanceText) 후 \(state.guidance)")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(state.roadName.isEmpty ? state.destinationName : state.roadName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(state.remainingText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 16))
    }

    private func chip(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption2.monospacedDigit())
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(.black.opacity(0.72), in: Capsule())
    }

    /// 현재 위치를 아직 받지 못했을 때의 큰 화살표 화면.
    private func arrowView(state: NavigationState) -> some View {
        VStack(spacing: 4) {
            Image(systemName: state.maneuver.symbolName)
                .font(.system(size: 58, weight: .bold))
                .foregroundStyle(.orange)
            Text(state.distanceText)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(state.guidance)
                .font(.headline)
            Text(state.remainingText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 6)
    }

    private func updateCamera() {
        let state = session.state
        guard let current = state.currentCoordinate else { return }
        cameraPosition = .camera(
            MapCamera(
                centerCoordinate: current.clCoordinate,
                distance: 900,
                heading: state.headingDegrees,
                pitch: 0
            )
        )
    }
}

private extension Coordinate {
    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
