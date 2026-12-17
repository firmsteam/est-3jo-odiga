# 귤렁뚱땅 구현 로드맵

범위는 제주 내 장소 추천부터 코스 설정, 지도 안내, 최근 경로 재사용까지다. [앱 기획 통합 명세 v1.9](../product/GyulleongttungttangAppSpecification.md)는 화면 동작과 요구사항 ID의 근거이며, [개발 가이드](./DevelopmentGuide.md)는 구현 구조와 최신 개발 범위의 근거다. 아래 순서는 화면과 서비스의 선행 작업 관계를 기준으로 한다.

## 현재 진행 상태

2026년 12월 17일 `develop` 기준. 홈에서 탐색 조건과 추천을 거쳐 장소 확정 화면까지 연결되어 있다. 다음 통합 목표는 **확정한 장소로 경로를 저장하고 최근 경로에서 다시 여는 흐름**이다. [기준 커밋 `02d4a4e`](https://github.com/firmsteam/est-3jo-odiga/commit/02d4a4e)

| 화면 | `develop` 반영 내용 | 남은 연결과 확인 |
| --- | --- | --- |
| HOM-01 · 홈 | 랜덤·직접 시작, 시스템·라이트·다크 테마 메뉴와 선택값 복원 | 앱 시작 시 홈이 열리도록 진입 탭을 확인하고, 시연용 개발 탭의 노출 범위를 정한다. [홈 PR #44](https://github.com/firmsteam/est-3jo-odiga/pull/44) · [다크 모드 PR #50](https://github.com/firmsteam/est-3jo-odiga/pull/50) |
| PLN-01 · 탐색 조건 | 위치 권한과 재시도, 단계형 거리 슬라이더, 카테고리 다중 선택, 추천 화면에 조건 전달 | 실제 기기에서 권한 거부 후 설정 복귀, 좌표 수신 실패 후 재시도, 범위 재설정 시 이전 선택을 확인한다. [위치 PR #31](https://github.com/firmsteam/est-3jo-odiga/pull/31) · [탐색 화면 PR #44](https://github.com/firmsteam/est-3jo-odiga/pull/44) |
| PLN-02 · 랜덤 추천 | 관광공사 조회, 카드 스와이프·Like/Pass, 빈 결과와 재시도, 장소 확정으로 이동 | 실제 제주 좌표에서 조회 결과와 예외를 확인한다. 날씨 제공처와 추천 조건의 우선순위를 정한다. [관광정보 PR #43](https://github.com/firmsteam/est-3jo-odiga/pull/43) · [장소 확정 연결 PR #47](https://github.com/firmsteam/est-3jo-odiga/pull/47) |
| PLN-03 · 장소 확정 | Like한 카테고리별 후보 목록과 장소 선택, 확정 장소와 출발 좌표를 넘기는 콜백 | `다음`에서 경로 설정을 열고 확정 장소와 출발 좌표를 전달한다. [장소 확정 PR #39](https://github.com/firmsteam/est-3jo-odiga/pull/39) |
| RT-01 · 경로 설정 | 스토리보드와 시작 컨트롤러 | 새 일정과 최근 경로를 같은 화면으로 연결한다. 일정 시간·이동 수단·방문 순서를 설정해 `RoutePlan`을 만들고 저장한다. |
| RT-02 · 경로 안내 | MapKit 지도와 접고 펼칠 수 있는 하단 패널, 카카오 버스 경로 조회 서비스 | 저장한 `RoutePlan`을 받아 이동 수단별 경로선·타임라인·도착 예정 시각을 연결한다. 팀의 하단 타임라인과 자동차 경로 작업은 별도 브랜치에서 확인할 수 있다. [지도 화면 PR #36](https://github.com/firmsteam/est-3jo-odiga/pull/36) · [버스 경로 PR #41](https://github.com/firmsteam/est-3jo-odiga/pull/41) · [안내 작업 브랜치](https://github.com/firmsteam/est-3jo-odiga/tree/feature/route-guidance-timeline-layout) |
| RCN-01 · 최근 경로 | Core Data 목록·선택 삭제, 빈 상태와 오류 표시 | 저장한 경로를 탭하면 경로 설정으로 이동해 일정 시간·이동 수단·방문 순서를 복원한다. [최근 경로 PR #35](https://github.com/firmsteam/est-3jo-odiga/pull/35) |

## 화면별 가이드

| 화면 | 개발 가이드 | 선행 작업과 결과 |
| --- | --- | --- |
| HOM-01 · 홈 | [홈](./screens/HomeDevelopmentGuide.md) | 앱 진입점과 탭 연결 → 테마 선택, 일정 만들기 시작 |
| PLN-01 · 거리 및 카테고리 선택 | [탐색 조건](./screens/SearchFiltersDevelopmentGuide.md) | 위치 권한과 현재 좌표 → 탐색 반경과 선택 카테고리 |
| PLN-02 · 랜덤 추천 | [장소 추천](./screens/RecommendationsDevelopmentGuide.md) | 탐색 조건과 관광공사 장소 데이터 → 카테고리별 Like 목록 |
| PLN-03 · 카테고리별 장소 확정 | [장소 확정](./screens/PlaceSelectionDevelopmentGuide.md) | 카테고리별 Like 목록 → 카테고리당 방문 장소 한 곳 |
| RT-01 · 경로 설정 | [경로 설정](./screens/RouteSetupDevelopmentGuide.md) | 확정 장소 또는 저장 경로 → 일정·이동 수단·방문 순서 설정과 저장 |
| RT-02 · 경로 안내 | [경로 안내](./screens/RouteGuidanceDevelopmentGuide.md) | 저장한 경로와 현재 위치 → 지도·타임라인·다음 장소 도착 예정 시각 |
| RCN-01 · 최근 경로 | [최근 경로](./screens/RecentRoutesDevelopmentGuide.md) | 저장소 → 최신순 목록, 선택 삭제, RT-01 재진입 |

```mermaid
flowchart LR
  Home["HOM-01 홈"] --> Filters["PLN-01 탐색 조건"]
  Filters --> Recommendations["PLN-02 랜덤 추천"] --> Selection["PLN-03 장소 확정"]
  Recommendations -->|범위 재설정| Filters
  Selection --> Setup["RT-01 경로 설정"]
  Home <-->|탭 전환| Recent["RCN-01 최근 경로"]
  Recent -->|저장 경로 열기| Setup
  Setup -->|저장 성공| Guidance["RT-02 경로 안내"]
  Guidance -->|순서 변경| Setup
  Guidance -->|안내 종료| Home
```

## 공통 구현 기준

공용 모델·일정 작성 상태·최근 경로 저장소·앱 시작 시 테마 복원은 구현됐다. 화면을 연동할 때 이 기능을 재사용한다. 통합 검증에서는 권한 분기, 입력값 유지, 저장 복원, 이전 요청의 늦은 응답 처리를 점검한다. [공용 모델과 저장 계층](./SharedDataDesign.md) · [공통 구현 가이드](./CommonImplementationGuide.md)

## 남은 구현 순서와 완료 기준

| 단계 | 작업과 선행 조건 | 완료 기준 |
| --- | --- | --- |
| 1. 경로 설정·저장 | 장소 확정에서 RT-01을 열고, 예시 장소로 일정 시간·이동 수단·방문 순서를 선택해 `RoutePlan`을 저장한다. 최근 경로에서 같은 화면을 열도록 연결한다. | 예시 장소로 일정을 한 번 저장한 뒤 앱을 다시 실행해 최근 경로에서 같은 시간·이동 수단·방문 순서로 열 수 있다. 11번째 경로 저장과 선택 삭제도 확인한다. |
| 2. 지도·안내 | 1단계와 병렬로 예시 `RoutePlan`과 경로 구간으로 화면을 검증한다. 이후 저장한 경로와 MapKit 도보·자동차, 카카오 버스 결과를 연결한다. | 제주 예시 구간에서 각 이동 수단의 경로선·타임라인이 표시된다. 다음 방문지 도착 예정 시각, 순서 변경, 안내 종료를 확인한다. |
| 3. 통합 검증 | 1·2단계 연결 후 홈에서 실제 위치와 관광정보로 전체 흐름을 점검한다. `Main.storyboard` 시작 탭과 개발용 탭의 처리는 지정 담당자가 반영한다. | 권한 허용 → 조건 선택 → 추천·장소 확정 → 저장·안내 → 최근 경로 재사용이 이어진다. 권한 거부 후 복귀, 조회 0건과 실패, 위치 재시도, Like 제한, 저장 실패, 시스템·라이트·다크를 확인한다. |

GitHub Projects에서는 위 단계의 작업을 기존 [팀 분담](./ScreenWorkAllocation.md#담당자별-배분)에 따라 나눌 수 있다. 각 카드에 선행 작업과 완료 조건을 적고, 실제 기기나 시뮬레이터에서 완료 조건을 재현한 결과를 연결한다.

## 세부 정책 확인 항목

- **표기** — 홈 소개 문구와 카테고리 이름의 구분 기호가 명세 예시와 설명에서 다르다. 홈은 확정 표기가 달린 상세 설명의 문구를 기준으로 하고, 카테고리 표기는 PLN-01~03에서 하나로 맞춘다. [명세 원문 대조 메모](../product/GyulleongttungttangAppSpecification.md#원문-대조-메모)
- **추천 조건** — 날씨 제공처와 추천 조건별 우선순위는 명세에 구체화되어 있지 않다. 예시 입력으로 시간대·날씨에 따른 후보 변경을 확인하고, 실제 연동 시 앱 카테고리 매핑과 누락 데이터 처리 기준을 정한다. [PLN-02 개발 가이드](./screens/RecommendationsDevelopmentGuide.md)
- **코스와 안내** — 하루·반일의 기준 시간, 사용자 지정 시간 입력 방식, 장소 도착 판정과 마지막 장소 도착 후 화면 상태는 구현 세부 정책으로 남겨 둔다. [RT-01 개발 가이드](./screens/RouteSetupDevelopmentGuide.md), [RT-02 개발 가이드](./screens/RouteGuidanceDevelopmentGuide.md)
