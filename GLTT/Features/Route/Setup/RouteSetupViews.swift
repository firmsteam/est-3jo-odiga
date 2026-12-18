import UIKit

enum RouteSetupTypography {
  static func font(
    _ weight: String,
    size: CGFloat,
    style: UIFont.TextStyle,
    fallbackWeight: UIFont.Weight = .regular
  ) -> UIFont {
    let name = "AppleSDGothicNeo-\(weight)"
    let font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: fallbackWeight)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
  }

  fileprivate static func label(
    _ text: String,
    font: UIFont,
    color: String,
    minimumHeight: CGFloat
  ) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = font
    label.textColor = UIColor(named: color)
    label.adjustsFontForContentSizeCategory = true
    label.numberOfLines = 0
    label.heightAnchor.constraint(greaterThanOrEqualToConstant: minimumHeight).isActive = true
    return label
  }
}

private let cardShadowColor = UIColor(red: 31 / 255, green: 26 / 255, blue: 26 / 255, alpha: 1)

final class RouteSetupHeader: UIView {

  var onSelectMode: ((TransportMode) -> Void)?

  private let orderHint = RouteSetupTypography.label(
    "",
    font: RouteSetupTypography.font("SemiBold", size: 14, style: .callout),
    color: "textSecondary",
    minimumHeight: 22
  )
  private let tiles = [
    TransportTile(mode: .walking, emoji: "🚶🏻"),
    TransportTile(mode: .bus, emoji: "🚌"),
    TransportTile(mode: .automobile, emoji: "🚙"),
  ]

  override init(frame: CGRect) {
    super.init(frame: frame)
    self.configureLayout()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func selectMode(_ mode: TransportMode) {
    for tile in self.tiles {
      tile.isSelected = tile.mode == mode
    }
  }

  func updateOrderHint(isEmpty: Bool, canReorder: Bool, isSortedByDistance: Bool) {
    let instruction = "길게 눌러"
    let text: String
    if isEmpty {
      text = "확정한 방문지가 없어요."
    } else if canReorder {
      let prefix = isSortedByDistance ? "가까운 순으로 정렬했어요. " : ""
      text = "\(prefix)\(instruction) 순서를 바꿀 수 있어요."
    } else {
      text = isSortedByDistance ? "가까운 순으로 정렬했어요." : "확정한 방문지예요."
    }
    let attributedText = NSMutableAttributedString(string: text)
    if let range = text.range(of: instruction),
       let color = UIColor(named: "textPrimary") {
      attributedText.addAttribute(
        .foregroundColor,
        value: color,
        range: NSRange(range, in: text)
      )
    }
    self.orderHint.attributedText = attributedText
  }

  private func configureLayout() {
    let progress = UIStackView(arrangedSubviews: (0..<4).map { _ in
      let bar = UIView()
      bar.backgroundColor = UIColor(named: "brandPrimary")
      bar.layer.cornerRadius = 2
      return bar
    })
    progress.spacing = 6
    progress.distribution = .fillEqually
    progress.translatesAutoresizingMaskIntoConstraints = false

    let step = RouteSetupTypography.label(
      "STEP 4 / 4",
      font: RouteSetupTypography.font("Bold", size: 12, style: .caption1),
      color: "textTertiary",
      minimumHeight: 16
    )
    step.accessibilityLabel = "전체 4단계 중 4단계"
    let transportTitle = Self.heading("어떤 이동 수단으로 갈까요?")
    let transportHint = RouteSetupTypography.label(
      "선택한 이동 수단에 맞춰 경로와 소요 시간을 안내해요.",
      font: RouteSetupTypography.font("SemiBold", size: 14, style: .callout),
      color: "textSecondary",
      minimumHeight: 22
    )
    let transportHeader = UIStackView(arrangedSubviews: [step, transportTitle, transportHint])
    transportHeader.axis = .vertical
    transportHeader.spacing = 2
    transportHeader.setCustomSpacing(6, after: step)

    for tile in self.tiles {
      tile.addTarget(self, action: #selector(self.modeDidTap(_:)), for: .touchUpInside)
    }
    let tileStack = UIStackView(arrangedSubviews: self.tiles)
    tileStack.spacing = 10
    tileStack.distribution = .fillEqually

    let divider = UIView()
    divider.backgroundColor = UIColor(named: "borderSubtle")
    divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

    let orderHeader = UIStackView(arrangedSubviews: [Self.heading("방문 순서"), self.orderHint])
    orderHeader.axis = .vertical
    orderHeader.spacing = 2

    let content = UIStackView(
      arrangedSubviews: [transportHeader, tileStack, divider, orderHeader]
    )
    content.axis = .vertical
    content.spacing = 24
    content.setCustomSpacing(20, after: transportHeader)
    content.translatesAutoresizingMaskIntoConstraints = false

    self.addSubview(progress)
    self.addSubview(content)
    NSLayoutConstraint.activate([
      progress.topAnchor.constraint(equalTo: self.topAnchor, constant: 14),
      progress.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 24),
      progress.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -24),
      progress.heightAnchor.constraint(equalToConstant: 4),
      content.topAnchor.constraint(equalTo: progress.bottomAnchor, constant: 16),
      content.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 20),
      content.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -20),
      content.bottomAnchor.constraint(equalTo: self.bottomAnchor, constant: -20),
    ])
  }

  private static func heading(_ text: String) -> UILabel {
    let font = UIFont(name: "Jua-Regular", size: 22) ?? .systemFont(ofSize: 22, weight: .bold)
    let label = RouteSetupTypography.label(
      text,
      font: UIFontMetrics(forTextStyle: .title2).scaledFont(for: font),
      color: "textPrimary",
      minimumHeight: 30
    )
    label.accessibilityTraits.insert(.header)
    return label
  }

  @objc private func modeDidTap(_ sender: TransportTile) {
    self.onSelectMode?(sender.mode)
  }
}

