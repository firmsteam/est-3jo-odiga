# PLN-03 카테고리별 장소 확정 개발 가이드

`GLTT/Features/Planning/PlaceSelection/`의 `PlaceSelection.storyboard`와 `PlaceSelectionViewController.swift`에서 구현한다. 요구사항 `REQ-PLN-005`, `REQ-PLN-012`~`014`, `REQ-NF-011`, `REQ-NF-013`을 적용한다. [PLN-03 화면 명세](../../product/GyulleongttungttangAppSpecification.md#pln-03)

## 기능과 데이터 흐름

- 진행 단계 `3/4`와 카테고리 툴바를 표시한다. [PLN-02](./RecommendationsDevelopmentGuide.md)의 Like 목록에서 한 곳 이상 있는 카테고리만 툴바·목록·최종 경로에 포함한다. 활성 카테고리는 툴바 하단 표시로 구분한다.
- 각 카테고리의 Like 장소(최대 3개)에 장소명과 응답에 값이 있는 영업시간 원문을 표시한다. 장소 데이터는 PLN-02에서 전달받은 목록을 사용한다.
- 최초 진입 시 카테고리별로 랜덤 한 곳을 골라 `PlanningDraft.selectPlace(_:)`로 확정하고 `랜덤 선택` 표시를 붙인다. 사용자가 다른 장소를 탭할 때도 같은 메서드로 해당 카테고리의 선택을 바꾼다. 카테고리 전환이나 화면 갱신 시 선택 상태를 유지한다.
- `다음`으로 `PlanningDraft.confirmedPlaces`를 [RT-01](./RouteSetupDevelopmentGuide.md)에 전달한다. 이 배열은 카테고리 선택 순으로 나오며, 가까운 순 초기 정렬은 경로 설정 화면에서 한다. 뒤로가기는 기존 Like 목록을 유지한 PLN-02로 연결한다. [공용 모델](../SharedDataDesign.md#화면과-서비스가-공유하는-모델)

## 구현 순서와 완료 기준

1. Like 0개인 카테고리와 Like 1~3개인 카테고리를 섞은 예시로 툴바와 목록을 연결한다. Like 0개 카테고리가 화면과 출력에서 제외되는지 확인한다.
2. 랜덤 기본 선택과 목록의 단일 선택을 연결한다. 카테고리를 왕복해도 사용자가 선택한 장소가 유지되는지 확인한다.
3. PLN-02로 복귀하는 흐름과 RT-01로 나가는 흐름을 검증한다. RT-01이 카테고리당 한 곳의 장소와 경로 조회에 필요한 좌표를 받는지 확인한다.
