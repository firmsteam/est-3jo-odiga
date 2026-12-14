# RCN-01 최근 경로 개발 가이드

`GLTT/Features/RecentRoutes/`의 `RecentRoutes.storyboard`와 `RecentRoutesViewController.swift`에서 구현한다. `RCN-01-S01` 편집과 `RCN-01-E01` 빈 목록은 같은 화면의 상태다. 요구사항 `REQ-RCN-001`~`004`, `REQ-NF-002`를 적용한다. [RCN-01 화면 명세](../../product/GyulleongttungttangAppSpecification.md#rcn-01), [편집 모드 명세](../../product/GyulleongttungttangAppSpecification.md#rcn-01-s01), [빈 목록 명세](../../product/GyulleongttungttangAppSpecification.md#rcn-01-e01)

## 기능과 상태 전환

| 화면 상태 | 표시와 처리 |
| --- | --- |
| 일반 목록 | 공용 `RecentRouteStore.fetchRecentRoutes()`에서 최대 10개를 최신순으로 받는다. 각 행에 `SavedRoute.createdAt`, `plan.stops`의 장소명과 개수, `plan.transportMode`를 표시한다. 탭바와 `편집`을 표시한다. |
| 편집 모드 | 탭바를 숨기고 `완료`, 행별 체크박스, 최대 저장 개수 안내를 표시한다. 여러 경로를 선택할 수 있고 `삭제 (개수)`는 선택이 0개일 때 비활성화한다. `완료`로 일반 목록에 복귀한다. |
| 빈 목록 | “최근 경로가 없습니다. 새로운 일정을 생성해보세요.”와 `일정 만들기` 버튼을 표시한다. 편집 버튼을 숨기고 탭바를 표시한다. |

- 일반 목록의 항목을 탭하면 해당 `SavedRoute.plan`을 [RT-01](./RouteSetupDevelopmentGuide.md)으로 전달한다. 일정 시간, 이동 수단, 방문 순서는 저장된 값으로 열고, 목록으로 돌아올 때 다시 조회한다.
- 편집 모드에서 `삭제`를 누르면 확인 팝업을 표시한다. 취소하면 목록과 선택 상태를 유지한다. 확인하면 선택한 `SavedRoute.id`의 집합을 `deleteRoutes(ids:)`에 넘기고 다시 조회한다. 조회 결과가 0개면 빈 목록으로 전환한다. 실패하면 현재 목록을 보존하고 재시도할 수 있게 한다. [저장 인터페이스](../SharedDataDesign.md#최근-경로-저장-인터페이스)
- 탭바의 `일정 만들기` 또는 빈 목록의 같은 이름 버튼은 [HOM-01](./HomeDevelopmentGuide.md)로 연결한다. 정상적으로 조회한 0건과 조회 오류는 서로 다른 상태로 처리한다.

## 구현 순서와 완료 기준

1. 저장 경로가 0개, 1개, 10개인 예시로 화면 상태를 연결한다. 정렬, 행에 표시되는 데이터, 편집 버튼과 탭바 상태를 확인한다.
2. Core Data 조회와 RT-01 재사용을 연결한다. 앱을 다시 실행한 뒤에도 최신순으로 표시되고, 복원된 방문 순서와 이동 수단이 저장 당시와 같은지 확인한다.
3. 다중 선택과 삭제 확인을 연결한다. 0개 선택 시 삭제 비활성, 취소, 일부 삭제, 전체 삭제, 삭제 실패를 각각 확인한다. 마지막 경로 삭제 후 편집 모드가 끝나고 빈 목록과 탭바가 표시되는지 검증한다.
