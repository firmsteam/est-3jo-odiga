import UIKit

/// 창의 루트 뷰 컨트롤러를 페이드아웃 후 페이드인 방식으로 교체하는 커스텀 세그웨이
///
/// 현재 루트 화면을 서서히 투명하게 만든 뒤 루트 뷰 컨트롤러를 목적지 화면으로 바꾸고,
/// 목적지 화면을 서서히 나타나게 한다. 이전 화면은 창에서 해제되므로 뒤로 돌아갈 수 없다.
/// 탐색 화면은 뒤로가기 스택을 유지할 수 있도록 홈 내비게이션에서 연다.
final class RootFadeSegue: UIStoryboardSegue {

  // MARK: - Constants

  private enum Metric {
    static let fadeOutDuration: TimeInterval = 0.25
    static let fadeInDuration: TimeInterval = 0.25
  }

  // MARK: - Perform

  override func perform() {
    if self.destination is SearchFiltersViewController,
       let tabs = self.source.tabBarController,
       let navigation = HomeViewController.homeNavigationController(in: tabs),
       let home = navigation.viewControllers.first as? HomeViewController {
      navigation.popToRootViewController(animated: false)
      tabs.selectedViewController = navigation
      home.openSearchFilters(draft: PlanningDraft())
      return
    }

    guard let window = self.source.view.window else {
      assertionFailure("RootFadeSegue: 출발 화면이 창에 연결되어 있지 않습니다.")
      return
    }

    let destination = self.destination
    let currentRootView = window.rootViewController?.view

    // 전환 중 중복 입력을 막는다.
    window.isUserInteractionEnabled = false

    UIView.animate(
      withDuration: Metric.fadeOutDuration,
      delay: 0,
      options: [.curveEaseIn],
      animations: {
        currentRootView?.alpha = 0
      },
      completion: { _ in
        destination.view.alpha = 0
        window.rootViewController = destination

        UIView.animate(
          withDuration: Metric.fadeInDuration,
          delay: 0,
          options: [.curveEaseOut],
          animations: {
            destination.view.alpha = 1
          },
          completion: { _ in
            window.isUserInteractionEnabled = true
          }
        )
      }
    )
  }
}
