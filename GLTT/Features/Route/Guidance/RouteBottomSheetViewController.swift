import UIKit

final class RouteBottomSheetViewController: UIViewController {

  var heightRange: (() -> ClosedRange<CGFloat>?)?
  var onHeightChange: ((CGFloat, Bool) -> Void)?

  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  override func viewDidLoad() {
    super.viewDidLoad()

    let sheetLayer = self.view.layer
    sheetLayer.cornerRadius = 38
    sheetLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheetLayer.masksToBounds = true
  }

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

    switch gesture.state {
    case .began:
      self.dragStartHeight = self.isExpanded ? heightRange.upperBound : heightRange.lowerBound

    case .changed:
      let height = self.dragStartHeight - gesture.translation(in: self.view.window).y
      self.onHeightChange?(min(max(height, heightRange.lowerBound), heightRange.upperBound), false)

    case .ended:
      let height = self.dragStartHeight - gesture.translation(in: self.view.window).y
      let midpoint = (heightRange.lowerBound + heightRange.upperBound) / 2
      self.setExpanded(height >= midpoint, heightRange: heightRange, button: button)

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
    button.accessibilityLabel = isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"

    let height = isExpanded ? heightRange.upperBound : heightRange.lowerBound
    self.onHeightChange?(height, true)
  }
}

