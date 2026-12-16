import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!
  @IBOutlet private weak var panelHeightConstraint: NSLayoutConstraint!

  private var collapsedPanelHeight: CGFloat = 0

  private var panelHeightRange: ClosedRange<CGFloat> {
    let safeAreaHeight = self.view.safeAreaLayoutGuide.layoutFrame.height
    return self.collapsedPanelHeight...max(self.collapsedPanelHeight, safeAreaHeight)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.collapsedPanelHeight = self.panelHeightConstraint.constant
  }

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)

    guard let bottomSheet = segue.destination as? RouteBottomSheetViewController
    else {
      return
    }

    bottomSheet.heightRange = { [weak self] in self?.panelHeightRange }
    bottomSheet.onHeightChange = { [weak self] height, animated in
      self?.setPanelHeight(height, animated: animated)
    }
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
}

