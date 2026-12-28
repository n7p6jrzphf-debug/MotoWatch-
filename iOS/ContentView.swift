import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var engine: NavigationEngine
    @State private var query = ""
    @State private var places: [Place] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    statusCard
                }

                Section("목적지 검색") {
                    HStack {
                        TextField("예: 남산타워, 부산역", text: $query)
                            .textInputAutocapitalization(.never)
                            .submitLabel(.search)
                            .onSubmit { Task { await runSearch() } }
                        Button("검색") {
                            Task { await runSearch() }
                        }
                        .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || engine.isLoading)
                    }

                    if !engine.kakao.hasAPIKey {
                        Label(
                            "Kakao API 키가 없어 실제 검색은 비활성화되어 있습니다. 아래 데모로 워치 화면을 먼저 확인하세요.",
                            systemImage: "key.slash"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }

                    ForEach(places) { place in
                        Button {
                            Task { await engine.startNavigation(to: place) }
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(place.name)
                                    .foregroundStyle(.primary)
                                Text(place.address)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("프로토타입") {
                    Button {
                        engine.startDemo()
                    } label: {
                        Label("워치 데모 안내 시작", systemImage: "applewatch")
                    }
                    Toggle("헬멧 음성 안내", isOn: $engine.voiceEnabled)
                    Toggle("후방 단속카메라만 표시", isOn: $engine.rearCameraOnly)
                    Label(
                        engine.cameraStore.isEmpty
                            ? "후방 단속카메라 데이터 없음: 공공데이터 CSV를 변환해 cameras.json을 넣으면 실제 안내가 켜집니다. 데모에서는 예시 후방 카메라가 보입니다."
                            : "단속카메라 \(engine.cameraStore.cameras.count)곳 중 후방 \(engine.cameraStore.cameras.filter(\.isRearFacing).count)곳 표시",
                        systemImage: "camera.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    if engine.state.isNavigating {
                        Button(role: .destructive) {
                            engine.stopNavigation()
                        } label: {
                            Label("안내 종료", systemImage: "stop.circle")
                        }
                    }
                }

                Section {
                    Label(
                        "주행 중에는 워치를 조작하지 마세요. 진동과 음성을 1차 안내로 쓰고, 화면은 정차 중이거나 안전한 순간에만 확인하세요.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(.orange)
                }
            }
            .navigationTitle("MotoWatch")
            .overlay {
                if engine.isLoading {
                    ProgressView("경로 계산 중")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            .alert(
                "확인해 주세요",
                isPresented: Binding(
                    get: { engine.errorMessage != nil },
                    set: { if !$0 { engine.errorMessage = nil } }
                )
            ) {
                Button("확인", role: .cancel) { engine.errorMessage = nil }
            } message: {
                Text(engine.errorMessage ?? "")
            }
            .onAppear {
                engine.startLocationUpdates()
            }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: engine.state.isNavigating ? engine.state.maneuver.symbolName : "motorcycle.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(.orange)
                    .frame(width: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(engine.state.isNavigating ? "\(engine.state.distanceText) 후 \(engine.state.guidance)" : "오토바이 워치 내비")
                        .font(.headline)
                    Text(engine.state.isNavigating ? "\(engine.state.destinationName) · \(engine.state.remainingText)" : "이륜차 전용 경로만 사용 · 후방 카메라만 표시")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Text(locationStatusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var locationStatusText: String {
        switch engine.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return engine.currentLocation == nil ? "GPS 신호를 기다리는 중입니다." : "현재 위치를 받고 있습니다."
        case .denied, .restricted:
            return "위치 권한이 꺼져 있습니다. 설정에서 허용해 주세요."
        default:
            return "위치 권한을 요청할 준비가 됐습니다."
        }
    }

    private func runSearch() async {
        places = await engine.search(query: query)
    }
}
