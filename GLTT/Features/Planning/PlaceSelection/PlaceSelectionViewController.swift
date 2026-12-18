//
//  PlaceSelectionViewController.swift
//  GLTT
//
//  Created by 추규아 on 12/15/26.
//

import UIKit

private enum PlaceSelectionColors {
  static let background = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0.071, green: 0.071, blue: 0.078, alpha: 1)
      : UIColor(red: 1, green: 0.976, blue: 0.949, alpha: 1)
  }
  static let surface = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0.145, green: 0.145, blue: 0.161, alpha: 1)
      : .secondarySystemBackground
  }
  static let accent = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 1, green: 0.596, blue: 0.220, alpha: 1)
      : UIColor(red: 1, green: 0.51, blue: 0.10, alpha: 1)
  }
  static let accentText = UIColor { traits in
    traits.userInterfaceStyle == .dark ? .black : .white
  }
  static let border = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0.32, green: 0.32, blue: 0.35, alpha: 1)
      : .systemGray3
  }
}

final class PlaceSelectionViewController: UIViewController {
  private static let routeSetupSegue = "showRouteSetup"

  @IBOutlet private weak var backButton: UIButton!
  @IBOutlet private weak var progressStack: UIStackView!
  @IBOutlet private weak var categoryScrollView: UIScrollView!
  @IBOutlet private weak var categoryStack: UIStackView!
  @IBOutlet private weak var tableView: UITableView!
  @IBOutlet private weak var emptyLabel: UILabel!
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
    self.tableView.estimatedRowHeight = 76
    self.prepareSelections()
    self.refresh()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.overrideUserInterfaceStyle = ThemeStore().theme.interfaceStyle
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    self.backButton.layer.borderColor = UIColor.systemGray4
      .resolvedColor(with: self.traitCollection).cgColor
    for case let button as UIButton in self.categoryStack.arrangedSubviews {
      button.layer.borderColor = PlaceSelectionColors.border
        .resolvedColor(with: self.traitCollection).cgColor
    }
  }

  private func configureAppearance() {
    self.view.backgroundColor = PlaceSelectionColors.background
    let orange = PlaceSelectionColors.accent
    self.backButton.setTitle(nil, for: .normal)
    self.backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
    self.backButton.tintColor = .label
    self.backButton.backgroundColor = PlaceSelectionColors.surface
    self.backButton.layer.cornerRadius = 22
    self.backButton.layer.borderWidth = 0.5
    self.backButton.layer.borderColor = UIColor.systemGray4.cgColor
    for (index, bar) in self.progressStack.arrangedSubviews.enumerated() {
      bar.backgroundColor = index < 3 ? orange : .systemGray5
      bar.layer.cornerRadius = 2
    }
    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.nextButton.backgroundColor = orange
    self.nextButton.layer.cornerRadius = 26
    self.nextButton.setTitleColor(PlaceSelectionColors.accentText, for: .normal)
    self.nextButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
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
      let category = categories[index]
      button.isSelected = category == self.activeCategory
      button.setTitle(category.displayName, for: .normal)
      button.setTitleColor(button.isSelected ? PlaceSelectionColors.accentText : .label, for: .normal)
      button.backgroundColor = button.isSelected
        ? PlaceSelectionColors.accent
        : PlaceSelectionColors.surface
      button.layer.cornerRadius = 22
      button.layer.borderWidth = button.isSelected ? 0 : 1
      button.layer.borderColor = PlaceSelectionColors.border.resolvedColor(with: self.traitCollection).cgColor
      button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
      button.accessibilityTraits = button.isSelected ? [.button, .selected] : [.button]
    }

    let isEmpty = self.visiblePlaces.isEmpty
    self.categoryScrollView.isHidden = categories.isEmpty
    self.tableView.isHidden = isEmpty
    self.emptyLabel.isHidden = !isEmpty
    self.nextButton.isEnabled = self.canProceed
    self.nextButton.alpha = self.canProceed ? 1 : 0.45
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
  @IBOutlet private weak var selectionLabel: UILabel!
  @IBOutlet private weak var nameLabel: UILabel!
  @IBOutlet private weak var hoursLabel: UILabel!
  @IBOutlet private weak var randomLabel: UILabel!

  private let cardView = UIView()
  private var isPlaceSelected = false

  override func awakeFromNib() {
    super.awakeFromNib()
    self.backgroundColor = .clear
    self.contentView.backgroundColor = .clear
    self.cardView.layer.cornerRadius = 20
    self.backgroundView = self.cardView
    self.nameLabel.font = .systemFont(ofSize: 17, weight: .semibold)
    self.hoursLabel.font = .systemFont(ofSize: 12)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    self.backgroundView?.frame = self.bounds.insetBy(dx: 0, dy: 5)
    let borderColor: UIColor = self.isPlaceSelected ? .label : .systemGray4
    self.cardView.layer.borderColor = borderColor.resolvedColor(with: self.traitCollection).cgColor
  }

  func configure(with place: Place, isSelected: Bool, isRandom: Bool) {
    self.isPlaceSelected = isSelected
    self.cardView.backgroundColor = PlaceSelectionColors.surface
    self.cardView.layer.borderWidth = isSelected ? 2 : 0.5
    let borderColor: UIColor = isSelected ? .label : .systemGray4
    self.cardView.layer.borderColor = borderColor.resolvedColor(with: self.traitCollection).cgColor
    let hours = place.openingHours
    let hasHours = hours?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    self.selectionLabel.text = isSelected ? "◉" : "○"
    self.selectionLabel.textColor = isSelected ? .label : .systemGray3
    self.nameLabel.text = place.name
    self.hoursLabel.text = hasHours ? hours : nil
    self.hoursLabel.isHidden = !hasHours
    self.randomLabel.isHidden = !isRandom
    self.isAccessibilityElement = true
    self.accessibilityLabel = [
      place.name, self.hoursLabel.text, isRandom ? self.randomLabel.text : nil,
    ].compactMap { $0 }.joined(separator: ", ")
    self.accessibilityTraits = isSelected ? [.button, .selected] : [.button]
  }
}
