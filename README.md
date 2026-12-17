# 귤렁뚱땅

제주에서 현재 위치를 기준으로 방문할 장소를 추천하고, 선택한 장소로 도보·버스·자동차 여행 경로를 만드는 iOS 앱입니다.

## 디렉토리 구조

현재 저장소의 주요 파일과 디렉토리입니다.

```text
est-3jo-odiga/
├── .codex/                         # Codex 작업 훅 설정과 스크립트
├── .github/                        # 풀 리퀘스트 템플릿
├── AGENTS.md                       # 저장소 작업 규칙
├── README.md
├── GLTT.xcodeproj/                 # Xcode 프로젝트 설정
├── GLTT/                           # iOS 앱 소스와 리소스
│   ├── App/
│   │   └── Theme/                  # 테마 선택 저장과 UIKit 적용값
│   ├── Assets.xcassets/            # 앱 아이콘과 색상 에셋
│   ├── Base.lproj/
│   │   ├── LaunchScreen.storyboard # 앱 실행 화면
│   │   └── Main.storyboard         # 앱 진입 화면, 지정 담당자가 관리
│   ├── Features/
│   │   └── Planning/              # 탐색 조건과 장소 선택 상태
│   │       └── PlanningDraft.swift
│   ├── Models/                    # 장소·일정·경로 공용 모델
│   ├── Services/
│   │   └── Persistence/           # 최근 경로 저장·조회·삭제
│   │       └── GLTT.xcdatamodeld/  # 버전별 Core Data 모델
│   ├── AppDelegate.swift          # 앱 생명주기와 저장소 초기화
│   ├── SceneDelegate.swift        # 앱 창 연결과 테마 복원
│   ├── ViewController.swift       # 현재 기본 화면의 컨트롤러
│   └── Info.plist                 # 앱 구성 정보
└── docs/
    ├── agents/                    # 개발·공통 구현 가이드와 화면별 계획
    │   ├── DevelopmentGuide.md
    │   ├── ImplementationPlan.md
    │   ├── SharedDataDesign.md
    │   └── screens/
    └── product/
        └── GyulleongttungttangAppSpecification.md
```

화면별 스토리보드와 서비스의 목표 배치는 [개발 가이드](./docs/agents/DevelopmentGuide.md#목표-디렉토리-구조), 구현 순서와 화면별 문서는 [구현 계획](./docs/agents/ImplementationPlan.md#화면별-가이드)에서 확인할 수 있습니다.

현재 구현 상태와 다음 통합 목표는 [프로젝트 구현 로드맵](./docs/agents/ImplementationPlan.md)에서 확인할 수 있습니다.
