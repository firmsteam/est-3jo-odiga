import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!
  @IBOutlet weak var bottomSheetView: UIView!
  @IBOutlet private weak var panelHeightConstraint: NSLayoutConstraint!

  private var bottomSheetController: BottomSheetController?

  override func viewDidLoad() {
    super.viewDidLoad()

    self.bottomSheetController = BottomSheetController(
      containerView: self.view,
      sheetView: self.bottomSheetView,
      heightConstraint: self.panelHeightConstraint
    )
  }

  @IBAction private func panelHandleDidTap(_ sender: UIButton) {
    self.bottomSheetController?.toggle(button: sender)
  }

  @IBAction private func panelHandleDidPan(_ gesture: UIPanGestureRecognizer) {
    self.bottomSheetController?.handlePan(gesture)
  }
}

@MainActor
private final class BottomSheetController {

  private let containerView: UIView
  private let heightConstraint: NSLayoutConstraint
  private let collapsedHeight: CGFloat
  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  private var expandedHeight: CGFloat {
    max(self.collapsedHeight, self.containerView.safeAreaLayoutGuide.layoutFrame.height)
  }

  init(containerView: UIView, sheetView: UIView, heightConstraint: NSLayoutConstraint) {
    self.containerView = containerView
    self.heightConstraint = heightConstraint
    self.collapsedHeight = heightConstraint.constant

    let sheetLayer = sheetView.layer
    sheetLayer.cornerRadius = 38
    sheetLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheetLayer.masksToBounds = true
  }

  func toggle(button: UIButton) {
    self.setExpanded(!self.isExpanded, button: button)
  }

  func handlePan(_ gesture: UIPanGestureRecognizer) {
    guard let button = gesture.view as? UIButton
    else {
      return
    }

    switch gesture.state {
    case .began:
      self.dragStartHeight = self.heightConstraint.constant

    case .changed:
      let height = self.dragStartHeight - gesture.translation(in: self.containerView).y
      self.heightConstraint.constant = min(max(height, self.collapsedHeight), self.expandedHeight)
      self.containerView.layoutIfNeeded()

    case .ended:
      let height = self.dragStartHeight - gesture.translation(in: self.containerView).y
      let midpoint = (self.collapsedHeight + self.expandedHeight) / 2
      self.setExpanded(height >= midpoint, button: button)

    case .cancelled:
      self.setExpanded(self.isExpanded, button: button)

    default:
      break
    }
  }

  private func setExpanded(_ isExpanded: Bool, button: UIButton) {
    let height = isExpanded ? self.expandedHeight : self.collapsedHeight
    self.containerView.layoutIfNeeded()
    self.isExpanded = isExpanded
    self.heightConstraint.constant = height
    button.accessibilityLabel = isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"

    UIView.animate(withDuration: 0.25) {
      self.containerView.layoutIfNeeded()
    }
  }
}

