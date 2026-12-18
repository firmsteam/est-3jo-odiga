//
//  PlaceSelectionViewController.swift
//  GLTT
//
//  Created by 추규아 on 12/15/26.
//

import UIKit

final class PlaceSelectionViewController: UIViewController {
  private static let routeSetupSegue = "showRouteSetup"

  @IBOutlet private weak var backButton: UIButton!
  @IBOutlet private weak var titleLabel: UILabel!
  @IBOutlet private weak var progressStack: UIStackView!
  @IBOutlet private weak var introStack: UIStackView!
  @IBOutlet private weak var stepLabel: UILabel!
  @IBOutlet private weak var promptLabel: UILabel!
  @IBOutlet private weak var hintLabel: UILabel!
  @IBOutlet private weak var categoryScrollView: UIScrollView!
  @IBOutlet private weak var categoryStack: UIStackView!
  @IBOutlet private weak var tableView: UITableView!
  @IBOutlet private weak var emptyLabel: UILabel!
  @IBOutlet private weak var scrollFadeView: UIImageView!
  @IBOutlet private weak var nextButton: UIButton!

  private(set) var draft = PlanningDraft()
  var onBack: ((PlanningDraft) -> Void)?
  var onNext: (([Place], Coordinate?) -> Void)?

  private var activeCategory: PlaceCategory?
  private var randomlySelectedCategories: Set<PlaceCategory> = []

  private var categories: [PlaceCategory] {
    self.draft.selectedCategories.filter { self.draft.likedPlacesByCategory[$0]?.isEmpty == false }
  }

  private var visiblePlaces: [Place] {
    guard let activeCategory = self.activeCategory else { return [] }
    return self.draft.likedPlacesByCategory[activeCategory] ?? []
  }

  /// PLN-02에서 사용한 일정 작성 상태를 전달받는다.
  func configure(with draft: PlanningDraft) {
    self.draft = draft
    self.activeCategory = nil
    self.randomlySelectedCategories.removeAll()
    if self.isViewLoaded {
      self.prepareSelections()
      self.refresh()
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.configureAppearance()
    self.tableView.dataSource = self
    self.tableView.delegate = self
    self.tableView.rowHeight = UITableView.automaticDimension
    self.tableView.estimatedRowHeight = 86
    self.prepareSelections()
    self.refresh()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.overrideUserInterfaceStyle = ThemeStore().theme.interfaceStyle
  }

  private func configureAppearance() {
    var backStyle = UIButton.Configuration.glass()
    backStyle.image = self.backButton.configuration?.image?.withRenderingMode(.alwaysTemplate)
    backStyle.baseForegroundColor = .iconPrimary
    backStyle.cornerStyle = .capsule
    backStyle.contentInsets = .zero
    self.backButton.configuration = backStyle
    self.progressStack.arrangedSubviews.forEach { $0.layer.cornerRadius = 2 }
    self.configureHeaderTypography()
    self.categoryStack.distribution = .equalSpacing

    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.contentInset.bottom = 18
    self.scrollFadeView.image = self.scrollFadeView.image?.withRenderingMode(.alwaysTemplate)
    self.scrollFadeView.tintColor = .backgroundCanvas
    self.nextButton.applyRecommendationNextStyle()
  }

  private func configureHeaderTypography() {
    let textStyles: [(UILabel, UIFont, UIFont.TextStyle)] = [
      (self.titleLabel, .recommendationText(17), .headline),
      (self.stepLabel, .recommendationText(12, weight: "Bold"), .caption1),
      (self.promptLabel, .recommendationHeading(22), .title2),
      (self.hintLabel, .recommendationText(14), .callout),
    ]
    for (label, font, style) in textStyles {
      label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: font)
      label.adjustsFontForContentSizeCategory = true
    }
    self.titleLabel.accessibilityTraits.insert(.header)
    self.introStack.setCustomSpacing(2, after: self.promptLabel)

    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = 30
    self.promptLabel.attributedText = NSAttributedString(
      string: self.promptLabel.text ?? "",
      attributes: [.paragraphStyle: paragraph, .baselineOffset: 4]
    )

    let hint = NSMutableAttributedString(string: self.hintLabel.text ?? "")
    let emphasis = (hint.string as NSString).range(of: "랜덤으로 1곳")
    if emphasis.location != NSNotFound {
      hint.addAttribute(.foregroundColor, value: UIColor.textPrimary, range: emphasis)
    }
    self.hintLabel.attributedText = hint
  }

