import UIKit

final class RouteWalkingTimelineCell: UITableViewCell {

  static let reuseIdentifier = "RouteWalkingTimeline"

  private enum Metric {
    static let markerSize: CGFloat = 28
    static let markerInset: CGFloat = 4
    static let contentInset: CGFloat = 48
    static let legVerticalSpacing: CGFloat = 20
    static let originDotSize: CGFloat = 10
    static let originBorderWidth: CGFloat = 1.5
  }

  private let rows = UIStackView()
  private let originMarker = UIView()
  private let rail = RouteWalkingTimelineRail()
  private var railConstraints: [NSLayoutConstraint] = []

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    self.setUpLayout()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    self.setUpLayout()
  }

  func configure(with content: RouteGuidanceContent) {
    NSLayoutConstraint.deactivate(self.railConstraints)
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
      if let segment = leg.segment {
        self.appendLeg(segment)
      }
      lastMarker = self.appendDestination(leg, number: index + 1)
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
    self.updateOriginBorderColor()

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
      self.rows.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor, constant: -24),
      self.rail.widthAnchor.constraint(equalToConstant: RouteWalkingTimelineRail.dotSize),
    ])

    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: RouteWalkingTimelineCell, _) in
      cell.updateOriginBorderColor()
      cell.rail.setNeedsDisplay()
    }
  }

  // MARK: - Stops

  private func setUpOriginMarker() {
    self.originMarker.backgroundColor = UIColor(named: "backgroundSurface") ?? .systemBackground
    self.originMarker.layer.cornerRadius = Metric.markerSize / 2
    self.originMarker.layer.borderWidth = Metric.originBorderWidth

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

  private func appendStop(marker: UIView, content: UIView) {
    let row = UIView()
    marker.translatesAutoresizingMaskIntoConstraints = false
    marker.isAccessibilityElement = false
    content.translatesAutoresizingMaskIntoConstraints = false
    row.addSubview(marker)
    row.addSubview(content)
    NSLayoutConstraint.activate([
      marker.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: Metric.markerInset),
      marker.centerYAnchor.constraint(equalTo: row.centerYAnchor),
      marker.widthAnchor.constraint(equalToConstant: Metric.markerSize),
      marker.heightAnchor.constraint(equalToConstant: Metric.markerSize),
      content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: Metric.contentInset),
      content.trailingAnchor.constraint(equalTo: row.trailingAnchor),
      content.centerYAnchor.constraint(equalTo: row.centerYAnchor),
      content.topAnchor.constraint(greaterThanOrEqualTo: row.topAnchor),
      row.heightAnchor.constraint(greaterThanOrEqualTo: marker.heightAnchor),
    ])
    self.rows.addArrangedSubview(row)
  }

  private func appendDestination(_ leg: RouteGuidanceContent.Leg, number: Int) -> UIView {
    let isNextStop = number == 1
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
    if leg.showsPlaceDetails,
       let hours = place.openingHours?.trimmingCharacters(in: .whitespacesAndNewlines),
       !hours.isEmpty {
      let summary = hours.hasPrefix("영업") ? hours : "영업 \(hours)"
      details.addArrangedSubview(Self.makeDetailLabel(summary))
    }
    self.appendStop(marker: badge, content: details)
    return badge
  }

  // MARK: - Walking Legs

  private func appendLeg(_ segment: RouteSegment) {
    let typeLabel = Self.makeLabel(
      "도보",
      font: Self.gothic("ExtraBold", size: 15, fallback: .heavy),
      style: .body,
      color: "routeTextSecondary",
      lineHeight: 22
    )
    let duration = Self.makeLabel(
      RouteGuidanceContent.durationText(segment.expectedTravelTime),
      font: Self.gothic("Bold", size: 16, fallback: .bold),
      style: .body,
      color: "textPrimary",
      lineHeight: 24
    )
    duration.textAlignment = .right
    duration.setContentHuggingPriority(.defaultHigh, for: .horizontal)
    let heading = UIStackView(arrangedSubviews: [typeLabel, duration])
    heading.alignment = .center
    heading.spacing = 8

    let distance = Self.makeDetailLabel(RouteGuidanceContent.distanceText(segment.distanceMeters))
    let details = UIStackView(arrangedSubviews: [heading, distance])
    details.axis = .vertical

    let icon = UILabel()
    icon.text = "🚶🏻"
    icon.font = .systemFont(ofSize: 31.5)
    icon.textAlignment = .center
    icon.isAccessibilityElement = false
    NSLayoutConstraint.activate([
      icon.widthAnchor.constraint(equalToConstant: 42),
      icon.heightAnchor.constraint(equalToConstant: 42),
    ])

    let card = UIStackView(arrangedSubviews: [icon, details])
    card.spacing = 8
    card.alignment = .center
    card.isLayoutMarginsRelativeArrangement = true
    card.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: 12,
      leading: 14,
      bottom: 12,
      trailing: 14
    )
    card.backgroundColor = UIColor(named: "backgroundSubtle")
    card.layer.cornerRadius = 14

    let leg = UIStackView(arrangedSubviews: [card])
    leg.axis = .vertical
    leg.isLayoutMarginsRelativeArrangement = true
    leg.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: Metric.legVerticalSpacing,
      leading: Metric.contentInset,
      bottom: Metric.legVerticalSpacing,
      trailing: 0
    )
    self.rows.addArrangedSubview(leg)
  }

  private func updateOriginBorderColor() {
    let border = UIColor(named: "routeBorder") ?? .separator
    self.originMarker.layer.borderColor = border.resolvedColor(with: self.traitCollection).cgColor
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

private final class RouteWalkingTimelineRail: UIView {

  static let dotSize: CGFloat = 4
  private static let dotSpacing: CGFloat = 9

  override func draw(_ rect: CGRect) {
    let size = Self.dotSize
    let dots = UIBezierPath()
    for y in stride(from: self.bounds.minY, to: self.bounds.maxY, by: Self.dotSpacing) {
      let dot = CGRect(x: self.bounds.midX - size / 2, y: y, width: size, height: size)
      dots.append(UIBezierPath(ovalIn: dot))
    }
    let color = UIColor(named: "textSecondary") ?? .secondaryLabel
    color.resolvedColor(with: self.traitCollection).setFill()
    dots.fill()
  }
}

