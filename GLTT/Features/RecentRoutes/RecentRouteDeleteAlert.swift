import UIKit

final class RecentRouteDeleteAlert: UIViewController {
  private let count: Int
  private let onDelete: () -> Void
  private let actions = UIStackView()

  init(count: Int, onDelete: @escaping () -> Void) {
    self.count = count
    self.onDelete = onDelete
    super.init(nibName: nil, bundle: nil)
    self.modalPresentationStyle = .overFullScreen
    self.modalTransitionStyle = .crossDissolve
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError()
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.view.backgroundColor = .overlayDim
    self.view.accessibilityViewIsModal = true

    let heading = self.label(String(localized: "선택한 경로를 삭제할까요?"), title: true)
    heading.accessibilityTraits.insert(.header)
    let message = self.label(
      String(localized: "선택한 경로 \(self.count)개를 삭제해요. 삭제한 경로는 다시 불러올 수 없어요."),
      title: false
    )
    let cancel = self.button(String(localized: "취소"), color: .textPrimary)
    let delete = self.button(String(localized: "삭제"), color: .systemRed)
    cancel.addTarget(self, action: #selector(self.cancelDidTap), for: .touchUpInside)
    delete.addTarget(self, action: #selector(self.deleteDidTap), for: .touchUpInside)
    self.actions.addArrangedSubview(cancel)
    self.actions.addArrangedSubview(delete)
    self.actions.distribution = .fillEqually
    self.actions.spacing = 8
    self.updateActionLayout()
    self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (alert: RecentRouteDeleteAlert, _) in
      alert.updateActionLayout()
    }

    let copy = UIStackView(arrangedSubviews: [heading, message])
    copy.axis = .vertical
    copy.spacing = 10
    copy.isLayoutMarginsRelativeArrangement = true
    copy.directionalLayoutMargins = .init(top: 0, leading: 8, bottom: 0, trailing: 8)
    let content = UIStackView(arrangedSubviews: [copy, self.actions])
    content.axis = .vertical
    content.spacing = 26
    content.isLayoutMarginsRelativeArrangement = true
    content.directionalLayoutMargins = .init(top: 22, leading: 14, bottom: 14, trailing: 14)
    self.installPanel(content)
  }

  private func installPanel(_ content: UIView) {
    let panel = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    panel.contentView.backgroundColor = UIColor.backgroundSurface.withAlphaComponent(0.18)
    panel.layer.cornerRadius = 38
    panel.layer.cornerCurve = .continuous
    panel.clipsToBounds = true
    let scroll = UIScrollView()
    scroll.contentInsetAdjustmentBehavior = .never
    self.view.addSubview(panel)
    panel.contentView.addSubview(scroll)
    scroll.addSubview(content)
    for view in [panel, scroll, content] {
      view.translatesAutoresizingMaskIntoConstraints = false
    }

    let safe = self.view.safeAreaLayoutGuide
    let width = panel.widthAnchor.constraint(equalToConstant: 300)
    width.priority = .init(999)
    let height = scroll.heightAnchor.constraint(equalTo: scroll.contentLayoutGuide.heightAnchor)
    height.priority = .defaultHigh
    NSLayoutConstraint.activate([
      width,
      height,
      panel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
      panel.centerYAnchor.constraint(equalTo: safe.centerYAnchor, constant: 5),
      panel.widthAnchor.constraint(lessThanOrEqualTo: safe.widthAnchor, constant: -32),
      panel.heightAnchor.constraint(lessThanOrEqualTo: safe.heightAnchor, constant: -32),
      scroll.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
      scroll.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
      content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
    ])
  }

  private func label(_ text: String, title: Bool) -> UILabel {
    let label = UILabel()
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byCharWrapping
    paragraph.lineSpacing = 3
    label.attributedText = NSAttributedString(
      string: text,
      attributes: [.paragraphStyle: paragraph]
    )
    label.textColor = .textPrimary
    label.numberOfLines = 0
    let font = title ? RecentRouteFont.alertTitle : RecentRouteFont.body
    label.font = UIFontMetrics.default.scaledFont(for: font)
    label.adjustsFontForContentSizeCategory = true
    label.setContentCompressionResistancePriority(.required, for: .vertical)
    label.heightAnchor.constraint(greaterThanOrEqualToConstant: title ? 22 : 40).isActive = true
    return label
  }

  private func button(_ title: String, color: UIColor) -> UIButton {
    var style = UIButton.Configuration.filled()
    style.title = title
    style.cornerStyle = .capsule
    style.baseBackgroundColor = UIColor.label.withAlphaComponent(0.1)
    style.baseForegroundColor = color
    style.titleTextAttributesTransformer = .init { attributes in
      var result = attributes
      result.font = UIFontMetrics.default.scaledFont(for: RecentRouteFont.button)
      return result
    }
    let button = UIButton(configuration: style)
    button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
    button.setContentCompressionResistancePriority(.required, for: .vertical)
    return button
  }

  private func updateActionLayout() {
    let isLarge = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
    self.actions.axis = isLarge ? .vertical : .horizontal
  }

  override func accessibilityPerformEscape() -> Bool {
    self.cancelDidTap()
    return true
  }

  @objc private func cancelDidTap() {
    guard !self.isBeingDismissed else { return }
    self.dismiss(animated: true)
  }

  @objc private func deleteDidTap() {
    guard !self.isBeingDismissed else { return }
    self.dismiss(animated: true, completion: self.onDelete)
  }
}
