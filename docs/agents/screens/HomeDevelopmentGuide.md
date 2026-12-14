# HOM-01 홈 개발 가이드

앱에서 처음 보여 주는 일정 만들기 탭이다. `GLTT/Features/Home/`의 `Home.storyboard`와 `HomeViewController.swift`에서 구현한다. 요구사항 `REQ-HOM-001`~`003`, `REQ-NF-005`를 적용한다. [HOM-01 화면 명세](../../product/GyulleongttungttangAppSpecification.md#hom-01)

## 기능과 화면 전환

- 상단 왼쪽에 테마 메뉴 버튼을 두고 `AppTheme.allCases`의 시스템·라이트·다크를 표시한다. 현재 체크 상태는 `ThemeStore.theme`에서 읽고, 선택 시 같은 속성에 저장한 뒤 창의 `overrideUserInterfaceStyle`에 선택값의 `interfaceStyle`을 적용하고 메뉴를 닫는다. 앱 시작 시 복원은 `SceneDelegate`가 맡는다. [테마 저장 방식](../SharedDataDesign.md#테마와-파일-저장)
- 메인 일러스트, 서비스 소개, `시작하기` 버튼을 표시한다. 소개 문구는 상세 설명의 확정 문구인 “어디 갈지 고민될 땐, 일단 굴려보세요”를 적용한다.
- `시작하기`는 새 일정 만들기 흐름의 [PLN-01](./SearchFiltersDevelopmentGuide.md)을 연다. 위치 권한 확인은 진입한 PLN-01에서 한 번 처리한다. 하단 `최근 경로` 탭은 [RCN-01](./RecentRoutesDevelopmentGuide.md)을 연다.
- PLN-01의 권한 팝업 닫기, RT-02의 안내 종료, RCN-01 빈 상태의 `일정 만들기`는 모두 일정 만들기 탭의 홈으로 돌아온다.

## 구현 순서와 완료 기준

1. 홈 스토리보드에 시작 컨트롤러를 지정하고, `Main.storyboard`에서 필요한 연결은 담당자에게 전달할 수 있도록 정리한다. 담당자가 연결을 반영하면 앱 실행 시 홈이 선택되는지, 두 탭을 오갈 수 있는지 확인한다. [공통 구현 가이드](../CommonImplementationGuide.md#uikit-화면-테마-화면-전환)
2. 홈 레이아웃과 테마 메뉴를 연결한다. 테마 변경이 두 탭에 즉시 반영되고, 앱을 다시 열어도 선택이 복원되는지 확인한다.
3. `시작하기`와 각 화면의 홈 복귀를 연결한다. 앱을 열어 홈에 머무르는 동안 권한 안내가 뜨지 않고, 일정 만들기 진입 시 권한 분기가 실행되는지 확인한다.
