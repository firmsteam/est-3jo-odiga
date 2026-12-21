import UIKit

final class RouteTimelineCell: UITableViewCell {

  static let reuseIdentifier = "RouteSegmentTimeline"

  private enum Metric {
    static let markerSize: CGFloat = 28
    static let markerInset: CGFloat = 4
    static let contentInset: CGFloat = 48
    static let legVerticalSpacing: CGFloat = 20
    static let finalDrivingCardOffset: CGFloat = 4
    static let transportIconSize: CGFloat = 42
    static let cardContentSpacing: CGFloat = 8
    static let transferMarkerSize: CGFloat = 20
    static let originDotSize: CGFloat = 10
    static let originBorderWidth: CGFloat = 1.5
  }

  private let rows = UIStackView()
  private let originMarker = UIView()
  private let rail = RouteTimelineRail()
  private lazy var bottomConstraint = self.rows.bottomAnchor.constraint(
    equalTo: self.contentView.bottomAnchor,
    constant: -24
  )
  private var railConstraints: [NSLayoutConstraint] = []
  private var busRails: [UIView] = []

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    self.setUpLayout()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    self.setUpLayout()
  }

  func configure(with content: RouteGuidanceContent) {
    let isDriving = content.transportMode == .automobile
    self.rail.isSolid = isDriving
    self.bottomConstraint.constant = content.transportMode == .walking ? -24 : 0
    NSLayoutConstraint.deactivate(self.railConstraints)
    self.busRails.forEach { $0.removeFromSuperview() }
    self.busRails.removeAll()
    self.rows.arrangedSubviews.forEach { $0.removeFromSuperview() }

    let originName = Self.makeLabel(
      content.originName,
      font: Self.gothic("SemiBold", size: 17, fallback: .semibold),
      style: .headline,
      color: "textPrimary",
      lineHeight: 24
    )
    self.appendStop(marker: self.originMarker, content: originName)

    var lastMarker = self.originMarker
    for (index, leg) in content.legs.enumerated() {
      let number = index + 1
      let isNextStop = index == content.nextStopIndex
      if content.transportMode == .bus {
        lastMarker = self.appendTransitLeg(leg, number: number, isNextStop: isNextStop)
        continue
      }

      if let segment = leg.segment {
        let card = Self.makeTravelCard(
          mode: content.transportMode,
          distance: segment.distanceMeters,
          duration: segment.expectedTravelTime,
          isFirstDrivingCard: isDriving && index == 0,
          durationLineHeight: isDriving ? 22 : 24
        )
        let isLastDrivingCard = isDriving && index == content.legs.count - 1
        let offset = isLastDrivingCard ? Metric.finalDrivingCardOffset : 0
        self.appendCard(
          card,
          top: Metric.legVerticalSpacing - offset,
          bottom: Metric.legVerticalSpacing + offset
        )
      }
      lastMarker = self.appendDestination(leg, number: number, isNextStop: isNextStop)
    }

    self.railConstraints = [
      self.rail.centerXAnchor.constraint(equalTo: self.originMarker.centerXAnchor),
      self.rail.topAnchor.constraint(equalTo: self.originMarker.centerYAnchor),
      self.rail.bottomAnchor.constraint(equalTo: lastMarker.centerYAnchor),
    ]
    NSLayoutConstraint.activate(self.railConstraints)
  }

  private func setUpLayout() {
    self.backgroundColor = .clear
    self.selectionStyle = .none
    self.setUpOriginMarker()

    self.rows.axis = .vertical
    self.rows.translatesAutoresizingMaskIntoConstraints = false
    self.contentView.addSubview(self.rows)

    self.rail.translatesAutoresizingMaskIntoConstraints = false
    self.rail.isUserInteractionEnabled = false
    self.rail.isOpaque = false
    self.rail.contentMode = .redraw
    self.contentView.insertSubview(self.rail, belowSubview: self.rows)
    NSLayoutConstraint.activate([
      self.rows.topAnchor.constraint(equalTo: self.contentView.topAnchor),
      self.rows.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
      self.rows.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor),
      self.bottomConstraint,
      self.rail.widthAnchor.constraint(equalToConstant: RouteTimelineRail.width),
    ])

    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: RouteTimelineCell, _) in
      cell.rail.setNeedsDisplay()
    }
  }

  // MARK: - Stops

  private func setUpOriginMarker() {
    Self.setUpOutlinedMarker(self.originMarker, size: Metric.markerSize)

    let inset = (Metric.markerSize - Metric.originDotSize) / 2
    let dot = UIView(frame: CGRect(
      x: inset,
      y: inset,
      width: Metric.originDotSize,
      height: Metric.originDotSize
    ))
    dot.backgroundColor = UIColor(named: "locationCurrent") ?? .systemTeal
    dot.layer.cornerRadius = Metric.originDotSize / 2
    self.originMarker.addSubview(dot)
  }

  private static func setUpOutlinedMarker(_ marker: UIView, size: CGFloat) {
    marker.backgroundColor = UIColor(named: "backgroundSurface") ?? .systemBackground
    marker.layer.cornerRadius = size / 2
    marker.layer.borderWidth = Metric.originBorderWidth
    Self.updateMarkerBorder(marker)
    marker.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: UIView, _) in
      Self.updateMarkerBorder(view)
    }
  }

  private static func updateMarkerBorder(_ marker: UIView) {
    let border = UIColor(named: "routeBorder") ?? .separator
    marker.layer.borderColor = border.resolvedColor(with: marker.traitCollection).cgColor
  }

  private func appendStop(
    marker: UIView,
    content: UIView,
    markerSize: CGFloat = Metric.markerSize
  ) {
    let row = UIView()
    let markerInset = Metric.markerInset + (Metric.markerSize - markerSize) / 2
    marker.translatesAutoresizingMaskIntoConstraints = false
    marker.isAccessibilityElement = false
    content.translatesAutoresizingMaskIntoConstraints = false
    row.addSubview(marker)
    row.addSubview(content)
    NSLayoutConstraint.activate([
      marker.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: markerInset),
      marker.centerYAnchor.constraint(equalTo: row.centerYAnchor),
      marker.widthAnchor.constraint(equalToConstant: markerSize),
      marker.heightAnchor.constraint(equalToConstant: markerSize),
      content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: Metric.contentInset),
      content.trailingAnchor.constraint(equalTo: row.trailingAnchor),
      content.centerYAnchor.constraint(equalTo: row.centerYAnchor),
      content.topAnchor.constraint(greaterThanOrEqualTo: row.topAnchor),
      row.heightAnchor.constraint(greaterThanOrEqualTo: marker.heightAnchor),
    ])
    self.rows.addArrangedSubview(row)
  }

  private func appendDestination(
    _ leg: RouteGuidanceContent.Leg,
    number: Int,
    isNextStop: Bool
  ) -> UIView {
    let badge = UIView()
    badge.backgroundColor = UIColor(named: isNextStop ? "brandPrimary" : "backgroundInverse")
    badge.layer.cornerRadius = Metric.markerSize / 2
    badge.accessibilityElementsHidden = true
    let numberLabel = UILabel(
      frame: CGRect(x: 0, y: 0, width: Metric.markerSize, height: Metric.markerSize)
    )
    numberLabel.text = String(number)
    numberLabel.textAlignment = .center
    numberLabel.font = Self.gothic("ExtraBold", size: 16, fallback: .heavy)
    numberLabel.textColor = UIColor(named: isNextStop ? "textOnBrand" : "textOnInverse")
    badge.addSubview(numberLabel)

    let place = leg.destination
    let title = Self.makeLabel(
      place.name,
      font: UIFont(name: "Jua-Regular", size: 19) ?? .systemFont(ofSize: 19, weight: .bold),
      style: .title3,
      color: "textPrimary",
      lineHeight: 26
    )
    title.accessibilityLabel = "\(number)번째 방문지, \(place.name)"
    if isNextStop {
      title.accessibilityValue = "다음 장소"
    }

    let details = UIStackView(arrangedSubviews: [title])
    details.axis = .vertical
    if let hours = place.openingHours?.trimmingCharacters(in: .whitespacesAndNewlines),
       !hours.isEmpty {
      let summary = hours.hasPrefix("영업") ? hours : "영업 \(hours)"
      details.addArrangedSubview(Self.makeDetailLabel(summary))
    }
    self.appendStop(marker: badge, content: details)
    return badge
  }

  // MARK: - Route Segments

  private static func makeTravelCard(
    mode: TransportMode,
    distance: Double,
    duration: TimeInterval?,
    isFirstDrivingCard: Bool = false,
    durationLineHeight: CGFloat = 22,
    walkingDetail: String? = nil
  ) -> UIStackView {
    let typeLabel = Self.makeLabel(
      mode.displayName,
      font: Self.gothic("ExtraBold", size: 15, fallback: .heavy),
      style: .body,
      color: "routeTextSecondary",
      lineHeight: 22
    )
    let heading = Self.makeHeading(typeLabel, duration: duration, lineHeight: durationLineHeight)
    let distanceLabel = Self.makeDetailLabel(RouteGuidanceContent.distanceText(distance))
    let icon = mode == .automobile ? "🚙" : "🚶🏻"
    var rows: [UIView] = [heading, distanceLabel]
    if let walkingDetail {
      rows.append(Self.makeDetailLabel(walkingDetail))
    }
    let main = Self.makeCardMain(icon: icon, enlarged: isFirstDrivingCard, rows: rows)
    return Self.makeCard(rows: [main])
  }

  private static func makeHeading(
    _ title: UIView,
    duration: TimeInterval?,
    lineHeight: CGFloat = 22
  ) -> UIStackView {
    let heading = UIStackView(arrangedSubviews: [title])
    heading.alignment = .center
    heading.spacing = Metric.cardContentSpacing
    guard let duration else { return heading }

    let durationLabel = Self.makeLabel(
      RouteGuidanceContent.durationText(duration),
      font: Self.gothic("Bold", size: 16, fallback: .bold),
      style: .body,
      color: "textPrimary",
      lineHeight: lineHeight
    )
    durationLabel.textAlignment = .right
    durationLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
    heading.addArrangedSubview(durationLabel)
    return heading
  }

  private static func makeCardMain(
    icon: String,
    enlarged: Bool = false,
    rows: [UIView]
  ) -> UIStackView {
    let details = UIStackView(arrangedSubviews: rows)
    details.axis = .vertical

    let iconLabel = UILabel()
    iconLabel.text = icon
    iconLabel.font = .systemFont(ofSize: enlarged ? 34.5 : 31.5)
    iconLabel.textAlignment = .center
    iconLabel.isAccessibilityElement = false
    NSLayoutConstraint.activate([
      iconLabel.widthAnchor.constraint(equalToConstant: Metric.transportIconSize),
      iconLabel.heightAnchor.constraint(equalToConstant: Metric.transportIconSize),
    ])
    let main = UIStackView(arrangedSubviews: [iconLabel, details])
    main.spacing = Metric.cardContentSpacing
    main.alignment = .center
    return main
  }

  private static func makeCard(rows: [UIView]) -> UIStackView {
    let card = UIStackView(arrangedSubviews: rows)
    card.axis = .vertical
    card.spacing = Metric.cardContentSpacing
    card.isLayoutMarginsRelativeArrangement = true
    card.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: 12,
      leading: 14,
      bottom: 12,
      trailing: 14
    )
    card.backgroundColor = UIColor(named: "backgroundSubtle")
    card.layer.cornerRadius = 14
    return card
  }

  private func appendCard(_ card: UIView, top: CGFloat, bottom: CGFloat) {
    let leg = UIStackView(arrangedSubviews: [card])
    leg.axis = .vertical
    leg.isLayoutMarginsRelativeArrangement = true
    leg.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: top,
      leading: Metric.contentInset,
      bottom: bottom,
      trailing: 0
    )
    self.rows.addArrangedSubview(leg)
  }

  private static func makeDetailLabel(_ text: String) -> UILabel {
    Self.makeLabel(
      text,
      font: Self.gothic("SemiBold", size: 14, fallback: .semibold),
      style: .callout,
      color: "routeTextTertiary",
      lineHeight: 20
    )
  }

  private static func makeLabel(
    _ text: String,
    font: UIFont,
    style: UIFont.TextStyle,
    color: String,
    lineHeight: CGFloat
  ) -> UILabel {
    let label = UILabel()
    label.text = text
    label.textColor = UIColor(named: color)
    label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    label.adjustsFontForContentSizeCategory = true
    label.numberOfLines = 0
    label.heightAnchor.constraint(greaterThanOrEqualToConstant: lineHeight).isActive = true
    return label
  }

  private static func gothic(_ weight: String, size: CGFloat, fallback: UIFont.Weight) -> UIFont {
    UIFont(name: "AppleSDGothicNeo-\(weight)", size: size)
      ?? .systemFont(ofSize: size, weight: fallback)
  }
}

