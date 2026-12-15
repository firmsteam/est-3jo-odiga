import UIKit

@MainActor
final class AppNavigator {
  static let shared = AppNavigator()

  private init() {}

  func showSearchFilters(
    from source: UIViewController,
    draft: PlanningDraft = PlanningDraft(),
    locationProvider: (any LocationProviding)? = nil
  ) {
    guard let destination: SearchFiltersViewController = self.instantiate(
      storyboardName: "SearchFilters"
    ) else {
      return
    }
    destination.configure(
      draft: draft,
      locationProvider: locationProvider ?? LocationService()
    )
    self.show(destination, from: source)
  }

  func showRecommendations(from source: UIViewController, draft: PlanningDraft) {
    guard let destination: RecommendationsViewController = self.instantiate(
      storyboardName: "Recommendations"
    ) else {
      return
    }
    destination.configure(draft: draft)
    self.show(destination, from: source)
  }

  func showRecentRoutes(from source: UIViewController) {
    guard let destination: RecentRoutesViewController = self.instantiate(
      storyboardName: "RecentRoutes"
    ) else {
      return
    }
    self.show(destination, from: source)
  }

  func returnToHome(from source: UIViewController) {
    if let navigationController = source.navigationController {
      let isPresentedRoot = navigationController.viewControllers.first === source
        && navigationController.presentingViewController != nil
      if isPresentedRoot {
        navigationController.dismiss(animated: true)
      } else {
        navigationController.popToRootViewController(animated: true)
      }
    } else {
      source.dismiss(animated: true)
    }
  }

  private func instantiate<ViewController: UIViewController>(
    storyboardName: String
  ) -> ViewController? {
    let storyboard = UIStoryboard(name: storyboardName, bundle: nil)
    guard let viewController = storyboard.instantiateInitialViewController()
      as? ViewController
    else {
      let message = "\(storyboardName) 스토리보드의 시작 화면을 확인해 주세요."
      assertionFailure(message)
      return nil
    }
    return viewController
  }

  private func show(_ destination: UIViewController, from source: UIViewController) {
    if let navigationController = source.navigationController {
      navigationController.pushViewController(destination, animated: true)
    } else {
      let navigationController = UINavigationController(rootViewController: destination)
      navigationController.modalPresentationStyle = .fullScreen
      source.present(navigationController, animated: true)
    }
  }
}