  private func configureChip(_ button: UIButton, for category: PlaceCategory) {
    let selected = category == self.activeCategory
    var configuration = UIButton.Configuration.plain()
    let title: String = switch category {
    case .restaurant: "식당"
    case .nature: "자연/힐링"
    default: category.displayName
    }
    configuration.title = title
    configuration.titleLineBreakMode = .byClipping
    configuration.baseForegroundColor = selected ? .textOnBrand : .textPrimary
    configuration.background.backgroundColor = selected ? .brandPrimary : .backgroundSurface
    configuration.background.strokeColor = selected ? .brandPrimary : .borderDefault
    configuration.background.strokeWidth = 1.5
    configuration.cornerStyle = .capsule
    configuration.buttonSize = .mini
    configuration.contentInsets = NSDirectionalEdgeInsets(
      top: 9.5, leading: 17.5, bottom: 9.5, trailing: 17.5
    )
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      attributes in
      var result = attributes
      result.font = UIFontMetrics(forTextStyle: .callout).scaledFont(for: .recommendationText(14))
      return result
    }
    button.configuration = configuration
    button.accessibilityTraits = selected ? [.button, .selected] : [.button]
  }

  private func prepareSelections() {
    for category in self.categories where self.draft.selectedPlacesByCategory[category] == nil {
      if let place = self.draft.likedPlacesByCategory[category]?.randomElement(),
         self.draft.selectPlace(place) {
        self.randomlySelectedCategories.insert(category)
      }
    }
    self.activeCategory = self.categories.first
  }

  private func refresh() {
    let categories = self.categories
    for (index, view) in self.categoryStack.arrangedSubviews.enumerated() {
      guard let button = view as? UIButton else { continue }
      button.isHidden = !categories.indices.contains(index)
      guard categories.indices.contains(index) else { continue }
      self.configureChip(button, for: categories[index])
    }

    let isEmpty = self.visiblePlaces.isEmpty
    self.categoryScrollView.isHidden = categories.isEmpty
    self.tableView.isHidden = isEmpty
    self.scrollFadeView.isHidden = isEmpty
    self.emptyLabel.isHidden = !isEmpty
    self.nextButton.isEnabled = self.canProceed
    self.tableView.reloadData()
  }

  private var canProceed: Bool {
    let categories = self.categories
    return !categories.isEmpty && categories.allSatisfy {
      self.draft.selectedPlacesByCategory[$0] != nil
    }
  }

  @IBAction private func categoryButtonDidTap(_ sender: UIButton) {
    let categories = self.categories
    guard let index = self.categoryStack.arrangedSubviews.firstIndex(of: sender),
          categories.indices.contains(index),
          self.activeCategory != categories[index]
    else {
      return
    }
    self.activeCategory = categories[index]
    self.refresh()
    self.tableView.setContentOffset(.zero, animated: false)
  }

  @IBAction private func backButtonDidTap(_ sender: UIButton) {
    if let onBack = self.onBack {
      onBack(self.draft)
    } else if let navigationController = self.navigationController,
              navigationController.viewControllers.first !== self {
      navigationController.popViewController(animated: true)
    } else {
      self.dismiss(animated: true)
    }
  }

  @IBAction private func nextButtonDidTap(_ sender: UIButton) {
    guard self.canProceed else { return }
    self.onNext?(self.draft.confirmedPlaces, self.draft.origin)
  }

  override func shouldPerformSegue(withIdentifier identifier: String, sender: Any?) -> Bool {
    if identifier == Self.routeSetupSegue {
      return self.canProceed && self.onNext == nil
    }
    return super.shouldPerformSegue(withIdentifier: identifier, sender: sender)
  }

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)
    guard let setup = segue.destination as? RouteSetupViewController else { return }
    setup.configure(places: self.draft.confirmedPlaces, origin: self.draft.origin)
    setup.hidesBottomBarWhenPushed = true
    setup.modalPresentationStyle = .fullScreen
  }
}

