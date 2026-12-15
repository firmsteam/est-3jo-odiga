import UIKit

final class SceneDelegate: UIResponder {
  var window: UIWindow?
}

// MARK: - UIWindowSceneDelegate

extension SceneDelegate: UIWindowSceneDelegate {
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else { return }

    let storyboard = UIStoryboard(name: "Home", bundle: nil)
    guard let homeViewController = storyboard.instantiateInitialViewController() else {
      assertionFailure("Home 스토리보드의 시작 화면을 확인해 주세요.")
      return
    }

    let window = self.window ?? UIWindow(windowScene: windowScene)
    window.rootViewController = homeViewController
    // 앱 창이 연결될 때 복원한 테마를 창 전체에 적용한다.
    window.overrideUserInterfaceStyle = ThemeStore().theme.interfaceStyle
    self.window = window
    window.makeKeyAndVisible()
  }

  func sceneDidDisconnect(_ scene: UIScene) {
    // Called as the scene is being released by the system.
    // This occurs shortly after the scene enters the background, or when its session is discarded.
    // Release any resources associated with this scene that can be re-created the next time the
    // scene connects.
  }

  func sceneDidBecomeActive(_ scene: UIScene) {
    // Called when the scene has moved from an inactive state to an active state.
  }

  func sceneWillResignActive(_ scene: UIScene) {
    // Called when the scene moves from an active state to an inactive state.
  }

  func sceneWillEnterForeground(_ scene: UIScene) {
    // Called as the scene transitions from the background to the foreground.
  }
}