// MARK: - Transport Tile

private final class TransportTile: UIControl {

  let mode: TransportMode
  private let nameLabel: UILabel

  override var isSelected: Bool {
    didSet { self.updateAppearance() }
  }

  override var isHighlighted: Bool {
    didSet { self.alpha = self.isHighlighted ? 0.8 : 1 }
  }

  init(mode: TransportMode, emoji: String) {
    self.mode = mode
    self.nameLabel = RouteSetupTypography.label(
      mode.displayName,
      font: RouteSetupTypography.font("ExtraBold", size: 15, style: .body, fallbackWeight: .heavy),
      color: "textPrimary",
      minimumHeight: 22
    )
    super.init(frame: .zero)

    self.layer.cornerRadius = 24
    self.layer.shadowColor = cardShadowColor.cgColor
    self.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.layer.shadowRadius = 6
    self.layer.shadowOpacity = 0.10
    self.isAccessibilityElement = true
    self.accessibilityLabel = mode.displayName
    self.nameLabel.textAlignment = .center

    let icon = UILabel()
    icon.text = emoji
    icon.font = .systemFont(ofSize: 40)
    icon.textAlignment = .center
    icon.heightAnchor.constraint(equalToConstant: 40).isActive = true

    let content = UIStackView(arrangedSubviews: [icon, self.nameLabel])
    content.axis = .vertical
    content.spacing = 8
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    self.addSubview(content)
    NSLayoutConstraint.activate([
      self.heightAnchor.constraint(greaterThanOrEqualToConstant: 114),
      content.centerYAnchor.constraint(equalTo: self.centerYAnchor),
      content.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 8),
      content.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -8),
      content.topAnchor.constraint(greaterThanOrEqualTo: self.topAnchor, constant: 12),
    ])
    self.updateAppearance()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func updateAppearance() {
    self.backgroundColor = UIColor(named: self.isSelected ? "brandPrimary" : "backgroundSurface")
    self.nameLabel.textColor = UIColor(named: self.isSelected ? "textOnBrand" : "textPrimary")
    self.accessibilityTraits = self.isSelected ? [.button, .selected] : .button
  }
}

// MARK: - Route Order Row

final class RouteSetupStopCell: UITableViewCell {

  static let id = "RouteSetupStopCell"

