import UIKit

final class RouteBottomSheetViewController: UIViewController {

  @IBOutlet private weak var arrivalInfoView: UIStackView!
  @IBOutlet private weak var arrivalTitleLabel: UILabel!
  @IBOutlet private weak var arrivalValueLabel: UILabel!
  @IBOutlet private weak var arrivalDetailLabel: UILabel!
  @IBOutlet private weak var timelineTableView: UITableView!
  @IBOutlet private weak var endGuidanceButton: UIButton!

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
    static let sectionSpacing: CGFloat = 8
    static let minimumButtonHeight: CGFloat = 44
  }

  private static let rowReuseIdentifier = "RouteTimelineRow"

  var minimumSheetHeight: CGFloat {
    guard self.isViewLoaded, self.arrivalInfoView.bounds.width > 0 else { return 0 }

    let headerHeight = self.arrivalInfoView.systemLayoutSizeFitting(
      CGSize(width: self.arrivalInfoView.bounds.width, height: 0),
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    ).height
    let buttonHeight = max(
      Metric.minimumButtonHeight,
      self.endGuidanceButton.intrinsicContentSize.height
    )
    return ceil(
      self.arrivalInfoView.frame.minY + headerHeight + buttonHeight
        + self.view.safeAreaInsets.bottom + Metric.sectionSpacing * 3
    )
  }

  // MARK: - Setup

  override func viewDidLoad() {
    super.viewDidLoad()

    let sheetLayer = self.view.layer
    sheetLayer.cornerRadius = Metric.cornerRadius
    sheetLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    sheetLayer.masksToBounds = true

    self.arrivalTitleLabel.adjustsFontForContentSizeCategory = true
    self.arrivalValueLabel.adjustsFontForContentSizeCategory = true
    self.arrivalDetailLabel.adjustsFontForContentSizeCategory = true
    self.arrivalTitleLabel.textColor = UIColor(named: "textSecondary") ?? .secondaryLabel
    self.arrivalValueLabel.textColor = UIColor(named: "textPrimary") ?? .label
    self.arrivalDetailLabel.textColor = UIColor(named: "textSecondary") ?? .secondaryLabel
    self.view.backgroundColor = UIColor(named: "backgroundSurface") ?? .systemBackground

    self.timelineTableView.dataSource = self
    self.timelineTableView.rowHeight = UITableView.automaticDimension
    self.timelineTableView.contentInsetAdjustmentBehavior = .never
    self.timelineTableView.register(
      UITableViewCell.self,
      forCellReuseIdentifier: Self.rowReuseIdentifier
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
    self.updateArrivalInfo()
    self.updateExpandedContentVisibility()
    self.timelineTableView.backgroundView?.isHidden = !self.rows.isEmpty
    self.timelineTableView.reloadData()
  }

  private func updateExpandedContentVisibility() {
    self.timelineTableView.isHidden = !self.isExpanded
    self.endGuidanceButton.isHidden = !self.isExpanded
  }

  private func updateArrivalInfo() {
    self.arrivalTitleLabel.text = self.isExpanded ? "다음 장소 도착 예정" : "다음 장소"
    guard let content = self.content,
          let nextLeg = content.legs.first
    else {
      self.arrivalValueLabel.text = "경로 정보 없음"
      self.arrivalDetailLabel.isHidden = true
      return
    }

    let name = nextLeg.destination.name
    if self.isExpanded, let arrivalDate = content.arrivalDate {
      let arrivalTime = arrivalDate.formatted(.dateTime.hour().minute())
      self.arrivalValueLabel.text = "\(arrivalTime) · \(name)"
    } else {
      self.arrivalValueLabel.text = name
    }

    var details = [content.transportMode.displayName, "\(content.legs.count)곳"]
    if let segment = nextLeg.segment {
      details.append("\(Self.durationText(segment.expectedTravelTime)) 후")
      details.append(Self.distanceText(segment.distanceMeters))
    } else if let statusMessage = self.routeStatusMessage {
      details.append(statusMessage)
    }
    if self.isExpanded, let totalTravelTime = content.totalTravelTime {
      details.append("전체 이동 \(Self.durationText(totalTravelTime))")
    }
    self.arrivalDetailLabel.text = details.joined(separator: " · ")
    self.arrivalDetailLabel.isHidden = false
  }

  private func updateHandleAccessibility(_ button: UIButton) {
    let label = self.isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"
    button.accessibilityLabel = label
  }

  private nonisolated static func durationText(_ seconds: TimeInterval) -> String {
    let minutes = Int((seconds / 60).rounded(.up))
    if minutes >= 60 {
      return "\(minutes / 60)시간 \(minutes % 60)분"
    }
    return "\(minutes)분"
  }

  private static func distanceText(_ meters: Double) -> String {
    if meters >= 1_000 {
      let kilometers = (meters / 1_000).formatted(.number.precision(.fractionLength(0...1)))
      return "\(kilometers)km"
    }
    return "\(meters.formatted(.number.precision(.fractionLength(0))))m"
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
    self.updateArrivalInfo()
    self.updateExpandedContentVisibility()

    let height = isExpanded ? heightRange.upperBound : heightRange.lowerBound
    self.onHeightChange?(height, true)
  }
}

// MARK: - UITableViewDataSource

extension RouteBottomSheetViewController: UITableViewDataSource {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.rows.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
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
    let duration = step.expectedTravelTime.map(Self.durationText)
    let distance = Self.distanceText(step.distanceMeters)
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

