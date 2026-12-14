# 귤렁뚱땅 개발 가이드

이 문서는 개발 요구사항과 [앱 기획 통합 명세 v1.9](../product/GyulleongttungttangAppSpecification.md)를 바탕으로 목표 디렉토리 구조, 화면별 스토리보드, 구현 순서를 정리한다. 화면 동작과 예외 조건은 명세의 화면 ID와 요구사항 ID를 따라 확인한다. POI와 이동 수단별 경로의 연동 대상은 이 가이드에 명시한 서비스를 사용한다. Swift 코드 작성 규칙은 [AGENTS.md](../../AGENTS.md#swift-스타일-가이드)와 [Swift 스타일 가이드 원본](./SwiftStyleGuide.md)을 따른다.

화면 작업을 시작할 때는 [화면별 가이드 및 구현 계획](./ImplementationPlan.md)에서 대상 화면, 선행 작업, 완료 기준을 확인한다. 화면마다 같은 방식으로 처리해야 하는 UI, 화면 전환, 데이터 전달, 저장과 오류 처리는 [공통 구현 가이드](./CommonImplementationGuide.md)를 따른다.

## 목표 디렉토리 구조

단일 `GLTT` 앱 타깃에서 UIKit, Storyboard, Auto Layout을 사용한다. 독립 화면 7개에 스토리보드를 하나씩 두고, 각 스토리보드와 화면을 제어하는 `ViewController`를 같은 폴더에 둔다. 화면의 뷰 배치는 스토리보드에서 Auto Layout 제약 조건으로 정의하고, `ViewController`에서 데이터에 따른 화면 상태를 처리한다.

```text
est-3jo-odiga/
├── AGENTS.md
├── docs/
│   ├── product/
│   │   └── GyulleongttungttangAppSpecification.md
│   └── agents/
│       ├── CommonImplementationGuide.md
│       ├── DevelopmentGuide.md
│       ├── ImplementationPlan.md
│       ├── screens/                        # 독립 화면 7개의 기능 개발 가이드
│       ├── SharedDataDesign.md
│       └── SwiftStyleGuide.md
├── GLTT.xcodeproj/
├── GLTT/
│   ├── App/
│   │   ├── AppDelegate.swift
│   │   ├── SceneDelegate.swift
│   │   ├── Navigation/                     # 탭 구성과 화면 전환
│   │   └── Theme/                          # 시스템·라이트·다크 테마
│   │       ├── AppTheme+UIKit.swift
│   │       └── ThemeStore.swift
│   ├── Features/
│   │   ├── Home/                           # HOM-01 · 홈
│   │   │   ├── Home.storyboard
│   │   │   └── HomeViewController.swift
│   │   ├── Planning/
│   │   │   ├── PlanningDraft.swift         # 탐색 조건과 선택 상태
│   │   │   ├── SearchFilters/              # PLN-01 · 탐색 범위와 카테고리
│   │   │   │   ├── SearchFilters.storyboard
│   │   │   │   └── SearchFiltersViewController.swift
│   │   │   ├── Recommendations/           # PLN-02 · 랜덤 추천과 Like/Pass
│   │   │   │   ├── Recommendations.storyboard
│   │   │   │   └── RecommendationsViewController.swift
│   │   │   └── PlaceSelection/             # PLN-03 · 카테고리별 장소 확정
│   │   │       ├── PlaceSelection.storyboard
│   │   │       └── PlaceSelectionViewController.swift
│   │   ├── Route/
│   │   │   ├── Setup/                      # RT-01 · 일정, 이동 수단, 방문 순서
│   │   │   │   ├── RouteSetup.storyboard
│   │   │   │   └── RouteSetupViewController.swift
│   │   │   └── Guidance/                   # RT-02 · 지도와 경로 안내
│   │   │       ├── RouteGuidance.storyboard
│   │   │       └── RouteGuidanceViewController.swift
│   │   └── RecentRoutes/                   # RCN-01 · 최근 경로 목록
│   │       ├── RecentRoutes.storyboard
│   │       └── RecentRoutesViewController.swift
│   ├── Models/
│   │   ├── Place.swift
│   │   ├── RoutePlan.swift
│   │   └── RouteSegment.swift
│   ├── Services/
│   │   ├── Location/                       # 위치 권한과 실시간 위치 갱신
│   │   ├── Networking/                     # 공통 HTTP 요청과 JSON 변환
│   │   │   └── HTTPClient.swift
│   │   ├── Places/                         # 한국관광공사 관광정보 조회와 추천
│   │   ├── Weather/                        # 추천에 사용할 날씨 정보 조회
│   │   ├── Directions/                     # MapKit 도보·자동차, 카카오맵 버스 경로
│   │   └── Persistence/                    # 최근 경로 저장·조회·삭제
│   │       ├── CoreDataRecentRouteStore.swift
│   │       ├── GLTT.xcdatamodeld/
│   │       ├── RecentRouteStore.swift
│   │       └── SavedRouteEntity.swift
│   ├── Resources/
│   │   ├── Assets.xcassets/
│   │   └── Base.lproj/
│   │       ├── Main.storyboard              # 앱 진입점과 탭바, 지정 담당자만 수정
│   │       └── LaunchScreen.storyboard      # 앱 실행 화면
│   └── Info.plist
└── GLTTTests/                               # 테스트 타깃을 추가할 때 생성
```

이 트리는 앱의 구현 목표를 보여준다. 현재 공용 모델, `PlanningDraft`, 최근 경로 저장소, 테마 저장 코드와 공통 HTTP 요청 코드가 구현되어 있다. `AppDelegate.swift`와 `SceneDelegate.swift`의 현재 위치는 `GLTT/` 바로 아래다. 화면별 스토리보드와 외부 서비스는 화면 구현 순서에 따라 추가한다.

## 화면 연결과 상태

- `Main.storyboard`를 앱 진입점으로 사용하고, `App/Navigation`에서 일정 만들기 탭의 홈과 최근 경로 탭의 목록을 연결한다. 각 화면 스토리보드에 시작 화면을 지정하고 화면 전환 시 `UIStoryboard`로 불러온다. `LaunchScreen.storyboard`는 앱 실행 화면으로 사용한다. [Apple의 스토리보드 시작 화면 문서](https://developer.apple.com/documentation/uikit/uistoryboard/instantiateinitialviewcontroller%28%29)
- `Main.storyboard`에서 바꿔야 하는 연결은 지정 담당자 한 명이 반영한다. [공통 구현 가이드](./CommonImplementationGuide.md#uikit-화면-테마-화면-전환)
- 새 일정은 `HOM-01 → PLN-01 → PLN-02 → PLN-03 → RT-01 → RT-02` 순으로 진행한다. 최근 경로 항목에서 진입하면 `RCN-01 → RT-01`로 합류한다. 두 흐름은 같은 `RouteSetup.storyboard`를 사용한다. 안내 중 순서 변경은 `RT-01`, 안내 종료는 `HOM-01`로 연결한다.
- `PLN-01-P01` 위치 권한 안내는 `SearchFilters`, `PLN-02-E01` 추천 예외 상태는 `Recommendations`에서 처리한다. `RCN-01-S01` 편집과 `RCN-01-E01` 빈 목록은 `RecentRoutes` 화면의 상태다. 도보·버스·자동차 안내와 하단 패널의 접힘·펼침은 `RouteGuidance` 안에서 전환한다.

## 기능별 책임

### 위치 기반 서비스

`Services/Location`에서 Core Location으로 위치 권한 상태와 GPS 기반 위치 갱신을 처리한다. 현재 위치는 제주 내 추천 장소 탐색의 기준으로 쓰고, 경로 안내 중에는 위치 변화를 실시간으로 반영한다. `Route/Guidance`는 MapKit으로 현재 위치, 방문 순서가 표시된 장소 핀, 이동 경로를 지도에 표시한다. 위치 권한 거부 시 `PLN-01-P01`의 안내 흐름을 따른다.

### 동적 POI 추천

POI(Point of Interest)는 관광지, 식당, 카페처럼 방문할 만한 장소를 뜻한다. `Services/Places`는 한국관광공사 국문 관광정보 서비스(`KorService2`)를 사용한다. 위치 기반 관광정보 조회에 현재 경도(`mapX`), 위도(`mapY`), 탐색 반경(`radius`, 미터)을 전달해 제주 내 후보를 조회한다. 장소 소개나 이미지가 필요하면 같은 서비스의 상세 조회를 사용한다. 영업시간은 응답에 값이 있을 때 원문 형태로 표시한다. [공공데이터포털 한국관광공사_국문 관광정보 서비스_GW](https://www.data.go.kr/data/15101578/openapi.do)

앱에서 사용자가 선택한 관심사와 탐색 범위, 현재 위치, 시간대, `Services/Weather`에서 조회한 날씨를 조합해 추천 후보를 정한다. `PLN-02`는 이 후보를 랜덤 카드로 보여준다.

`Features/Planning`은 탐색 범위, 선택 카테고리, Like한 장소를 단계 간에 공유한다. 탐색 범위를 다시 설정할 때는 명세에 따라 기존 선택을 유지한다. 카테고리당 Like는 최대 3개이며, 전체 Like가 0개면 다음 단계로 이동할 수 없다. 최종 확정에서는 Like가 있는 카테고리별로 한 곳을 선택해 경로 설정에 넘긴다.

### 여행 코스 생성과 경로 안내

- **`Route/Setup`** — 확정한 장소로 하루·반일·사용자 지정 일정의 코스를 제안한다. 일정에 쓸 수 있는 시간과 도보·버스·자동차별 이동 시간을 고려하고, 사용자가 이동 수단과 방문 순서를 조정할 수 있게 한다.
- **`Services/Directions` · 도보와 자동차** — MapKit 기본 API인 `MKDirections`만 사용한다. `transportType`에 도보는 `.walking`, 자동차는 `.automobile`을 지정해 경로, 거리, 예상 소요 시간을 조회한다. [Apple MapKit 경로 조회](https://developer.apple.com/documentation/mapkit/mkdirections), [Apple MapKit 이동 수단 유형](https://developer.apple.com/documentation/mapkit/mkdirectionstransporttype)
- **`Services/Directions` · 버스** — 카카오맵 REST API의 대중교통 경로 조회(`GET /v2/routing/publictraffic`)에 출발지와 도착지 좌표를 전달한다. 응답의 버스 경로(`BUS`)에서 노선, 정류장, 환승, 거리, 예상 소요 시간과 지도 표시용 좌표를 사용한다. 기획 명세의 `REQ-NF-009`에 있는 정류장별 실시간 버스 도착 예측은 2차 개발을 포함해 개발 범위에서 제외한다. [카카오맵 REST API 대중교통 경로 조회](https://developers.kakao.com/docs/ko/kakaomap/rest-api#transit)
- **`Route/Guidance`** — 지도 위 경로, 이동 수단별 타임라인, 구간별 거리와 소요 시간, 다음 방문 장소의 ETA(도착 예정 시각)를 표시한다. 버스 이용 시에는 카카오맵 경로 조회 결과의 예상 소요 시간을 기준으로 이 시각을 계산한다. 다음 방문 장소의 ETA는 30초마다 자동 갱신하고 수동 갱신도 지원한다.

### 데이터 모델과 저장소

`Models/`에 장소, 여행 일정, 경로, 이동 수단에 필요한 데이터 모델을 정의한다. 앱을 다시 실행해도 필요한 데이터는 유형에 맞는 저장소에 영구 저장한다. **SwiftData는 사용하지 않는다.**

필드, Core Data 엔티티와 화면에 제공할 인터페이스는 [공용 모델과 저장 계층 설계](./SharedDataDesign.md)를 따른다.

| 저장소 | 저장할 데이터 |
| --- | --- |
| Core Data | 최근 경로처럼 조회·수정·삭제하는 구조화된 데이터. 일정 시간(분), 방문 장소와 순서, 이동 수단을 저장해 경로를 다시 열 수 있게 한다. |
| UserDefaults | 테마 선택처럼 작은 사용자 설정값. |
| 바이너리 파일 | 오프라인 재사용을 위해 보관할 이미지나 다운로드한 파일이 필요한 경우에 사용한다. |

`RecentRoutes`는 최신순 목록, 다시 열기, 선택 삭제를 처리한다. `Services/Persistence`는 최근 경로를 최대 10개로 유지한다. 11번째 경로를 저장할 때는 가장 오래된 경로 삭제와 새 경로 추가를 한 번의 저장으로 처리한다.

## 구현 순서

1. **앱 뼈대와 화면 전환** — UIKit과 화면별 스토리보드로 홈·최근 경로 탭을 연결한다. Auto Layout으로 화면을 배치하고, 새 일정과 최근 경로가 같은 경로 설정 화면으로 진입하는 흐름을 확인한다.
2. **위치와 장소 추천** — 위치 권한과 실시간 위치 갱신을 구현하고, 한국관광공사 API에서 제주 POI 후보를 가져온다. 관심사, 위치, 시간대, 날씨에 따라 추천 후보가 달라지는지 확인한다. 권한 거부, 추천 예외, Like 제한, 카테고리별 장소 확정도 점검한다.
3. **코스 생성과 저장** — 하루·반일·사용자 지정 일정과 이동 수단별 코스를 구현하고, 방문 순서를 조정할 수 있게 한다. 구현된 `RecentRouteStore`를 경로 설정과 최근 경로 화면에 연결해 저장·복원·선택 삭제를 검증한다.
4. **지도와 경로 안내** — MapKit에 현재 위치와 경로를 표시한다. 도보·자동차는 `MKDirections`, 버스는 카카오맵 대중교통 조회 결과로 각각 타임라인과 ETA를 구성한다. 제주 내 출발지와 도착지를 기준으로 각 이동 수단의 경로 표시와 소요 시간을 확인한다.