  private let card = UIView()
  private let order = UILabel()
  private let nameLabel = RouteSetupTypography.label(
    "",
    font: RouteSetupTypography.font("SemiBold", size: 17, style: .headline),
    color: "textPrimary",
    minimumHeight: 24
  )
  private let detailLabel = RouteSetupTypography.label(
    "",
    font: RouteSetupTypography.font("Regular", size: 12, style: .caption1),
    color: "textTertiary",
    minimumHeight: 16
  )
  private let dragHandle = UIImageView(
    image: UIImage(named: "RouteSetupDragHandle")?.withRenderingMode(.alwaysTemplate)
  )
  private var isDragging = false

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    self.configureLayout()
    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: RouteSetupStopCell, _) in
      cell.updateBorder()
    }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(number: Int, name: String, detail: String, isDragging: Bool) {
    self.order.text = String(number)
    self.nameLabel.text = name
    self.detailLabel.text = detail
    self.accessibilityLabel = "\(number)번째 방문지, \(name), \(detail)"
    self.isDragging = isDragging
    self.updateBorder()
  }

  func isHandleHit(at location: CGPoint) -> Bool {
    let handle = self.dragHandle.convert(self.dragHandle.bounds, to: self)
    return handle.insetBy(dx: -10, dy: -10).contains(location)
  }

  func dragPreviewParameters() -> UIDragPreviewParameters {
    let parameters = UIDragPreviewParameters()
    let rect = self.card.convert(self.card.bounds, to: self)
    parameters.visiblePath = UIBezierPath(roundedRect: rect, cornerRadius: 20)
    parameters.backgroundColor = .clear
    return parameters
  }

  private func configureLayout() {
    self.backgroundColor = .clear
    self.selectionStyle = .none
    self.isAccessibilityElement = true

    self.card.backgroundColor = UIColor(named: "backgroundSurface")
    self.card.layer.cornerRadius = 20
    self.card.layer.shadowColor = cardShadowColor.cgColor
    self.card.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.card.layer.shadowRadius = 5
    self.card.translatesAutoresizingMaskIntoConstraints = false

    self.order.backgroundColor = UIColor(named: "backgroundInverse")
    self.order.textColor = UIColor(named: "textOnInverse")
    self.order.font = RouteSetupTypography.font("Bold", size: 12, style: .caption1)
    self.order.textAlignment = .center
    self.order.layer.cornerRadius = 14
    self.order.clipsToBounds = true

    self.dragHandle.tintColor = UIColor(named: "textTertiary")
    self.dragHandle.contentMode = .center

    let place = UIStackView(arrangedSubviews: [self.nameLabel, self.detailLabel])
    place.axis = .vertical
    place.spacing = 2

    let row = UIStackView(arrangedSubviews: [self.order, place, self.dragHandle])
    row.alignment = .center
    row.spacing = 12
    row.translatesAutoresizingMaskIntoConstraints = false

    self.contentView.addSubview(self.card)
    self.card.addSubview(row)
    NSLayoutConstraint.activate([
      self.card.topAnchor.constraint(equalTo: self.contentView.topAnchor),
      self.card.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor, constant: -10),
      self.card.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor, constant: 20),
      self.card.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor, constant: -20),
      row.topAnchor.constraint(equalTo: self.card.topAnchor, constant: 13),
      row.bottomAnchor.constraint(equalTo: self.card.bottomAnchor, constant: -13),
      row.leadingAnchor.constraint(equalTo: self.card.leadingAnchor, constant: 17),
      row.trailingAnchor.constraint(equalTo: self.card.trailingAnchor, constant: -17),
      self.order.widthAnchor.constraint(equalToConstant: 28),
      self.order.heightAnchor.constraint(equalToConstant: 28),
      self.dragHandle.widthAnchor.constraint(equalToConstant: 24),
      self.dragHandle.heightAnchor.constraint(equalToConstant: 24),
    ])
  }

  private func updateBorder() {
    let color = UIColor(named: self.isDragging ? "borderStrong" : "borderSubtle")
    self.card.layer.borderColor = color?.resolvedColor(with: self.traitCollection).cgColor
    self.card.layer.borderWidth = self.isDragging ? 2 : 1
    self.card.layer.shadowOpacity = self.isDragging ? 0.16 : 0
  }
}

