# PLN-01 거리 및 카테고리 선택 개발 가이드

`GLTT/Features/Planning/SearchFilters/`의 `SearchFilters.storyboard`와 `SearchFiltersViewController.swift`에서 구현한다. 권한 안내 `PLN-01-P01`은 이 화면에서 표시한다. 요구사항 `REQ-PLN-001`~`005`, `REQ-NF-003`, `REQ-NF-012`를 적용한다. [PLN-01 화면 명세](../../product/GyulleongttungttangAppSpecification.md#pln-01), [PLN-01-P01 권한 팝업 명세](../../product/GyulleongttungttangAppSpecification.md#pln-01-p01)

## 기능과 화면 전환

- 일정 만들기 진행 단계 `1/4`를 표시한다. 새 일정으로 들어왔을 때 뒤로가기는 [HOM-01](./HomeDevelopmentGuide.md)로 연결한다.
- 탐색 반경 `1·3·5·10·20km` 중 하나를 고른다. 맛집, 카페, 자연·힐링, 액티비티, 체험·문화는 여러 개 선택할 수 있으며 다시 탭하면 해제한다. 반경 한 개와 카테고리 한 개 이상을 선택하면 `다음` 버튼의 선택 조건을 충족한다. 추천을 열 때 조회에 사용할 현재 좌표도 준비되어 있어야 한다.
- 진입 시 `Services/Location`에서 권한과 위치를 확인한다. 권한을 요청한 적이 없으면 시스템 권한 요청을 진행하고, 허용되면 현재 좌표를 준비한다. 거부 상태는 `PLN-01-P01`을 표시한다. `설정으로 이동` 후 앱에 복귀하면 권한을 재확인하고, `닫기`는 홈으로 돌아간다.
- 반경 선택지는 `PlanningDraft.availableRadiiMeters`를 사용한다. `PlanningDraft`의 `origin`, `setRadius(_:)`, `setCategories(_:)`로 탐색 조건을 반영하고, `다음`에서 같은 일정 상태를 [PLN-02](./RecommendationsDevelopmentGuide.md)로 넘긴다. `탐색 범위 다시 설정`에서 돌아오면 기존 상태의 반경과 카테고리를 표시한다. [공용 모델](../SharedDataDesign.md#화면과-서비스가-공유하는-모델)

## 구현 순서와 완료 기준

1. 반경·카테고리 칩과 단계 표시를 구현한다. 반경을 바꾸면 선택이 하나로 유지되고, 마지막 카테고리를 해제하면 `다음`이 비활성화되는지 확인한다.
2. 위치 권한을 연결한다. 첫 요청, 이미 허용, 거부, 설정에서 허용 후 복귀, 팝업 닫기의 흐름을 확인한다. 좌표가 준비되기 전에 추천 조회가 시작되지 않는지 확인한다.
3. PLN-02와 왕복 연결을 완료한다. 탐색 범위를 다시 설정할 때 이전 선택이 보이고, 선택을 변경해 진행하면 새 조건으로 조회되는지 확인한다.