// MARK: - Bus Timeline

private extension RouteTimelineCell {
  func appendTransitLeg(
    _ leg: RouteGuidanceContent.Leg,
    number: Int,
    isNextStop: Bool
  ) -> UIView {
    let steps = leg.segment?.steps ?? []
    var hasTakenBus = false
    var previousAlightingStop: String?

    for (index, step) in steps.enumerated() {
      let top: CGFloat = index == 0 ? Metric.legVerticalSpacing : 10
      let bottom: CGFloat = index == steps.count - 1 ? Metric.legVerticalSpacing : 10

      if step.transportMode == .bus {
        let boardingStop = step.busRide?.stops.first
        if hasTakenBus {
          self.appendTransfer(at: boardingStop ?? previousAlightingStop)
        }

        let card = Self.makeBusCard(step)
        self.appendCard(card, top: top, bottom: bottom)
        self.addBusRail(alongside: card)
        hasTakenBus = true
        previousAlightingStop = step.busRide?.stops.last
      } else {
        let card = Self.makeTravelCard(
          mode: step.transportMode,
          distance: step.distanceMeters,
          duration: step.expectedTravelTime,
          walkingDetail: Self.walkingDetail(for: step)
        )
        self.appendCard(card, top: top, bottom: bottom)
      }
    }

    return self.appendDestination(leg, number: number, isNextStop: isNextStop)
  }

