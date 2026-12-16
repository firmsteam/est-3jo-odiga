//
//  PlaceSelectionViewController.swift
//  GLTT
//
//  Created by 추규아 on 12/15/26.
//

import UIKit

final class PlaceSelectionViewController: UIViewController {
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
      button.setAttributedTitle(
        NSAttributedString(
          string: category.displayName,
          attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue]
        ),
        for: .selected
      )
      button.accessibilityTraits = button.isSelected ? [.button, .selected] : [.button]
    }

    let isEmpty = self.visiblePlaces.isEmpty
    self.categoryScrollView.isHidden = categories.isEmpty
    self.tableView.isHidden = isEmpty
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

  func configure(with place: Place, isSelected: Bool, isRandom: Bool) {
    let hours = place.openingHours
    let hasHours = hours?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    self.selectionLabel.text = isSelected ? "◉" : "○"
    self.selectionLabel.textColor = isSelected ? self.tintColor : .secondaryLabel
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

