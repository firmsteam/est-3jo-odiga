import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!
  @IBOutlet private weak var panelHeightConstraint: NSLayoutConstraint!

  var guidanceContent: RouteGuidanceContent? {
    didSet {
      self.bottomSheet?.render(self.guidanceContent)
    }
  }

  private weak var bottomSheet: RouteBottomSheetViewController?
  private var collapsedPanelHeight: CGFloat = 0

  private var panelHeightRange: ClosedRange<CGFloat> {
    let safeAreaHeight = self.view.safeAreaLayoutGuide.layoutFrame.height
    let expandedHeight = max(self.collapsedPanelHeight, safeAreaHeight)
    let minimumHeight = self.bottomSheet?.minimumSheetHeight ?? 0
    let collapsedHeight = min(max(self.collapsedPanelHeight, minimumHeight), expandedHeight)
    return collapsedHeight...expandedHeight
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.collapsedPanelHeight = self.panelHeightConstraint.constant
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    let minimumHeight = self.panelHeightRange.lowerBound
    if self.panelHeightConstraint.constant < minimumHeight {
      self.panelHeightConstraint.constant = minimumHeight
    }
  }

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)

    guard let bottomSheet = segue.destination as? RouteBottomSheetViewController
    else {
      return
    }

    self.bottomSheet = bottomSheet
    bottomSheet.heightRange = { [weak self] in self?.panelHeightRange }
    bottomSheet.onHeightChange = { [weak self] height, animated in
      self?.setPanelHeight(height, animated: animated)
    }
    bottomSheet.onEndGuidance = { [weak self] in self?.endGuidance() }

    #if DEBUG
    if self.guidanceContent == nil {
      let mode = UserDefaults.standard.string(forKey: "RouteGuidancePreviewMode")
        .flatMap(TransportMode.init(rawValue:)) ?? .bus
      bottomSheet.render(.preview(for: mode))
      return
    }
    #endif

    bottomSheet.render(self.guidanceContent)
  }

  private func setPanelHeight(_ height: CGFloat, animated: Bool) {
    self.view.layoutIfNeeded()
    self.panelHeightConstraint.constant = height

    if animated {
      UIView.animate(withDuration: 0.25) {
        self.view.layoutIfNeeded()
      }
    } else {
      self.view.layoutIfNeeded()
    }
  }

  private func endGuidance() {
    if let tabBarController = self.tabBarController, self.selectHome(in: tabBarController) {
      return
    }

    guard let homeTabs = UIStoryboard(name: "Main", bundle: nil).instantiateInitialViewController()
            as? UITabBarController,
          self.selectHome(in: homeTabs)
    else {
      return
    }

    RootFadeSegue(identifier: nil, source: self, destination: homeTabs).perform()
  }

  private func selectHome(in tabBarController: UITabBarController) -> Bool {
    for controller in tabBarController.viewControllers ?? [] {
      if controller is HomeViewController {
        tabBarController.selectedViewController = controller
        return true
      }
      if let navigation = controller as? UINavigationController,
         navigation.viewControllers.first is HomeViewController {
        navigation.popToRootViewController(animated: false)
        tabBarController.selectedViewController = navigation
        return true
      }
    }
    return false
  }
}

