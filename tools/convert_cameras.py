#!/usr/bin/env python3
"""공공데이터 단속카메라 CSV를 MotoWatch cameras.json으로 변환한다.

사용법:
    python3 tools/convert_cameras.py 전국무인교통단속카메라표준데이터.csv iOS/cameras.json

데이터 출처:
    공공데이터포털 "전국무인교통단속카메라표준데이터"
    https://www.data.go.kr/data/15028200/standard.do

주의:
    - 고정식 카메라만 포함되고 이동식 카메라는 포함되지 않는다.
    - 기관별 자료가 월 단위로 병합되므로 최신 설치분이 늦게 반영될 수 있다.
    - 단속구분 코드 해석은 데이터셋 코드표를 다시 확인해야 한다.
      이 스크립트는 제한속도가 있는 속도/신호 계열로 보이는 코드만 남긴다.
    - 공공데이터에는 전면/후면 단속을 구분하는 명시 항목이 없다.
      설치장소에 "후면단속", "후방단속"처럼 명시된 경우만 rear로 표시하고,
      나머지는 unknown으로 둔다. 앱은 기본적으로 rear만 표시한다.
      ("학교 후면"처럼 장소 설명인 경우는 후방 단속으로 보지 않는다.)
    - 구간단속은 단속구간위치구분(1=시점, 2=종점으로 추정)과
      과속단속구간길이를 함께 변환한다. 길이 값이 100 미만이면 km,
      100 이상이면 m로 보고 미터로 통일한다.
"""

import csv
import json
import sys
from pathlib import Path

KIND_BY_CODE = {
    "1": "speed",
    "2": "signal",
    "1+2": "signalSpeed",
    "2+1": "signalSpeed",
    "99": "section",
}


def read_rows(path: Path):
    for encoding in ("utf-8-sig", "cp949", "euc-kr"):
        try:
            with path.open(newline="", encoding=encoding) as f:
                return list(csv.DictReader(f))
        except UnicodeDecodeError:
            continue
    raise SystemExit(f"CSV 인코딩을 읽을 수 없습니다: {path}")


def capture_direction(row) -> str:
    text = " ".join(
        str(row.get(key) or "")
        for key in ("설치장소", "도로노선명", "소재지도로명주소", "소재지지번주소")
    )
    if any(word in text for word in ("후면단속", "후방단속", "후면 카메라", "후방 카메라", "후면무인", "후방무인")):
        return "rear"
    if any(word in text for word in ("전면단속", "전방단속", "전면 카메라", "전방 카메라")):
        return "front"
    return "unknown"


def section_info(row):
    position_code = normalize_code(row.get("단속구간위치구분") or "")
    place = str(row.get("설치장소") or "")
    if position_code == "1" or "구간 시점" in place or "구간시점" in place:
        position = "start"
    elif position_code == "2" or "구간 종점" in place or "구간종점" in place:
        position = "end"
    else:
        position = None

    length_meters = None
    raw_length = str(row.get("과속단속구간길이") or "").strip()
    if raw_length:
        try:
            value = float(raw_length)
            if value > 0:
                # 표준데이터 예시값 7.97은 km, 일부 지자체 자료는 미터 단위다.
                length_meters = value * 1000 if value < 100 else value
        except ValueError:
            length_meters = None
    return position, length_meters


def normalize_code(raw: str) -> str:
    code = (raw or "").strip().replace(" ", "")
    parts = []
    for part in code.split("+"):
        part = part.lstrip("0") or "0"
        parts.append(part)
    return "+".join(parts)


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2

    source = Path(sys.argv[1])
    destination = Path(sys.argv[2])
    rows = read_rows(source)

    cameras = []
    seen = set()
    skipped = 0

    for row in rows:
        try:
            latitude = float(row.get("위도") or "")
            longitude = float(row.get("경도") or "")
            speed_limit = int(float(row.get("제한속도") or 0))
        except ValueError:
            skipped += 1
            continue

        code = normalize_code(row.get("단속구분") or "")
        kind = KIND_BY_CODE.get(code)
        section_position, section_length = section_info(row)
        if section_position is not None:
            kind = "section"
        if kind is None or speed_limit <= 0:
            skipped += 1
            continue
        if not (33 <= latitude <= 39.5 and 124 <= longitude <= 132):
            skipped += 1
            continue

        camera_id = (row.get("무인교통단속카메라관리번호") or "").strip()
        if not camera_id:
            camera_id = f"{latitude:.6f},{longitude:.6f}"
        dedupe_key = (camera_id, round(latitude, 6), round(longitude, 6))
        if dedupe_key in seen:
            skipped += 1
            continue
        seen.add(dedupe_key)

        name = (
            (row.get("설치장소") or "").strip()
            or (row.get("도로노선명") or "").strip()
            or (row.get("소재지도로명주소") or "").strip()
            or "단속카메라"
        )
        camera = {
            "id": camera_id,
            "coordinate": {"latitude": latitude, "longitude": longitude},
            "kind": kind,
            "speedLimitKmh": speed_limit,
            "name": name,
            "captureDirection": capture_direction(row),
        }
        if kind == "section":
            if section_length is not None:
                camera["sectionLengthMeters"] = section_length
            if section_position is not None:
                camera["sectionPosition"] = section_position
        cameras.append(camera)

    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(
        json.dumps(cameras, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    rear_count = sum(1 for camera in cameras if camera["captureDirection"] == "rear")
    section_count = sum(1 for camera in cameras if camera["kind"] == "section")
    print(
        f"변환 완료: {len(cameras)}곳 -> {destination} "
        f"(후방 단속으로 확인 {rear_count}곳, 구간단속 {section_count}곳, 제외 {skipped}건)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
