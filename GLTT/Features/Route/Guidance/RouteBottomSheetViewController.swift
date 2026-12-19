import UIKit

final class RouteBottomSheetViewController: UIViewController {

  @IBOutlet private weak var bodyStack: UIStackView!
  @IBOutlet private weak var etaCard: RouteETACardView!
  @IBOutlet private weak var panelHandleButton: UIButton!
  @IBOutlet private weak var timelineTableView: UITableView!
  @IBOutlet private weak var scrollFadeView: UIImageView!
  @IBOutlet private weak var endGuidanceButton: UIButton!
  @IBOutlet private var expandedBottomConstraint: NSLayoutConstraint!

  var heightRange: (() -> ClosedRange<CGFloat>?)?
  var onHeightChange: ((CGFloat, Bool) -> Void)?
  var onEndGuidance: (() -> Void)?

  #if DEBUG
  var onDebugToolbarToggle: (() -> Void)?
  #endif

  static let sheetCorners = UICornerConfiguration.uniformEdges(
    topRadius: .fixed(38),
    bottomRadius: .fixed(58)
  )

  private var content: RouteGuidanceContent?
  private var routeStatusMessage: String?
  private var isExpanded = false
  private var dragStartHeight: CGFloat = 0

  private enum Metric {
    static let collapsedBottomSpacing: CGFloat = 4
    static let timelineTopSpacing: CGFloat = 24
    static let timelineBottomPadding: CGFloat = 36
    static let scrollFadeCornerInset: CGFloat = 55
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

    self.view.backgroundColor = .clear
    self.view.isOpaque = false
    self.view.cornerConfiguration = Self.sheetCorners
    self.view.clipsToBounds = true
    self.bodyStack.setCustomSpacing(Metric.timelineTopSpacing, after: self.etaCard)
    self.configureFooter()
    #if DEBUG
    self.etaCard.onDebugToolbarToggle = { [weak self] in
      self?.onDebugToolbarToggle?()
    }
    #endif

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

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    guard self.isExpanded else { return }

    let buttonHeight = self.endGuidanceButton.bounds.height
    let bottomInset = buttonHeight + Metric.timelineBottomPadding
    guard self.timelineTableView.contentInset.bottom != bottomInset else { return }

    self.timelineTableView.contentInset.bottom = bottomInset
    self.timelineTableView.verticalScrollIndicatorInsets.bottom = bottomInset
  }

  private func configureFooter() {
    let capInsets = UIEdgeInsets(
      top: 0,
      left: Metric.scrollFadeCornerInset,
      bottom: 0,
      right: Metric.scrollFadeCornerInset
    )
    self.scrollFadeView.image = self.scrollFadeView.image?
      .resizableImage(withCapInsets: capInsets, resizingMode: .stretch)
      .withRenderingMode(.alwaysTemplate)
    self.scrollFadeView.tintColor = UIColor(named: "backgroundSurface") ?? .systemBackground
    self.configureEndGuidanceButton()
  }

  private func configureEndGuidanceButton() {
    guard let button = self.endGuidanceButton,
          let storyboardConfiguration = button.configuration
    else {
      return
    }

    var configuration = UIButton.Configuration.prominentGlass()
    configuration.buttonSize = .large
    configuration.cornerStyle = storyboardConfiguration.cornerStyle
    configuration.baseBackgroundColor = storyboardConfiguration.baseBackgroundColor
    button.configuration = configuration
    button.accessibilityLabel = storyboardConfiguration.title

    let title = UILabel()
    title.text = storyboardConfiguration.title
    let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 16)
      ?? .systemFont(ofSize: 16, weight: .bold)
    title.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: font)
    title.textColor = UIColor(named: "textOnBrand")
    title.textAlignment = .center
    title.numberOfLines = 0
    title.adjustsFontForContentSizeCategory = true
    title.isAccessibilityElement = false
    title.isUserInteractionEnabled = false
    title.translatesAutoresizingMaskIntoConstraints = false
    button.addSubview(title)
    NSLayoutConstraint.activate([
      title.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 20),
      title.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -20),
      title.centerYAnchor.constraint(equalTo: button.centerYAnchor),
      title.topAnchor.constraint(greaterThanOrEqualTo: button.topAnchor, constant: 12),
    ])
  }

  // MARK: - Rendering

  func render(_ content: RouteGuidanceContent?, statusMessage: String?) {
    self.content = content
    self.routeStatusMessage = statusMessage
    guard self.isViewLoaded else { return }

    self.updateContent()
  }

  private func updateContent() {
    self.updateETACard()
    self.updateExpandedContentVisibility()
    self.timelineTableView.backgroundView?.isHidden = self.hasStops
    self.timelineTableView.reloadData()
  }

  private func updateExpandedContentVisibility() {
    self.expandedBottomConstraint.isActive = self.isExpanded
    self.timelineTableView.isHidden = !self.isExpanded
    self.scrollFadeView.isHidden = !self.isExpanded
    self.endGuidanceButton.isHidden = !self.isExpanded
  }

  private func updateETACard() {
    let nextLeg = self.content?.nextLeg
    let arrivalDate = self.content?.arrivalDate
    let duration = arrivalDate == nil ? nil : nextLeg?.segment.map {
      RouteGuidanceContent.durationText($0.expectedTravelTime)
    }
    self.etaCard.render(
      destination: nextLeg?.destination.name,
      stopNumber: self.content.map { $0.nextStopIndex + 1 },
      arrivalDate: arrivalDate,
      duration: duration,
      statusMessage: self.routeStatusMessage,
      isComplete: self.content?.isComplete == true
    )
  }

  // MARK: - Sheet Interaction

  #if DEBUG
  func collapseForDebugToolbar() {
    guard self.isExpanded, let heightRange = self.heightRange?() else { return }

    self.setExpanded(false, heightRange: heightRange)
  }
  #endif

  @IBAction private func panelHandleDidTap(_: UIButton) {
    guard let heightRange = self.heightRange?()
    else {
      return
    }

    self.setExpanded(!self.isExpanded, heightRange: heightRange)
  }

  @IBAction private func panelHandleDidPan(_ gesture: UIPanGestureRecognizer) {
    guard let heightRange = self.heightRange?()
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
      self.setExpanded(draggedHeight >= midpoint, heightRange: heightRange)

    case .cancelled:
      self.setExpanded(self.isExpanded, heightRange: heightRange)

    default:
      break
    }
  }

  @IBAction private func endGuidanceButtonDidTap(_ sender: UIButton) {
    self.onEndGuidance?()
  }

  private func setExpanded(_ isExpanded: Bool, heightRange: ClosedRange<CGFloat>) {
    self.isExpanded = isExpanded
    self.panelHandleButton.accessibilityLabel = isExpanded ? "경로 안내 접기" : "경로 안내 펼치기"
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