  static func walkingDetail(for step: RouteStep) -> String? {
    let stops = step.walkingStops.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    if let first = stops.first, let last = stops.last {
      return first == last ? first : "\(first) → \(last)"
    }
    let guidance = step.instruction?.trimmingCharacters(in: .whitespacesAndNewlines)
    return guidance?.isEmpty == false ? guidance : nil
  }

  func addBusRail(alongside card: UIView) {
    let line = UIView()
    line.backgroundColor = UIColor(named: "routeBusLine") ?? .systemYellow
    line.isUserInteractionEnabled = false
    line.translatesAutoresizingMaskIntoConstraints = false
    self.contentView.insertSubview(line, belowSubview: self.rows)
    NSLayoutConstraint.activate([
      line.leadingAnchor.constraint(equalTo: self.rail.leadingAnchor),
      line.trailingAnchor.constraint(equalTo: self.rail.trailingAnchor),
      line.topAnchor.constraint(equalTo: card.topAnchor),
      line.bottomAnchor.constraint(equalTo: card.bottomAnchor),
    ])
    self.busRails.append(line)
  }

  func appendTransfer(at stop: String?) {
    let marker = UIView()
    Self.setUpOutlinedMarker(marker, size: Metric.transferMarkerSize)

    let title = Self.makeLabel(
      "환승",
      font: Self.gothic("ExtraBold", size: 15, fallback: .heavy),
      style: .body,
      color: "routeTextSecondary",
      lineHeight: 20
    )
    title.numberOfLines = 1
    title.setContentHuggingPriority(.required, for: .horizontal)
    let content = UIStackView(arrangedSubviews: [title])
    content.alignment = .center
    content.spacing = 6
    if let stop {
      content.addArrangedSubview(Self.makeStopName(stop))
    }
    self.appendStop(marker: marker, content: content, markerSize: Metric.transferMarkerSize)
  }

