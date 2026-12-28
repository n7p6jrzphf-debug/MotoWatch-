import Foundation

enum KakaoServiceError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case httpStatus(Int)
    case routeFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Kakao REST API 키가 없습니다. Config.xcconfig를 확인하세요."
        case .invalidURL:
            return "요청 URL을 만들 수 없습니다."
        case .httpStatus(let code):
            return "카카오 API 오류입니다. HTTP \(code)"
        case .routeFailed(let message):
            return message
        }
    }
}

struct KakaoService {
    var apiKey: String {
        let raw = Bundle.main.object(forInfoDictionaryKey: "KAKAO_REST_API_KEY") as? String ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("$(") ? "" : trimmed
    }

    var hasAPIKey: Bool { !apiKey.isEmpty }

    func searchPlaces(query: String) async throws -> [Place] {
        var components = URLComponents(string: "https://dapi.kakao.com/v2/local/search/keyword.json")
        components?.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "size", value: "10")
        ]
        let response: PlaceSearchResponse = try await get(components: components)
        return response.documents.compactMap { document in
            guard let longitude = Double(document.x),
                  let latitude = Double(document.y) else { return nil }
            return Place(
                id: document.id,
                name: document.placeName,
                address: document.roadAddressName.isEmpty ? document.addressName : document.roadAddressName,
                longitude: longitude,
                latitude: latitude
            )
        }
    }

    /// 이륜차 전용 경로만 가져온다.
    /// 자동차 경로로 대체(fallback)하지 않으며, 고속도로/자동차전용도로
    /// 구간이 섞인 응답은 안내를 시작하지 않고 오류로 처리한다.
    func fetchMotorcycleRoute(
        originLongitude: Double,
        originLatitude: Double,
        destination: Place
    ) async throws -> PlannedRoute {
        var components = URLComponents(string: "https://apis-navi.kakaomobility.com/v1/directions")
        components?.queryItems = [
            URLQueryItem(name: "origin", value: "\(originLongitude),\(originLatitude)"),
            URLQueryItem(name: "destination", value: "\(destination.longitude),\(destination.latitude),name=\(destination.name)"),
            URLQueryItem(name: "priority", value: "RECOMMEND"),
            // 핵심: 7 = 이륜차. 오토바이가 갈 수 없는 도로를 피하는 기준이 된다.
            URLQueryItem(name: "car_type", value: "7"),
            // 이중 안전장치로 자동차전용도로도 명시적으로 회피한다.
            URLQueryItem(name: "avoid", value: "motorway"),
            URLQueryItem(name: "summary", value: "false"),
            URLQueryItem(name: "alternatives", value: "false"),
            URLQueryItem(name: "road_details", value: "false")
        ]

        let response: DirectionsResponse = try await get(components: components)
        guard let route = response.routes.first else {
            throw KakaoServiceError.routeFailed("경로를 찾지 못했습니다.")
        }
        guard route.resultCode == 0 else {
            throw KakaoServiceError.routeFailed(route.resultMessage)
        }

        try Self.validateMotorcycleRoute(route)

        var guides: [RouteGuide] = []
        var polyline: [(longitude: Double, latitude: Double)] = []
        for section in route.sections ?? [] {
            for guide in section.guides ?? [] where guide.type != 100 {
                guides.append(
                    RouteGuide(
                        id: guides.count,
                        name: guide.name,
                        longitude: guide.x,
                        latitude: guide.y,
                        type: guide.type,
                        guidance: guide.guidance
                    )
                )
            }
            for road in section.roads ?? [] {
                let vertexes = road.vertexes ?? []
                var index = 0
                while index + 1 < vertexes.count {
                    polyline.append((longitude: vertexes[index], latitude: vertexes[index + 1]))
                    index += 2
                }
            }
        }

        return PlannedRoute(
            destination: destination,
            distanceMeters: route.summary.distance,
            durationSeconds: route.summary.duration,
            guides: guides,
            polyline: polyline
        )
    }

    private static func validateMotorcycleRoute(_ route: DirectionsResponse.Route) throws {
        // Kakao guidance type: 7/8/9 고속도로 출구, 10 고속도로 입구, 300 톨게이트
        let forbiddenGuideTypes: Set<Int> = [7, 8, 9, 10, 300]
        let forbiddenWords = ["고속도로", "자동차전용", "톨게이트"]

        for section in route.sections ?? [] {
            for guide in section.guides ?? [] {
                if forbiddenGuideTypes.contains(guide.type)
                    || forbiddenWords.contains(where: { guide.name.contains($0) || guide.guidance.contains($0) }) {
                    throw KakaoServiceError.routeFailed(
                        "이륜차가 갈 수 없는 도로가 포함된 경로라 안내를 시작하지 않았습니다. 목적지를 조금 바꿔 다시 검색해 주세요."
                    )
                }
            }
            for road in section.roads ?? [] {
                if let name = road.name,
                   forbiddenWords.contains(where: { name.contains($0) }) {
                    throw KakaoServiceError.routeFailed(
                        "이륜차가 갈 수 없는 도로(\(name))가 포함된 경로라 안내를 시작하지 않았습니다."
                    )
                }
            }
        }
    }

    private func get<T: Decodable>(components: URLComponents?) async throws -> T {
        guard hasAPIKey else { throw KakaoServiceError.missingAPIKey }
        guard let url = components?.url else { throw KakaoServiceError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue("KakaoAK \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw KakaoServiceError.httpStatus(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

private struct PlaceSearchResponse: Decodable {
    struct Document: Decodable {
        let id: String
        let placeName: String
        let addressName: String
        let roadAddressName: String
        let x: String
        let y: String

        enum CodingKeys: String, CodingKey {
            case id, x, y
            case placeName = "place_name"
            case addressName = "address_name"
            case roadAddressName = "road_address_name"
        }
    }
    let documents: [Document]
}

private struct DirectionsResponse: Decodable {
    struct Route: Decodable {
        struct Summary: Decodable {
            let distance: Double
            let duration: Double
        }
        struct Section: Decodable {
            struct Guide: Decodable {
                let name: String
                let x: Double
                let y: Double
                let type: Int
                let guidance: String
            }
            struct Road: Decodable {
                let name: String?
                let vertexes: [Double]?
            }
            let guides: [Guide]?
            let roads: [Road]?
        }
        let resultCode: Int
        let resultMessage: String
        let summary: Summary
        let sections: [Section]?

        enum CodingKeys: String, CodingKey {
            case summary, sections
            case resultCode = "result_code"
            case resultMessage = "result_msg"
        }
    }
    let routes: [Route]
}
