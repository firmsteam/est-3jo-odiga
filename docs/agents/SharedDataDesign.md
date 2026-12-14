# 공용 모델과 저장 계층 설계

PLN-01~03의 장소 선택, RT-01~02의 경로 설정·안내, RCN-01의 최근 경로 재사용에서 공유할 데이터와 저장 인터페이스를 정의한다. 화면의 동작과 예외 조건은 [화면별 개발 계획](./ImplementationPlan.md#화면별-가이드)에서 연결된 가이드를 따른다.

## 코드 배치와 의존 관계

| 위치 | 소유할 코드 |
| --- | --- |
| `GLTT/Models/` | 화면과 서비스 사이에서 주고받는 Swift 값 타입. 장소, 일정, 이동 수단, 경로와 최근 경로를 정의한다. |
| `GLTT/Features/Planning/` | 새 일정 흐름의 `PlanningDraft`. 탭 전환과 화면 복귀 시 필요한 현재 선택을 유지한다. |
| `GLTT/Services/Places/`, `GLTT/Services/Directions/` | 관광공사·카카오맵 응답 및 MapKit 결과를 공용 모델로 변환하는 코드. |
| `GLTT/Services/Persistence/` | `RecentRouteStore` 인터페이스, `CoreDataRecentRouteStore` 구현, `GLTT.xcdatamodeld`와 엔티티 변환 코드. |
| `GLTT/App/Theme/` | `AppTheme`과 `UserDefaults`를 통한 테마 읽기·저장. |

화면은 필요한 공용 모델과 서비스 인터페이스를 화면 전환 코드에서 받는다. 저장소에서 사용하는 `NSManagedObject`나 외부 API의 응답 타입은 각 서비스 안에서 Swift 값으로 변환해 화면에 전달한다.

## 화면과 서비스가 공유하는 모델

| 모델 | 필드와 규칙 | 사용처 |
| --- | --- | --- |
| `Coordinate` | `latitude: Double`, `longitude: Double`. API 연동 코드에서 위도·경도를 서비스가 요구하는 순서로 변환한다. | 위치, 장소, 경로 |
| `PlaceCategory` | `restaurant`, `cafe`, `nature`, `activity`, `culture`. 화면 표시명과 저장용 식별값을 별도로 관리한다. | PLN-01~03, RT-01~02 |
| `Place` | `id: String`(관광공사 장소 식별자), `name: String`, `category: PlaceCategory`, `coordinate: Coordinate`, `openingHours: String?`, `thumbnailURL: URL?`. 영업시간은 받은 문구를 보존한다. | PLN-02~03, RT-01~02, RCN-01 |
| `PlanningDraft` | `origin: Coordinate?`, `radiusMeters: Int?`, `selectedCategories: [PlaceCategory]`, `likedPlacesByCategory: [PlaceCategory: [Place]]`, `selectedPlacesByCategory: [PlaceCategory: Place]`. 같은 일정의 각 단계가 이 상태를 공유한다. | PLN-01~03 |
| `TripSchedule` | `kind`는 `fullDay`, `halfDay`, `custom` 중 하나이며, `durationMinutes: Int`는 확정된 양의 일정 시간이다. 하루·반일의 기준 시간과 입력 방식은 별도 정책으로 정한다. | RT-01, RCN-01에서 복원 |
| `TransportMode` | `walking`, `bus`, `automobile`. 화면 표시명은 도보·버스·자동차다. | RT-01~02, RCN-01, 경로 서비스 |
| `RoutePlan` | `schedule: TripSchedule`, `transportMode: TransportMode`, `stops: [Place]`. 배열 순서가 곧 방문 순서다. 저장과 안내에 넘기는 코스는 한 곳 이상의 방문 장소를 가진다. | RT-01~02, RCN-01 |
| `SavedRoute` | `id: UUID`, `createdAt: Date`, `plan: RoutePlan`. 저장 ID로 목록 행을 식별하고 선택 삭제한다. | RT-01, RCN-01, 저장소 |
| `RouteSegment` | 한 출발지와 목적지 사이의 `distanceMeters: Double`, `expectedTravelTime: TimeInterval`(초), `polyline: [Coordinate]`, `steps: [RouteStep]`. `RouteStep`은 구간 이동 수단·거리·시간과 필요 시 안내 문구 또는 버스 노선·정류장을 담는다. | `Services/Directions`, RT-02 |

- PLN-01의 반경은 `1,000·3,000·5,000·10,000·20,000m` 중 하나다. PLN-02에서는 각 카테고리 안에서 장소 ID 기준으로 Like를 최대 3개까지 보관한다. PLN-03은 Like가 있는 카테고리마다 한 곳을 확정한다.
- RT-01은 새 일정의 확정 장소에만 가까운 순 초기 정렬을 적용한다. RCN-01에서 연 경로와 RT-02에서 순서 변경으로 돌아온 경로는 전달받은 배열 순서를 그대로 편집한다.
- 탐색 좌표와 선택 목록은 일정 작성 중 메모리에 둔다. RT-02는 안내 시작 시 현재 위치를 받아 경로선을 조회하고 다음 방문 장소의 ETA(도착 예정 시각)를 계산한다. 경로선과 갱신 상태는 안내 화면에서 관리하며, 최근 경로에는 방문지 좌표와 확정된 경로 설정을 저장한다.
- 도보와 자동차의 `RouteSegment`는 MapKit 기본 `MKDirections`, 버스는 카카오맵 대중교통 REST API 결과로 만든다. 버스 안내는 경로의 예상 소요 시간과 노선·정류장 정보를 사용한다. [연동 및 개발 범위](./DevelopmentGuide.md#여행-코스-생성과-경로-안내)

## 최근 경로 저장 인터페이스

```swift
protocol RecentRouteStore {
  func fetchRecentRoutes() async throws -> [SavedRoute]
  func save(_ route: SavedRoute) async throws -> SavedRoute
  func deleteRoutes(ids: Set<UUID>) async throws
}
```

| 호출 | 동작 |
| --- | --- |
| `fetchRecentRoutes()` | 생성일이 최신인 순으로 최대 10개를 반환한다. 생성일이 같으면 UUID 문자열로 순서를 고정한다. 조회 성공 시 빈 배열은 저장된 경로가 없음을 뜻하고, 조회 실패는 오류로 전달한다. |
| `save(_:)` | RT-01에서 `안내 시작`을 한 번 실행할 때 UUID와 생성 시각을 만들고, 같은 요청을 재시도할 때 재사용한다. 보관 중인 동일 UUID의 같은 내용은 기존 저장 결과를 반환하고, 내용이 다른 경우는 충돌 오류로 처리한다. 저장 성공 시 호출자가 얻은 `RoutePlan`으로 RT-02를 연다. |
| `deleteRoutes(ids:)` | RCN-01에서 확인한 UUID만 삭제한다. 이미 사라진 ID 또는 빈 집합은 삭제할 항목이 없는 것으로 처리한다. 성공 후 RCN-01에서 목록을 다시 조회한다. |

저장 오류는 화면이 받은 편집 상태와 분리한다. 실패하면 RT-01은 방문 순서와 선택을 유지하고, RCN-01은 마지막으로 표시한 목록을 유지한 채 오류나 재시도 동작을 제공한다. 최근 경로에서 다시 연 `RoutePlan`의 편집은 다음 `안내 시작`에서 새 최근 경로로 기록된다.

## Core Data 엔티티

| 엔티티 | 속성 | 관계 |
| --- | --- | --- |
| `SavedRouteEntity` | `id: String`(UUID 문자열, 고유 제약), `createdAt: Date`, `scheduleKind: String`, `durationMinutes: Integer 64`, `transportMode: String` | `stops`는 방문 항목과의 일대다 관계. 최소 한 곳을 저장한다. |
| `SavedRouteStopEntity` | `position: Integer 32`, `placeID: String`, `name: String`, `category: String`, `latitude: Double`, `longitude: Double`, `openingHours: String?`, `thumbnailURL: String?` | `route`는 역관계다. Core Data 모델에서는 선택값으로 정의하고, 저장소는 방문 항목을 만들 때 한 경로에 연결한다. |

`stops`의 삭제 규칙은 `Cascade`로 설정해 경로 삭제 시 방문 항목도 정리한다. `position`은 저장 시 0부터 연속으로 부여하고, 복원할 때 이 값으로 정렬한다. 같은 장소가 다른 경로에 들어가도 경로별로 장소 이름과 좌표를 보관해 최근 경로를 앱 실행 후 즉시 열 수 있다. [Apple Core Data 연관 데이터 삭제 규칙](https://developer.apple.com/documentation/coredata/nsdeleterule/cascadedeleterule)

`AppDelegate.loadRecentRouteStore()`는 기존 `NSPersistentContainer(name: "GLTT")` 구성으로 저장소를 로드하고, 앱에서 공유할 `RecentRouteStore`를 반환한다. 기존 빈 모델 버전은 보존하고 새 엔티티가 있는 `GLTTV2`로 자동 변환한다. 최근 경로의 조회·쓰기·삭제는 전용 백그라운드 컨텍스트의 `perform`에서 순서대로 처리한다. 이 컨텍스트는 부모 컨텍스트 없이 컨테이너의 영구 저장소에 연결한다. [Apple Core Data 백그라운드 처리](https://developer.apple.com/documentation/coredata/using-core-data-in-the-background), [Apple Core Data 저장 동작](https://developer.apple.com/documentation/coredata/nsmanagedobjectcontext/save())

새 경로를 추가할 때 10개를 초과하는 만큼 가장 오래된 기존 항목을 같은 저장 작업에서 제거한다. 추가와 삭제를 모두 준비한 뒤 한 번 저장하고, 실패하면 컨텍스트의 변경을 되돌린 뒤 오류를 반환한다. 저장 가능한 경로가 10개인 경우에는 새 1개가 추가되고 가장 오래된 기존 경로 1개가 제거된다.

## 테마와 파일 저장

- `AppTheme`은 `system`, `light`, `dark`로 정의한다. `App/Theme`에서 `UserDefaults`에 저장하고 앱 시작 시 복원한다. 저장값이 비어 있거나 지원하지 않는 값이면 `system`을 적용한다.
- 이미지나 다운로드 파일을 오프라인에서 재사용해야 할 때 파일 저장을 추가한다. 최초 경로 저장은 Core Data의 장소 정보와 썸네일 URL로 구성한다. 프로젝트 저장소 정책은 [개발 가이드](./DevelopmentGuide.md#데이터-모델과-저장소)를 따른다.

## 구현 순서와 검증

1. 공용 값 모델과 `RecentRouteStore` 인터페이스를 먼저 정의한다. 추천·경로·최근 경로 담당자는 같은 모델과 예시 데이터를 사용해 화면 작업을 병렬로 진행할 수 있다.
2. 기존 Core Data 모델에 저장 경로와 방문 항목을 추가하고, `CoreDataRecentRouteStore`의 조회·저장·삭제를 구현한다. 수정한 방문 순서와 테마가 앱을 다시 실행한 뒤에도 복원되는지 확인한다.
3. RT-01과 RCN-01에 같은 저장소를 연결한다. 11번째 저장, 같은 저장 요청의 재시도, 여러 저장 요청의 동시 처리, 다중 삭제, 저장 실패 시 롤백을 확인한다.
4. RT-02에 `RoutePlan`과 경로 조회 서비스를 연결한다. 저장 경로가 원래 방문 순서로 열리고, 경로선과 ETA가 현재 위치를 기준으로 새로 계산되는지 확인한다.
