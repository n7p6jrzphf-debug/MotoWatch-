import CoreLocation
import Foundation

/// 단속카메라 데이터 저장소.
///
/// 실제 데이터는 공공데이터포털의
/// "전국무인교통단속카메라표준데이터" CSV를
/// `tools/convert_cameras.py`로 변환해 `iOS/cameras.json`으로 넣는다.
/// 파일이 없으면 빈 목록을 반환하고, 데모 모드에서만 예시 카메라가 보인다.
struct CameraStore {
    let cameras: [SpeedCamera]

    init(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "cameras", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([SpeedCamera].self, from: data)
        else {
            cameras = []
            return
        }
        cameras = decoded
    }

    var isEmpty: Bool { cameras.isEmpty }

    /// 경로선 가까이에 있는 카메라만 추린다.
    /// rearOnly가 true면 후방(후면) 단속으로 확인된 카메라만 남긴다.
    /// 방향 미상 카메라는 바이크 안내에서 제외된다.
    func cameras(
        nearRoute polyline: [(longitude: Double, latitude: Double)],
        rearOnly: Bool = true
    ) -> [SpeedCamera] {
        guard !cameras.isEmpty, !polyline.isEmpty else { return [] }
        let candidates = rearOnly ? cameras.filter(\.isRearFacing) : cameras
        let routePoints = polyline.map {
            CLLocation(latitude: $0.latitude, longitude: $0.longitude)
        }
        return candidates.filter { camera in
            let cameraLocation = CLLocation(
                latitude: camera.coordinate.latitude,
                longitude: camera.coordinate.longitude
            )
            return routePoints.contains { $0.distance(from: cameraLocation) <= 70 }
        }
    }

    /// 현재 위치에서 700m 이내, 진행 방향 앞쪽에 있는 가장 가까운 카메라.
    func nearestAlert(
        from location: CLLocation,
        among candidates: [SpeedCamera]
    ) -> CameraAlert? {
        let alerts = candidates.compactMap { camera -> CameraAlert? in
            let cameraLocation = CLLocation(
                latitude: camera.coordinate.latitude,
                longitude: camera.coordinate.longitude
            )
            let distance = location.distance(from: cameraLocation)
            guard distance <= 700 else { return nil }

            // 진행 방향을 알 수 있으면 뒤쪽 카메라는 제외한다.
            if location.course >= 0, distance > 40 {
                let bearing = Self.bearing(from: location.coordinate, to: cameraLocation.coordinate)
                let difference = abs(Self.angleDifference(bearing, location.course))
                guard difference <= 75 else { return nil }
            }
            return CameraAlert(camera: camera, distanceMeters: distance)
        }
        return alerts.min { $0.distanceMeters < $1.distanceMeters }
    }

    private static func bearing(
        from start: CLLocationCoordinate2D,
        to end: CLLocationCoordinate2D
    ) -> Double {
        let lat1 = start.latitude * .pi / 180
        let lat2 = end.latitude * .pi / 180
        let deltaLon = (end.longitude - start.longitude) * .pi / 180
        let y = sin(deltaLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
        let degrees = atan2(y, x) * 180 / .pi
        return (degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    private static func angleDifference(_ a: Double, _ b: Double) -> Double {
        var difference = (a - b).truncatingRemainder(dividingBy: 360)
        if difference > 180 { difference -= 360 }
        if difference < -180 { difference += 360 }
        return difference
    }
}
