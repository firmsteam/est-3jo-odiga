import UIKit

enum RouteSetupTypography {
  static func font(_ weight: String, size: CGFloat, style: UIFont.TextStyle) -> UIFont {
    let name = "AppleSDGothicNeo-\(weight)"
    let font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
  }

  static func scale(_ label: UILabel, for style: UIFont.TextStyle) {
    label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: label.font)
    label.adjustsFontForContentSizeCategory = true
  }
}

private let cardShadowColor = UIColor(red: 31 / 255, green: 26 / 255, blue: 26 / 255, alpha: 1)

final class RouteSetupHeader: UIView {

  @IBOutlet private weak var walkingTile: RouteSetupTransportTile!
  @IBOutlet private weak var busTile: RouteSetupTransportTile!
  @IBOutlet private weak var automobileTile: RouteSetupTransportTile!
  @IBOutlet private weak var stepLabel: UILabel!
  @IBOutlet private weak var transportTitleLabel: UILabel!
  @IBOutlet private weak var transportHintLabel: UILabel!
  @IBOutlet private weak var orderTitleLabel: UILabel!
  @IBOutlet private weak var orderHintLabel: UILabel!

  var onSelectMode: ((TransportMode) -> Void)?

  private var tiles: [(mode: TransportMode, view: RouteSetupTransportTile)] {
    [(.walking, self.walkingTile), (.bus, self.busTile), (.automobile, self.automobileTile)]
  }

  override func awakeFromNib() {
    super.awakeFromNib()
    RouteSetupTypography.scale(self.stepLabel, for: .caption1)
    RouteSetupTypography.scale(self.transportHintLabel, for: .callout)
    RouteSetupTypography.scale(self.orderHintLabel, for: .callout)

    let titles: [UILabel] = [self.transportTitleLabel, self.orderTitleLabel]
    for title in titles {
      RouteSetupTypography.scale(title, for: .title2)
      title.accessibilityTraits.insert(.header)
    }
  }

  @IBAction private func transportButtonDidTap(_ sender: UIButton) {
    guard let tile = self.tiles.first(where: { $0.view.button === sender }) else { return }
    self.onSelectMode?(tile.mode)
  }

  func selectMode(_ mode: TransportMode?) {
    for tile in self.tiles {
      tile.view.updateSelection(tile.mode == mode)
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
    self.orderHintLabel.attributedText = attributedText
  }
}

// MARK: - Transport Tile

final class RouteSetupTransportTile: UIView {

  @IBOutlet private(set) weak var button: UIButton!
  @IBOutlet private weak var nameLabel: UILabel!

  override func awakeFromNib() {
    super.awakeFromNib()
    RouteSetupTypography.scale(self.nameLabel, for: .body)
    self.accessibilityElements = [self.button] as [UIButton]
    self.layer.shadowColor = cardShadowColor.cgColor
    self.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.layer.shadowRadius = 6
    self.layer.shadowOpacity = 0.10
    self.button.configurationUpdateHandler = { [weak self] button in
      self?.alpha = button.isHighlighted ? 0.8 : 1
    }
  }

  func updateSelection(_ isSelected: Bool) {
    self.button.isSelected = isSelected
    self.button.accessibilityTraits = isSelected ? [.button, .selected] : .button
    self.backgroundColor = UIColor(named: isSelected ? "brandPrimary" : "backgroundSurface")
    self.nameLabel.textColor = UIColor(named: isSelected ? "textOnBrand" : "textPrimary")
  }
}

// MARK: - Route Order Row

final class RouteSetupStopCell: UITableViewCell {

  static let id = "RouteSetupStopCell"

  @IBOutlet private weak var card: UIView!
  @IBOutlet private weak var order: UILabel!
  @IBOutlet private weak var nameLabel: UILabel!
  @IBOutlet private weak var detailLabel: UILabel!
  @IBOutlet private weak var dragHandle: UIImageView!

  private var isDragging = false

  override func awakeFromNib() {
    super.awakeFromNib()
    RouteSetupTypography.scale(self.nameLabel, for: .headline)
    RouteSetupTypography.scale(self.detailLabel, for: .caption1)
    self.isAccessibilityElement = true
    self.dragHandle.image = self.dragHandle.image?.withRenderingMode(.alwaysTemplate)

    self.card.layer.shadowColor = cardShadowColor.cgColor
    self.card.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.card.layer.shadowRadius = 5
    self.updateBorder()

    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: RouteSetupStopCell, _) in
      cell.updateBorder()
    }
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
    parameters.visiblePath = UIBezierPath(
      roundedRect: rect,
      cornerRadius: self.card.layer.cornerRadius
    )
    parameters.backgroundColor = .clear
    return parameters
  }

  private func updateBorder() {
    let color = UIColor(named: self.isDragging ? "borderStrong" : "borderSubtle")
    self.card.layer.borderColor = color?.resolvedColor(with: self.traitCollection).cgColor
    self.card.layer.borderWidth = self.isDragging ? 2 : 1
    self.card.layer.shadowOpacity = self.isDragging ? 0.16 : 0
  }
}