extension PlaceSelectionViewController: UITableViewDataSource, UITableViewDelegate {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.visiblePlaces.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "PlaceSelectionCell", for: indexPath)
    guard let cell = cell as? PlaceSelectionCell else { return cell }
    let place = self.visiblePlaces[indexPath.row]
    let isSelected = self.draft.selectedPlacesByCategory[place.category]?.id == place.id
    cell.configure(
      with: place,
      isSelected: isSelected,
      isRandom: isSelected && self.randomlySelectedCategories.contains(place.category)
    )
    return cell
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    let place = self.visiblePlaces[indexPath.row]
    guard self.draft.selectPlace(place) else { return }
    self.randomlySelectedCategories.remove(place.category)
    self.refresh()
  }
}

final class PlaceSelectionCell: UITableViewCell {
  @IBOutlet private weak var radioView: UIImageView!
  @IBOutlet private weak var rowStack: UIStackView!
  @IBOutlet private weak var nameLabel: UILabel!
  @IBOutlet private weak var hoursLabel: UILabel!

  private static let rowSpacing: CGFloat = 10
  private let cardView = UIView()
  private var isPlaceSelected = false

  override func awakeFromNib() {
    super.awakeFromNib()
    self.backgroundColor = .clear
    self.contentView.backgroundColor = .clear
    self.cardView.backgroundColor = .backgroundSurface
    self.cardView.layer.cornerRadius = 20
    self.backgroundView = self.cardView
    self.radioView.layer.cornerRadius = 11
    self.rowStack.isLayoutMarginsRelativeArrangement = true
    self.nameLabel.font = UIFontMetrics(forTextStyle: .headline)
      .scaledFont(for: .recommendationText(17))
    self.hoursLabel.font = UIFontMetrics(forTextStyle: .caption1)
      .scaledFont(for: .recommendationText(12, weight: "Regular"))
    self.nameLabel.adjustsFontForContentSizeCategory = true
    self.hoursLabel.adjustsFontForContentSizeCategory = true
    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: PlaceSelectionCell, _) in cell.updateBorderColors()
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    var cardFrame = self.bounds
    cardFrame.size.height = max(0, cardFrame.height - Self.rowSpacing)
    self.cardView.frame = cardFrame
  }

  func configure(with place: Place, isSelected: Bool, isRandom: Bool) {
    self.isPlaceSelected = isSelected
    let borderWidth: CGFloat = isSelected ? 2 : 1
    let inset = 16 + borderWidth
    self.cardView.layer.borderWidth = borderWidth
    self.rowStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: inset, leading: inset, bottom: inset, trailing: inset
    )
    self.radioView.image = isSelected ? UIImage(named: "PlaceSelectionRadioSelected") : nil
    self.radioView.layer.borderWidth = isSelected ? 0 : 2
    self.updateBorderColors()

    self.nameLabel.text = place.name
    self.hoursLabel.text = place.openingHours.flatMap { hours in
      let trimmed = hours.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { return nil }
      return trimmed.hasPrefix("영업") ? hours : "영업 \(hours)"
    }
    self.hoursLabel.isHidden = self.hoursLabel.text == nil
    self.isAccessibilityElement = true
    self.accessibilityLabel = [
      place.name, self.hoursLabel.text, isRandom ? "랜덤 선택" : nil,
    ].compactMap { $0 }.joined(separator: ", ")
    self.accessibilityTraits = isSelected ? [.button, .selected] : [.button]
  }

  private func updateBorderColors() {
    let borderColor: UIColor = self.isPlaceSelected ? .borderStrong : .borderSubtle
    self.cardView.layer.borderColor = borderColor.resolvedColor(with: self.traitCollection).cgColor
    self.radioView.layer.borderColor = UIColor.borderDefault
      .resolvedColor(with: self.traitCollection).cgColor
  }
}
