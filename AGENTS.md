## 언어
- 답변과 설명은 한국어로 한다.

## 자료 조사
- 자료 조사는 반드시 공식 출처(공식 문서, 공식 저장소, 공식 블로그 등)에서 한다.
- 출처가 불분명한 자료는 사용하지 않는다.

## 전문 용어
- 전문 용어를 사용해서 설명할 경우, 쉬운 설명을 함께 포함한다.

## 프로젝트 개발 가이드

- 개별 화면을 작업할 때는 [화면별 가이드 목록](./docs/agents/ImplementationPlan.md#화면별-가이드)에서 해당 화면의 가이드와 선행 작업을 먼저 확인한다.
- 화면 동작, 문구, 예외 조건은 [앱 기획 통합 명세](./docs/product/GyulleongttungttangAppSpecification.md)에서 해당 화면 ID와 요구사항 ID를 기준으로 확인한다.
- 최신 API 선택과 개발 범위는 [개발 가이드](./docs/agents/DevelopmentGuide.md)를 기준으로 삼는다. 이 항목이 기획 통합 명세와 다르면 개발 가이드의 결정을 우선 적용한다. 파일과 스토리보드의 배치도 개발 가이드에서 확인한다.
- 여러 화면에 걸친 UI와 테마, 화면 전환, 데이터 전달, 저장 및 오류 처리를 작업할 때는 [공통 구현 가이드](./docs/agents/CommonImplementationGuide.md)의 관련 절을 확인한다.
- 병렬 개발 중 `Main.storyboard`는 지정 담당자 한 명만 수정한다. 에이전트는 이 파일을 수정하지 않는다. 앱 진입점이나 탭 연결을 바꿔야 하는 경우 대상 화면과 필요한 변경 내용을 담당자에게 전달할 수 있도록 정리한다.

## 보안
- 키 파일, 인증서 등 보안과 관련된 파일에는 절대 접근하지 않는다.
- 접근이 필요한 경우 반드시 사용자의 허가를 요청한다.

## 브랜치 이름

- `main`은 배포 기준 브랜치로 사용한다.
- `develop`은 개발 통합 브랜치로 사용한다.
- `feature/<기능명>`은 기능 개발에 사용한다. 예시는 `feature/add-route-guidance`다.
- `patch/<수정작업명>`은 수정 작업에 사용한다. 예시는 `patch/fix-location-permission`이다.
- 기능명과 수정작업명에는 케밥 케이스를 사용한다. 소문자 단어를 하이픈(`-`)으로 연결한다.

## 커밋
- 커밋 제목이나 커밋 메시지에 AI 관련 문구(AI 생성 표시, Co-authored-by AI 등)를 추가하지 않는다.
- 개발자들이 자주 사용하는 Conventional Commits 컨벤션을 따른다.
  - 형식: `<type>(<scope>): <subject>` (scope는 선택)
  - type 예시: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`
- 커밋 제목은 영어로 작성한다.
  - 명령형 현재 시제를 사용하고, 마침표를 붙이지 않는다.
- 커밋 본문은 한글로 작성하며, 작업 내용을 목록(`-`)으로 나열한다.

### 커밋 예시
```
feat(auth): add JWT login endpoint

- 로그인 API 엔드포인트 추가
- JWT 토큰 발급 및 검증 로직 구현
- 로그인 실패 시 에러 응답 처리
```

## Swift 스타일 가이드

이 절은 전수열과 StyleShare의 Swift 스타일 가이드를 요약했다. 세부 규칙과 코드 예시는 [SwiftStyleGuide.md](./docs/agents/SwiftStyleGuide.md)를 참조한다. 원본은 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)에 따라 제공된다.

원본에 명시하지 않은 규칙은 [Swift API Design Guidelines](https://swift.org/documentation/api-design-guidelines)와 [SE-0005](https://github.com/apple/swift-evolution/blob/master/proposals/0005-objective-c-name-translation.md)를 따른다.

### 코드 레이아웃

- 들여쓰기는 공백 두 칸을 사용한다. 콜론 뒤에만 공백 한 칸을 둔다. 연산자 오버로딩을 선언할 때는 `func ** (lhs: Int, rhs: Int)`처럼 연산자와 여는 괄호 사이를 한 칸 띄운다.
- 한 줄은 99자 이하로 유지한다. 긴 함수 선언과 호출은 여는 괄호 다음 줄부터 매개변수나 인자를 한 줄에 하나씩 배치한다. 닫는 괄호는 선언이나 호출이 시작된 줄의 들여쓰기에 맞춘다. 클로저 인자가 두 개 이상이면 줄 길이와 관계없이 각 인자를 별도 줄에 배치한다.
- 긴 `if let`과 `guard let`은 조건마다 줄을 나누고 첫 바인딩에 맞춰 후속 바인딩을 정렬한다. `guard`의 `else`는 별도 줄에 두고 `guard`와 같은 들여쓰기를 적용한다.
- 빈 줄에 공백을 넣지 않으며, Swift 파일은 빈 줄로 끝낸다. `// MARK:` 위아래에 빈 줄을 둔다.
- 기본 프레임워크와 외부 프레임워크를 빈 줄로 구분하고, 기본 프레임워크를 먼저 가져온다. 각 그룹 안에서 모듈 이름을 알파벳 순으로 정렬한다.

### 이름 짓기

- 클래스, 구조체, 열거형, 프로토콜에는 `UpperCamelCase`를 사용하고 클래스 이름에는 접두사를 붙이지 않는다.
- 함수, 변수, 상수, 열거형의 케이스에는 `lowerCamelCase`를 사용한다. 함수 이름의 `get` 접두사는 되도록 생략한다.
- UI 액션 이름은 `backButtonDidTap`처럼 주어, 동사, 목적어 순서로 작성한다. `Tap`은 `.touchUpInside`(눌렀다 뗌), `Press`는 `.touchDown`(누름)에 사용한다. `will`은 행위 직전, `did`는 직후, `should`는 일반적으로 `Bool`을 반환할 때 사용한다.
- 약어가 이름 첫머리에 오면 `urlString`처럼 소문자로 쓰고, 그 외에는 `websiteURL`, `userID`처럼 대문자로 쓴다.
- 델리게이트 메서드 이름은 `userCellDidSetProfileImage(_:)`처럼 델리게이트 프로토콜과 연결되는 이름으로 시작한다.
- 클래스, 구조체, `extension`의 프로토콜 채택은 `SomeType: SomeProtocol, AnotherProtocol`처럼 표기한다.

### 클로저, 타입, 선언

- 매개변수와 반환값이 없는 클로저는 `() -> Void`로 표기한다. 클로저의 매개변수 목록에 괄호를 생략하고, 컴파일러가 추론할 수 있는 타입도 생략한다.
- 함수 호출에서 유일한 클로저가 마지막 인자이면 후행 클로저 문법을 사용한다. 후행 클로저는 호출 괄호 뒤에 쓰므로 인자 레이블을 생략할 수 있다.
- 클래스와 구조체의 인스턴스 멤버에 접근할 때 `self`를 명시한다. 구조체는 `CGRect(x:y:width:height:)`처럼 Swift 초기화 구문으로 생성한다.
- 배열은 `[Element]`, 딕셔너리는 `[Key: Value]`로 표기한다.
- 상속하는 타입이 없는 클래스는 `final`로 선언한다. 프로토콜은 `extension`에서 채택하고, 관련 구현을 해당 `extension`에 모은다.

### 주석과 초기화

- 문서화 주석에는 `///`를 쓰고, 관련 코드를 구분할 때는 `// MARK:`를 쓴다.
- 가능하면 변수를 선언하는 곳에서 초기화한다. 원본은 초기화와 속성 설정을 한곳에 모으는 도구로 [Then](https://github.com/devxoul/Then)을 소개한다.
- 관련 상수는 인스턴스 생성이 필요 없는 열거형 안에 `static let`으로 모은다. 원본은 숫자와 색상 표기의 예로 [CGFloatLiteral](https://github.com/devxoul/CGFloatLiteral)과 [SwiftyColor](https://github.com/devxoul/SwiftyColor)를 소개한다.