  static func makeBusCard(_ step: RouteStep) -> UIStackView {
    let ride = step.busRide
    let lineType = ride?.lineType?.trimmingCharacters(in: .whitespacesAndNewlines)
    let (color, hasLightText) = Self.busBadgeStyle(for: lineType)
    let type = lineType.flatMap { $0.isEmpty ? nil : $0 } ?? "버스"
    let badge = Self.makeBadge(type, background: color, foreground: hasLightText ? .white : .black)
    let title = UIStackView(arrangedSubviews: [badge])
    title.alignment = .center
    title.spacing = Metric.cardContentSpacing
    if let number = ride?.lineNumber.trimmingCharacters(in: .whitespacesAndNewlines),
       !number.isEmpty {
      let displayNumber = number.last?.isNumber == true ? "\(number)번" : number
      title.addArrangedSubview(Self.makeLabel(
        displayNumber,
        font: Self.gothic("ExtraBold", size: 15, fallback: .heavy),
        style: .body,
        color: "textPrimary",
        lineHeight: 22
      ))
    } else {
      title.addArrangedSubview(UIView())
    }

    let heading = Self.makeHeading(title, duration: step.expectedTravelTime)
    let stops = ride?.stops ?? []
    var details: [UIView] = [heading]
    if stops.count > 1 {
      details.append(Self.makeDetailLabel("\(stops.count - 1)개 정류장"))
    }
    var rows: [UIView] = [Self.makeCardMain(icon: "🚌", rows: details)]
    if let boarding = stops.first {
      let stopRows = UIStackView(arrangedSubviews: [Self.makeBusStop("승차", stop: boarding)])
      stopRows.axis = .vertical
      stopRows.spacing = 4
      stopRows.isLayoutMarginsRelativeArrangement = true
      let textInset = Metric.transportIconSize + Metric.cardContentSpacing
      stopRows.directionalLayoutMargins.leading = textInset
      if stops.count > 1, let alighting = stops.last {
        stopRows.addArrangedSubview(Self.makeBusStop("하차", stop: alighting))
      }
      rows.append(stopRows)
    }
    return Self.makeCard(rows: rows)
  }

