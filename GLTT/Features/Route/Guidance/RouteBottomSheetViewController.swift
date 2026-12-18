import UIKit

final class RouteBottomSheetViewController: UIViewController {

  @IBOutlet private weak var bodyStack: UIStackView!
  @IBOutlet private weak var etaCard: RouteETACardView!
  @IBOutlet private weak var routeSummaryLabel: UILabel!
  @IBOutlet private weak var timelineTableView: UITableView!
  @IBOutlet private weak var endGuidanceButton: UIButton!
  @IBOutlet private var expandedBottomConstraint: NSLayoutConstraint!

  var heightRange: (() -> ClosedRange<CGFloat>?)?
  var onHeightChange: ((CGFloat, Bool) -> Void)?
  var onEndGuidance: (() -> Void)?

  private var content: RouteGuidanceContent?
  private var routeStatusMessage: String?
  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  private enum Metric {
    static let cornerRadius: CGFloat = 38
    static let collapsedBottomSpacing: CGFloat = 4
  }

  private var hasStops: Bool {
    self.content?.legs.isEmpty == false
  }

  var minimumSheetHeight: CGFloat {
    guard self.isViewLoaded, self.etaCard.bounds.width > 0 else { return 0 }

    let cardHeight = self.etaCard.systemLayoutSizeFitting(
      CGSize(width: self.etaCard.bounds.width, height: UIView.layoutFittingCompressedSize.height),
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    ).height
    return ceil(
      self.bodyStack.frame.minY + cardHeight
        + self.view.safeAreaInsets.bottom + Metric.collapsedBottomSpacing
    )
  }

  // MARK: - Setup

  override func viewDidLoad() {
    super.viewDidLoad()

    let sheetLayer = self.view.layer
    sheetLayer.cornerRadius = Metric.cornerRadius
    sheetLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheetLayer.masksToBounds = true

    self.routeSummaryLabel.adjustsFontForContentSizeCategory = true
    self.view.backgroundColor = UIColor(named: "backgroundSurface") ?? .systemBackground

    self.timelineTableView.dataSource = self
    self.timelineTableView.rowHeight = UITableView.automaticDimension
    self.timelineTableView.contentInsetAdjustmentBehavior = .never
    self.timelineTableView.register(
      RouteTimelineCell.self,
      forCellReuseIdentifier: RouteTimelineCell.reuseIdentifier
    )

    let emptyLabel = UILabel()
    emptyLabel.text = "표시할 경로가 없습니다."
    emptyLabel.textColor = .secondaryLabel
    emptyLabel.font = .preferredFont(forTextStyle: .body)
    emptyLabel.adjustsFontForContentSizeCategory = true
    emptyLabel.numberOfLines = 0
    emptyLabel.textAlignment = .center
    self.timelineTableView.backgroundView = emptyLabel
    self.updateContent()
  }

  // MARK: - Rendering

  func render(_ content: RouteGuidanceContent?, statusMessage: String? = nil) {
    self.content = content
    self.routeStatusMessage = statusMessage
    guard self.isViewLoaded else { return }

    self.updateContent()
  }

  private func updateContent() {
    self.updateETACard()
    self.updateRouteSummary()
    self.updateExpandedContentVisibility()
    self.timelineTableView.backgroundView?.isHidden = self.hasStops
    self.timelineTableView.reloadData()
  }

  private func updateExpandedContentVisibility() {
    self.expandedBottomConstraint.isActive = self.isExpanded
    self.routeSummaryLabel.isHidden = !self.isExpanded || self.routeSummaryLabel.text == nil
    self.timelineTableView.isHidden = !self.isExpanded
    self.endGuidanceButton.isHidden = !self.isExpanded
  }

  private func updateETACard() {
    let nextLeg = self.content?.legs.first
    self.etaCard.render(
      destination: nextLeg?.destination.name,
      arrivalDate: nextLeg == nil ? nil : self.content?.arrivalDate,
      duration: nextLeg?.segment.map { RouteGuidanceContent.durationText($0.expectedTravelTime) },
      statusMessage: self.routeStatusMessage
    )
  }

  private func updateRouteSummary() {
    guard let content = self.content,
          let nextLeg = content.legs.first
    else {
      self.routeSummaryLabel.text = nil
      return
    }

    var details = [content.transportMode.displayName, "\(content.legs.count)곳"]
    if let segment = nextLeg.segment {
      details.append(RouteGuidanceContent.distanceText(segment.distanceMeters))
    }
    if let totalTravelTime = content.totalTravelTime {
      details.append("전체 이동 \(RouteGuidanceContent.durationText(totalTravelTime))")
    }
    self.routeSummaryLabel.text = details.joined(separator: " · ")
  }

  private func updateHandleAccessibility(_ button: UIButton) {
    let label = self.isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"
    button.accessibilityLabel = label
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

  @IBAction private func endGuidanceButtonDidTap(_ sender: UIButton) {
    self.onEndGuidance?()
  }

  private func setExpanded(
    _ isExpanded: Bool,
    heightRange: ClosedRange<CGFloat>,
    button: UIButton
  ) {
    self.isExpanded = isExpanded
    self.updateHandleAccessibility(button)
    self.updateExpandedContentVisibility()

    let height = isExpanded ? heightRange.upperBound : heightRange.lowerBound
    self.onHeightChange?(height, true)
  }
}

// MARK: - UITableViewDataSource

extension RouteBottomSheetViewController: UITableViewDataSource {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.hasStops ? 1 : 0
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(
      withIdentifier: RouteTimelineCell.reuseIdentifier,
      for: indexPath
    )
    if let content = self.content {
      (cell as? RouteTimelineCell)?.configure(with: content)
    }
    return cell
  }
}

