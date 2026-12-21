import UIKit

final class RouteBottomSheetViewController: UIViewController {

  @IBOutlet private weak var bodyStack: UIStackView!
  @IBOutlet private weak var etaCard: RouteETACardView!
  @IBOutlet private weak var timelineTableView: UITableView!
  @IBOutlet private weak var scrollFadeView: UIImageView!
  @IBOutlet private weak var endGuidanceButton: UIButton!
  @IBOutlet private var expandedBottomConstraint: NSLayoutConstraint!

  var onLayoutChange: (() -> Void)?
  var onEndGuidance: (() -> Void)?

  #if DEBUG
  var onDebugToolbarToggle: (() -> Void)?
  #endif

  static let storyboardIdentifier = "RouteBottomSheet"
  static let collapsedDetent = UISheetPresentationController.Detent.Identifier("routeCollapsed")

  private var content: RouteGuidanceContent?
  private var routeStatusMessage: String?
  private var isRouteLoading = false
  private var isExpanded = false
  private var collapsedHeight = Metric.minimumCollapsedHeight

  private enum Metric {
    static let minimumCollapsedHeight: CGFloat = 224
    static let collapsedBottomSpacing: CGFloat = 4
    static let timelineTopSpacing: CGFloat = 24
    static let timelineBottomPadding: CGFloat = 36
    static let scrollFadeCornerInset: CGFloat = 55
  }

  private var hasStops: Bool {
    self.content?.legs.isEmpty == false
  }

  func configurePresentation() {
    self.modalPresentationStyle = .pageSheet
    guard let sheet = self.sheetPresentationController else { return }

    sheet.detents = [
      .custom(identifier: Self.collapsedDetent) { [weak self] context in
        let height = self?.collapsedHeight ?? Metric.minimumCollapsedHeight
        return min(height, max(0, context.maximumDetentValue - 1))
      },
      .large(),
    ]
    sheet.selectedDetentIdentifier = Self.collapsedDetent
    sheet.largestUndimmedDetentIdentifier = .large
    sheet.prefersGrabberVisible = true
    sheet.prefersScrollingExpandsWhenScrolledToEdge = false
    sheet.prefersEdgeAttachedInCompactHeight = true
    sheet.preferredCornerRadius = 38
    sheet.delegate = self
  }

  private func updateCollapsedHeight() {
    guard self.etaCard.bounds.width > 0 else { return }

    let cardHeight = self.etaCard.systemLayoutSizeFitting(
      CGSize(width: self.etaCard.bounds.width, height: UIView.layoutFittingCompressedSize.height),
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    ).height
    let height = max(
      Metric.minimumCollapsedHeight,
      ceil(self.bodyStack.frame.minY + cardHeight + Metric.collapsedBottomSpacing)
    )
    guard height != self.collapsedHeight else { return }

    self.collapsedHeight = height
    self.sheetPresentationController?.invalidateDetents()
  }

  // MARK: - Setup

  override func viewDidLoad() {
    super.viewDidLoad()

    self.view.backgroundColor = .clear
    self.view.isOpaque = false
    self.bodyStack.setCustomSpacing(Metric.timelineTopSpacing, after: self.etaCard)
    self.configureFooter()
    #if DEBUG
    self.etaCard.onDebugToolbarToggle = { [weak self] in
      self?.onDebugToolbarToggle?()
    }
    #endif

    self.timelineTableView.dataSource = self
    self.timelineTableView.rowHeight = UITableView.automaticDimension
    self.timelineTableView.showsVerticalScrollIndicator = false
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

    self.updateCollapsedHeight()
    self.onLayoutChange?()
    guard self.isExpanded else { return }

    let buttonHeight = self.endGuidanceButton.bounds.height
    let bottomInset = buttonHeight + Metric.timelineBottomPadding
    guard self.timelineTableView.contentInset.bottom != bottomInset else { return }

    self.timelineTableView.contentInset.bottom = bottomInset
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

  func render(_ content: RouteGuidanceContent?, statusMessage: String?, isLoading: Bool) {
    self.content = content
    self.routeStatusMessage = statusMessage
    self.isRouteLoading = isLoading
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
    let walkingFallbackMessage = self.content?.transportMode == .bus
      && nextLeg?.transportMode == .walking
      && duration != nil
      ? "버스 경로가 없어 도보로 안내합니다."
      : nil
    self.etaCard.render(
      destination: nextLeg?.destination.name,
      stopNumber: self.content.map { $0.nextStopIndex + 1 },
      arrivalDate: arrivalDate,
      duration: duration,
      statusMessage: self.routeStatusMessage ?? walkingFallbackMessage,
      isLoading: self.isRouteLoading,
      isComplete: self.content?.isComplete == true
    )
  }

  // MARK: - Sheet Interaction

  #if DEBUG
  func collapseForDebugToolbar() {
    guard let sheet = self.sheetPresentationController,
          sheet.selectedDetentIdentifier != Self.collapsedDetent
    else {
      return
    }

    sheet.animateChanges {
      sheet.selectedDetentIdentifier = Self.collapsedDetent
      self.updateSelectedDetent(for: sheet)
    }
  }
  #endif

  @IBAction private func endGuidanceButtonDidTap(_: UIButton) {
    guard self.presentedViewController == nil else { return }

    let alert = UIAlertController(
      title: String(localized: "안내를 종료할까요?"),
      message: nil,
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: String(localized: "취소"), style: .cancel))
    alert.addAction(UIAlertAction(
      title: String(localized: "안내 종료"),
      style: .destructive
    ) { [weak self] _ in
      self?.onEndGuidance?()
    })
    self.present(alert, animated: true)
  }

  private func updateSelectedDetent(for sheet: UISheetPresentationController) {
    self.isExpanded = sheet.selectedDetentIdentifier == .large
    self.updateExpandedContentVisibility()
    self.view.setNeedsLayout()
  }
}

// MARK: - UISheetPresentationControllerDelegate

extension RouteBottomSheetViewController: UISheetPresentationControllerDelegate {
  func sheetPresentationControllerDidChangeSelectedDetentIdentifier(
    _ sheetPresentationController: UISheetPresentationController
  ) {
    self.updateSelectedDetent(for: sheetPresentationController)
  }

  func presentationControllerShouldDismiss(_ presentationController: UIPresentationController)
    -> Bool {
    false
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