  static func makeBusStop(_ action: String, stop: String) -> UIView {
    let badge = Self.makeBadge(
      action,
      background: UIColor(named: "backgroundSurface") ?? .systemBackground,
      foreground: UIColor(named: "routeTextSecondary") ?? .label,
      cornerRadius: 6
    )
    let row = UIStackView(arrangedSubviews: [badge, Self.makeStopName(stop)])
    row.spacing = Metric.cardContentSpacing
    row.alignment = .center
    return row
  }

  static func makeStopName(_ stop: String) -> UILabel {
    Self.makeLabel(
      stop,
      font: Self.gothic("Regular", size: 15, fallback: .regular),
      style: .body,
      color: "textPrimary",
      lineHeight: 22
    )
  }

  static func makeBadge(
    _ text: String,
    background: UIColor,
    foreground: UIColor,
    cornerRadius: CGFloat = 5
  ) -> UIView {
    let label = Self.makeLabel(
      text,
      font: Self.gothic("Bold", size: 12, fallback: .bold),
      style: .caption1,
      color: "textOnInverse",
      lineHeight: 16
    )
    label.textColor = foreground
    label.numberOfLines = 1
    label.setContentHuggingPriority(.required, for: .horizontal)
    label.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

    let badge = UIStackView(arrangedSubviews: [label])
    badge.backgroundColor = background
    badge.layer.cornerRadius = cornerRadius
    badge.isLayoutMarginsRelativeArrangement = true
    badge.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: 1,
      leading: 6,
      bottom: 1,
      trailing: 6
    )
    return badge
  }

  static func busBadgeStyle(for lineType: String?) -> (UIColor, Bool) {
    switch lineType {
    case "급행": (UIColor(named: "busRouteExpress") ?? .systemRed, true)
    case "간선": (UIColor(named: "busRouteTrunk") ?? .systemBlue, true)
    case "지선": (UIColor(named: "busRouteBranch") ?? .systemGreen, true)
    default: (UIColor(named: "transportBus") ?? .systemYellow, false)
    }
  }
}

private final class RouteTimelineRail: UIView {

  static let width: CGFloat = 4
  private static let dotSpacing: CGFloat = 9

  var isSolid = false {
    didSet {
      if self.isSolid != oldValue {
        self.setNeedsDisplay()
      }
    }
  }

  override func draw(_ rect: CGRect) {
    let color = self.isSolid
      ? UIColor(named: "transportCar") ?? .systemBlue
      : UIColor(named: "textSecondary") ?? .secondaryLabel
    color.resolvedColor(with: self.traitCollection).setFill()

    if self.isSolid {
      UIRectFill(self.bounds)
      return
    }

    let size = Self.width
    let dots = UIBezierPath()
    for y in stride(from: self.bounds.minY, to: self.bounds.maxY, by: Self.dotSpacing) {
      let dot = CGRect(x: self.bounds.midX - size / 2, y: y, width: size, height: size)
      dots.append(UIBezierPath(ovalIn: dot))
    }
    dots.fill()
  }
}

