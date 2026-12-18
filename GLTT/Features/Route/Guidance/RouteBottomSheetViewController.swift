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
  private var rows: [RouteGuidanceContent.Row] = []
  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  private enum Metric {
    static let cornerRadius: CGFloat = 38
    static let collapsedBottomSpacing: CGFloat = 4
  }

  private static let rowReuseIdentifier = "RouteTimelineRow"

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
      UITableViewCell.self,
      forCellReuseIdentifier: Self.rowReuseIdentifier
    )
    self.timelineTableView.register(
      RouteWalkingTimelineCell.self,
      forCellReuseIdentifier: RouteWalkingTimelineCell.reuseIdentifier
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
    self.rows = content?.rows ?? []
    guard self.isViewLoaded else { return }

    self.updateContent()
  }

  private func updateContent() {
    self.updateETACard()
    self.updateRouteSummary()
    self.updateExpandedContentVisibility()
    self.timelineTableView.backgroundView?.isHidden = !self.rows.isEmpty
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
    if self.content?.transportMode == .walking {
      return self.rows.isEmpty ? 0 : 1
    }
    return self.rows.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    if let content = self.content, content.transportMode == .walking {
      let cell = tableView.dequeueReusableCell(
        withIdentifier: RouteWalkingTimelineCell.reuseIdentifier,
        for: indexPath
      )
      (cell as? RouteWalkingTimelineCell)?.configure(with: content)
      return cell
    }

    let cell = tableView.dequeueReusableCell(
      withIdentifier: Self.rowReuseIdentifier,
      for: indexPath
    )
    var configuration = UIListContentConfiguration.subtitleCell()
    configuration.secondaryTextProperties.numberOfLines = 0
    configuration.imageProperties.reservedLayoutSize = CGSize(width: 24, height: 24)
    configuration.imageProperties.tintColor = .secondaryLabel

    switch self.rows[indexPath.row] {
    case .origin(let name):
      configuration.text = name
      configuration.image = UIImage(systemName: "location.circle.fill")
      configuration.imageProperties.tintColor = UIColor(named: "locationCurrent") ?? .systemTeal

    case .destination(let leg, let index):
      let place = leg.destination
      let nextStopLabel = index == 0 ? "다음 목적지" : nil
      let category = leg.showsPlaceDetails ? place.category.displayName : nil
      let openingHours = leg.showsPlaceDetails ? place.openingHours : nil
      let details = [category, openingHours, nextStopLabel]
      configuration.text = "\(index + 1). \(place.name)"
      configuration.secondaryText = details.compactMap { $0 }.joined(separator: " · ")
      configuration.image = UIImage(systemName: "mappin.circle.fill")

    case .transfer(let stop):
      configuration.text = "환승"
      configuration.secondaryText = stop
      configuration.image = UIImage(systemName: "arrow.left.arrow.right")

    case .step(let step):
      self.configureStep(&configuration, with: step)
    }

    cell.contentConfiguration = configuration
    cell.backgroundConfiguration = .clear()
    return cell
  }

  private func configureStep(
    _ configuration: inout UIListContentConfiguration,
    with step: RouteStep
  ) {
    let duration = step.expectedTravelTime.map(RouteGuidanceContent.durationText)
    let distance = RouteGuidanceContent.distanceText(step.distanceMeters)
    configuration.text = [step.transportMode.displayName, duration, distance]
      .compactMap { $0 }
      .joined(separator: " · ")
    configuration.secondaryText = step.instruction

    switch step.transportMode {
    case .walking:
      configuration.image = UIImage(systemName: "figure.walk")
      configuration.imageProperties.tintColor = UIColor(named: "transportWalk") ?? .secondaryLabel

    case .bus:
      configuration.image = UIImage(systemName: "bus.fill")
      configuration.imageProperties.tintColor = self.busRouteColor(for: step.busRide?.lineType)
      if let ride = step.busRide {
        let heading = ["버스 \(ride.lineNumber)", ride.lineType, duration].compactMap { $0 }
        configuration.text = heading.joined(separator: " · ")
        if let boarding = ride.stops.first, let alighting = ride.stops.last, ride.stops.count > 1 {
          let trip = "\(boarding) 승차 → \(alighting) 하차"
          configuration.secondaryText = "\(trip) · \(ride.stops.count - 1)개 정류장"
        }
      }

    case .automobile:
      configuration.image = UIImage(systemName: "car.fill")
      configuration.imageProperties.tintColor = UIColor(named: "transportCar") ?? .systemOrange
    }
  }

  private func busRouteColor(for lineType: String?) -> UIColor {
    switch lineType {
    case "급행": UIColor(named: "busRouteExpress") ?? .systemRed
    case "간선": UIColor(named: "busRouteTrunk") ?? .systemBlue
    case "지선": UIColor(named: "busRouteBranch") ?? .systemGreen
    case "관광지순환", "투어": .systemYellow
    default: UIColor(named: "transportBus") ?? .systemBlue
    }
  }
}

