# 공용 모델과 저장 계층 설계

PLN-01~03의 장소 선택, RT-01~02의 경로 설정·안내, RCN-01의 최근 경로 재사용에 사용할 공용 모델과 저장소의 현재 구현을 설명한다. 화면과 외부 API를 연결할 때는 [화면별 개발 계획](./ImplementationPlan.md#화면별-가이드)을 따른다.

## 코드 배치와 의존 관계

| 위치 | 소유할 코드 |
| --- | --- |
| `GLTT/Models/` | 화면과 서비스 사이에서 주고받는 Swift 값 타입. 장소, 일정, 이동 수단, 경로와 최근 경로를 정의한다. |
| `GLTT/Features/Planning/` | 새 일정 흐름의 `PlanningDraft`. 탭 전환과 화면 복귀 시 필요한 현재 선택을 유지한다. |
| `GLTT/Services/Places/`, `GLTT/Services/Directions/` | 외부 연동을 추가할 때 관광공사·카카오맵 응답과 MapKit 결과를 공용 모델로 변환할 위치. |
| `GLTT/Services/Persistence/` | `RecentRouteStore` 인터페이스, `CoreDataRecentRouteStore` 구현, `GLTT.xcdatamodeld`와 엔티티 변환 코드. |
| `GLTT/App/Theme/` | `AppTheme`, `ThemeStore`, UIKit 적용값인 `AppTheme.interfaceStyle`. |

화면은 필요한 공용 모델과 서비스 인터페이스를 화면 전환 코드에서 받는다. 저장소에서 사용하는 `NSManagedObject`나 외부 API의 응답 타입은 각 서비스 안에서 Swift 값으로 변환해 화면에 전달한다.

## 화면과 서비스가 공유하는 모델

| 모델 | 필드와 규칙 | 사용처 |
| --- | --- | --- |
| `Coordinate` | `latitude: Double`, `longitude: Double`. API 연동 코드에서 위도·경도를 서비스가 요구하는 순서로 변환한다. | 위치, 장소, 경로 |
| `PlaceCategory` | `restaurant`, `cafe`, `nature`, `activity`, `culture`. 화면 표시명과 저장용 식별값을 별도로 관리한다. | PLN-01~03, RT-01~02 |
| `Place` | `id: String`(관광공사 장소 식별자), `name: String`, `category: PlaceCategory`, `coordinate: Coordinate`, `openingHours: String?`, `thumbnailURL: URL?`. 영업시간은 받은 문구를 보존한다. | PLN-02~03, RT-01~02, RCN-01 |
| `PlanningDraft` | `origin: Coordinate?`, `radiusMeters: Int?`, `selectedCategories: [PlaceCategory]`, `likedPlacesByCategory: [PlaceCategory: [Place]]`, `selectedPlacesByCategory: [PlaceCategory: Place]`. 같은 일정의 각 단계가 이 상태를 공유한다. | PLN-01~03 |
| `TripSchedule` | `init?(durationMinutes:)`는 0 이하를 거부한다. 일정 시간은 분 단위 양의 정수 하나로 표현하며, 화면의 하루·반일·사용자 지정 옵션은 시간으로 변환해 전달한다. | RT-01, RCN-01에서 복원 |
| `TransportMode` | `walking`, `bus`, `automobile`. 화면 표시명은 도보·버스·자동차다. | RT-01~02, RCN-01, 경로 서비스 |
| `RoutePlan` | `schedule: TripSchedule`, `transportMode: TransportMode`, `stops: [Place]`. 배열 순서가 곧 방문 순서다. 방문지가 없거나 하나라도 좌표가 유효하지 않으면 `init?(schedule:transportMode:stops:)`가 `nil`을 반환한다. | RT-01~02, RCN-01 |
| `SavedRoute` | `id: String`, `createdAt: Date`, `plan: RoutePlan`. 이동 수단과 방문 순서대로 나열한 장소 이름의 SHA-256 해시를 저장 ID로 사용한다. | RT-01, RCN-01, 저장소 |
| `RouteSegment` | 한 출발지와 목적지 사이의 `distanceMeters: Double`, `expectedTravelTime: TimeInterval`(초), `polyline: [Coordinate]`, `steps: [RouteStep]`. `RouteStep`은 이동 수단·거리·시간과 선택값인 안내 문구 및 `busRide`를 담는다. `RouteStep.BusRide`는 노선 번호, 선택값인 노선 유형, 이동 순서대로 정렬된 정류장 이름을 담는다. | `Services/Directions`, RT-02 |

- PLN-01은 `PlanningDraft.availableRadiiMeters`에서 선택지를 가져와 `setRadius(_:)`로 반영하고, `setCategories(_:)`로 선택 카테고리를 갱신한다. 반경을 바꾸면 선택을 보존하며, 카테고리를 해제하면 해당 카테고리의 Like와 확정 장소를 제거한다.
- PLN-02는 `like(_:)`를 호출한다. 선택한 카테고리에 한해 장소 ID 중복을 막고 최대 3개를 저장한다. PLN-03은 `selectPlace(_:)`로 Like 목록에서 한 곳을 확정한 뒤 `confirmedPlaces`를 RT-01에 넘긴다. 이 배열은 카테고리 선택 순서로 반환된다.
- RT-01은 새 일정의 확정 장소에만 가까운 순 초기 정렬을 적용한다. RCN-01에서 연 경로와 RT-02에서 순서 변경으로 돌아온 경로는 전달받은 배열 순서를 그대로 편집한다.
- 탐색 좌표와 선택 목록은 일정 작성 중 메모리에 둔다. RT-02는 안내 시작 시 현재 위치를 받아 경로선을 조회하고 다음 방문 장소의 ETA(도착 예정 시각)를 계산한다. 경로선과 갱신 상태는 안내 화면에서 관리하며, 최근 경로에는 방문지 좌표와 확정된 경로 설정을 저장한다.
- 도보와 자동차의 `RouteSegment`는 MapKit 기본 `MKDirections`, 버스는 카카오맵 대중교통 REST API 결과로 만든다. 버스 안내는 경로의 예상 소요 시간과 노선·정류장 정보를 사용한다. [연동 및 개발 범위](./DevelopmentGuide.md#여행-코스-생성과-경로-안내)

## 최근 경로 저장 인터페이스

```swift
nonisolated protocol RecentRouteStore {
  func fetchRecentRoutes() async throws -> [SavedRoute]
  func save(_ route: SavedRoute) async throws -> SavedRoute
  func deleteRoutes(ids: Set<SavedRoute.ID>) async throws
}
```

| 호출 | 동작 |
| --- | --- |
| `fetchRecentRoutes()` | 저장 시각 내림차순으로 최대 10개를 반환한다. 시각이 같으면 저장 ID 문자열 내림차순을 사용한다. 조회 성공 시 빈 배열은 저장된 경로가 없음을 뜻하며, 잘못된 경로 데이터를 읽으면 `RecentRouteStoreError.invalidSavedRoute`를 전달한다. |
| `save(_:)` | RT-01에서 `안내 시작`을 누를 때 `SavedRoute(plan:)`을 만들고, 같은 요청을 재시도할 때 해당 값을 재사용한다. 이동 수단과 장소 이름, 방문 순서가 같은 경로를 다시 저장하면 기존 항목을 최신 일정과 저장 시각으로 갱신한다. 성공한 `SavedRoute`의 `plan`으로 RT-02를 연다. |
| `deleteRoutes(ids:)` | RCN-01에서 확인한 저장 ID에 해당하는 경로를 삭제한다. 이미 사라진 ID 또는 빈 집합은 삭제할 항목이 없는 것으로 처리한다. 성공 후 RCN-01에서 목록을 다시 조회한다. |

RT-01과 RCN-01은 `try await appDelegate.loadRecentRouteStore()`가 돌려주는 같은 저장소를 사용하도록 연결한다. 처음 요청할 때 저장소를 로드하며, 로드에 실패하면 다음 호출에서 다시 시도할 수 있다. 저장에 실패하면 RT-01은 편집값을 유지하고, RCN-01은 마지막 목록을 유지한 채 오류와 재시도를 표시한다. 최근 경로에서 다시 연 `RoutePlan`의 편집은 다음 `안내 시작`에서 새 최근 경로로 기록한다.

## Core Data 엔티티

| 엔티티 | 속성 | 관계 |
| --- | --- | --- |
| `SavedRouteEntity` | `id: String`(SHA-256 해시 문자열, 고유 제약), `createdAt: Date`, `durationMinutes: Integer 64`, `transportMode: String` | `stops`는 방문 항목과의 일대다 관계. 최소 한 곳을 저장한다. |
| `SavedRouteStopEntity` | `position: Integer 32`, `placeID: String`, `name: String`, `category: String`, `latitude: Double`, `longitude: Double`, `openingHours: String?`, `thumbnailURL: String?` | `route`는 역관계다. Core Data 모델에서는 선택값으로 정의하고, 저장소는 방문 항목을 만들 때 한 경로에 연결한다. |

`stops`의 삭제 규칙은 `Cascade`로 설정해 경로 삭제 시 방문 항목도 정리한다. `position`은 저장 시 0부터 연속으로 부여하고, 복원할 때 이 값으로 정렬한다. 같은 장소가 다른 경로에 들어가도 경로별로 장소 이름과 좌표를 보관해 최근 경로를 앱 실행 후 즉시 열 수 있다. [Apple Core Data 연관 데이터 삭제 규칙](https://developer.apple.com/documentation/coredata/nsdeleterule/cascadedeleterule)

`AppDelegate.loadRecentRouteStore()`는 기존 `NSPersistentContainer(name: "GLTT")` 구성으로 저장소를 로드하고, 앱에서 공유할 `RecentRouteStore`를 반환한다. 현재 모델 버전은 `GLTTV4`다. 이전 버전의 저장소를 자동 변환하며, `GLTTV2`의 경로에서는 일정 시간, 이동 수단, 방문 장소와 순서를 복원한다. 최근 경로의 조회·쓰기·삭제는 전용 백그라운드 컨텍스트의 `perform`에서 순서대로 처리한다. 이 컨텍스트는 부모 컨텍스트 없이 컨테이너의 영구 저장소에 연결한다. [Apple Core Data 백그라운드 처리](https://developer.apple.com/documentation/coredata/using-core-data-in-the-background), [Apple Core Data 저장 동작](https://developer.apple.com/documentation/coredata/nsmanagedobjectcontext/save())

기존 UUID 기록은 저장소가 처음 접근할 때 해시 ID로 변환한다. 같은 경로로 판정되는 기록이 여러 개면 가장 최근 항목을 남긴다.

새 경로를 추가할 때 10개를 초과하는 만큼 가장 오래된 기존 항목을 같은 저장 작업에서 제거한다. 추가와 삭제를 모두 준비한 뒤 한 번 저장하고, 실패하면 컨텍스트의 변경을 되돌린 뒤 오류를 반환한다. 저장 가능한 경로가 10개인 경우에는 새 1개가 추가되고 가장 오래된 기존 경로 1개가 제거된다.

## 테마와 파일 저장

- `AppTheme`은 `system`, `light`, `dark`로 정의한다. `ThemeStore.theme`이 `UserDefaults`에서 읽고 쓰며, 빈 값이나 지원하지 않는 값은 `system`으로 처리한다. `SceneDelegate`는 창을 연결할 때 복원된 테마의 `interfaceStyle`을 적용한다.
- 이미지나 다운로드 파일을 오프라인에서 재사용해야 할 때 파일 저장을 추가한다. 최초 경로 저장은 Core Data의 장소 정보와 썸네일 URL로 구성한다. 프로젝트 저장소 정책은 [개발 가이드](./DevelopmentGuide.md#데이터-모델과-저장소)를 따른다.

## 검증과 화면 연결

공용 모델과 저장 계층은 iOS 빌드와 임시 SQLite 저장소로 검증했다. 초기 빈 모델과 `GLTTV2`에서 `GLTTV3`로 변환한 뒤 기존 경로를 복원하고 새 경로를 저장하는 흐름, 11번째 저장, 동일 요청 재시도, 동시 저장, 선택 삭제, 저장 실패 후 변경 되돌리기를 확인했다.

1. PLN-01~03은 같은 `PlanningDraft`를 사용해 화면 전환 시 선택을 전달한다.
2. RT-01과 RCN-01에 공용 저장소를 연결하고, 화면에서 저장 성공·실패·재시도와 선택 삭제를 확인한다.
3. RT-02에 `RoutePlan`과 경로 조회 서비스를 연결한다. 저장 경로가 원래 방문 순서로 열리고, 경로선과 ETA가 현재 위치를 기준으로 새로 계산되는지 확인한다.
