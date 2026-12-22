# 귤렁뚱땅 화면별 개발 계획

범위는 제주 내 장소 추천부터 코스 설정, 지도 안내, 최근 경로 재사용까지다. [앱 기획 통합 명세 v1.9](../product/GyulleongttungttangAppSpecification.md)는 화면 동작과 요구사항 ID의 근거이며, [개발 가이드](./DevelopmentGuide.md)는 구현 구조와 최신 개발 범위의 근거다. 아래 순서는 화면과 서비스의 선행 작업 관계를 기준으로 한다.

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

공용 모델·일정 작성 상태·최근 경로 저장소·앱 시작 시 테마 복원은 구현됐다. 화면 작업에서 이 기능을 연결한다. 5단계에서는 화면별 완료 기준과 함께 권한 분기, 입력값 유지, 저장 복원, 늦은 응답 처리를 점검한다. [공용 모델과 저장 계층](./SharedDataDesign.md), [공통 구현 가이드](./CommonImplementationGuide.md)

## 구현 순서와 단계별 완료 기준

| 단계 | 작업 | 완료 기준 |
| --- | --- | --- |
| 1. 화면 뼈대 | 7개 스토리보드와 시작 컨트롤러를 등록하고, 홈의 테마 메뉴를 `ThemeStore`에 연결한다. 홈·최근 경로 탭을 구성할 때 필요한 `Main.storyboard` 변경은 지정 담당자가 반영한다. | 앱이 홈으로 시작하고 탭 전환이 된다. 새 일정과 최근 경로가 동일한 RT-01 화면을 열 수 있다. |
| 2. 위치와 추천 | PLN-01~03이 같은 `PlanningDraft`를 쓰도록 연결하고, 권한과 예시 데이터 흐름을 확인한 뒤 관광공사 API를 연동한다. | 권한 거부 후 홈으로 복귀할 수 있다. 세 가지 추천 예외, 카테고리당 Like 최대 3개, 전체 Like 0개 제한, 카테고리당 한 곳 확정이 동작한다. |
| 3. 경로 설정과 저장 | 화면에서 일정 시간·이동 수단·방문 순서를 확정해 `RoutePlan`을 만든다. RT-01 저장과 RCN-01 목록·편집·복원을 `RecentRouteStore`에 연결한다. | 일정 시간, 방문 순서와 이동 수단이 앱 재실행 후에도 복원된다. 11번째 저장 시 가장 오래된 항목만 제거되며, 삭제 확인 후 선택한 항목만 사라진다. |
| 4. 지도와 경로 안내 | 현재 위치와 방문 장소 핀, 이동 수단별 경로 조회, 접힘·펼침 상태, 도착 예정 시각 갱신을 구현한다. | 도보·버스·자동차의 제주 구간에서 지도 경로와 타임라인을 확인한다. 30초 자동 갱신, 수동 갱신, 다음 구간 전환, 순서 변경 및 홈 복귀가 동작한다. |
| 5. 통합 검증 | 권한·빈 결과·저장 실패를 포함해 사용자 흐름 전체를 점검한다. | 기준 화면 크기인 iPhone 393 × 852pt에서 시스템·라이트·다크 테마와 스토리보드 연결을 확인한다. 위치 허용 → 일정 생성 → 안내 → 최근 경로 재사용·삭제가 이어진다. |

## 세부 정책 확인 항목

- **표기** — 홈 소개 문구와 카테고리 이름의 구분 기호가 명세 예시와 설명에서 다르다. 홈은 확정 표기가 달린 상세 설명의 문구를 기준으로 하고, 카테고리 표기는 PLN-01~03에서 하나로 맞춘다. [명세 원문 대조 메모](../product/GyulleongttungttangAppSpecification.md#원문-대조-메모)
- **추천 조건** — 날씨 제공처와 추천 조건별 우선순위는 명세에 구체화되어 있지 않다. 예시 입력으로 시간대·날씨에 따른 후보 변경을 확인하고, 실제 연동 시 앱 카테고리 매핑과 누락 데이터 처리 기준을 정한다. [PLN-02 개발 가이드](./screens/RecommendationsDevelopmentGuide.md)
- **코스와 안내** — 하루·반일의 기준 시간, 사용자 지정 시간 입력 방식, 장소 도착 판정과 마지막 장소 도착 후 화면 상태는 구현 세부 정책으로 남겨 둔다. [RT-01 개발 가이드](./screens/RouteSetupDevelopmentGuide.md), [RT-02 개발 가이드](./screens/RouteGuidanceDevelopmentGuide.md)
