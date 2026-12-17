import UIKit

final class RouteBottomSheetViewController: UIViewController {

  var heightRange: (() -> ClosedRange<CGFloat>?)?
  var onHeightChange: ((CGFloat, Bool) -> Void)?

  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  // MARK: - Setup

  override func viewDidLoad() {
    super.viewDidLoad()

    let sheetLayer = self.view.layer
    sheetLayer.cornerRadius = 38
    sheetLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheetLayer.masksToBounds = true
  }

  // MARK: - Rendering

  private func updateHandleAccessibility(_ button: UIButton) {
    button.accessibilityLabel = self.isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"
  }

  // MARK: - Sheet Interaction

  @IBAction private func panelHandleDidTap(_ sender: UIButton) {
    guard let heightRange = self.heightRange?()
    else {
      return
    }

    self.setExpanded(!self.isExpanded, heightRange: heightRange, button: sender)
  }

  @IBAction private func panelHandleDidPan(_ gesture: UIPanGestureRecognizer) {
    guard let button = gesture.view as? UIButton,
          let heightRange = self.heightRange?()
    else {
      return
    }

    let draggedHeight = self.dragStartHeight - gesture.translation(in: self.view.window).y
    switch gesture.state {
    case .began:
      self.dragStartHeight = self.isExpanded ? heightRange.upperBound : heightRange.lowerBound

    case .changed:
      let height = min(max(draggedHeight, heightRange.lowerBound), heightRange.upperBound)
      self.onHeightChange?(height, false)

    case .ended:
      let midpoint = (heightRange.lowerBound + heightRange.upperBound) / 2
      self.setExpanded(draggedHeight >= midpoint, heightRange: heightRange, button: button)

    case .cancelled:
      self.setExpanded(self.isExpanded, heightRange: heightRange, button: button)

    default:
      break
    }
  }

  private func setExpanded(
    _ isExpanded: Bool,
    heightRange: ClosedRange<CGFloat>,
    button: UIButton
  ) {
    self.isExpanded = isExpanded
    self.updateHandleAccessibility(button)

    let height = isExpanded ? heightRange.upperBound : heightRange.lowerBound
    self.onHeightChange?(height, true)
  }
}

