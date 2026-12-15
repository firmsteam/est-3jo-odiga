import UIKit

final class PlaceSelectionViewController: UIViewController {
  @IBOutlet private weak var backButton: UIButton!
  @IBOutlet private weak var categoryScrollView: UIScrollView!
  @IBOutlet private weak var categoryStackView: UIStackView!
  @IBOutlet private weak var instructionsStackView: UIStackView!
  @IBOutlet private weak var placesTableView: UITableView!
  @IBOutlet private weak var emptyLabel: UILabel!
  @IBOutlet private weak var nextButton: UIButton!

  private var draft = PlanningDraft()
  private var categories: [PlaceCategory] = []
  private var activeCategory: PlaceCategory?
  private var randomlySelectedCategories: Set<PlaceCategory> = []
  private var categoryControls: [CategoryControl] = []
  private var onDraftChange: ((PlanningDraft) -> Void)?
  private var onNext: (([Place]) -> Void)?

  private struct CategoryControl {
    let button: UIButton
    let indicator: UIView
  }

  private var visiblePlaces: [Place] {
    guard let activeCategory = self.activeCategory else { return [] }
    return self.draft.likedPlacesByCategory[activeCategory] ?? []
  }

  /// PLN-02에서 화면을 표시하기 전에 호출한다. 갱신된 draft는 호출자가 같은 일정에 보관한다.
  func configure(
    with draft: PlanningDraft,
    onDraftChange: @escaping (PlanningDraft) -> Void,
    onNext: @escaping ([Place]) -> Void
  ) {
    self.draft = draft
    self.onDraftChange = onDraftChange
    self.onNext = onNext
    self.randomlySelectedCategories.removeAll()
    if self.isViewLoaded {
      self.prepareSelection()
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.prepareSelection()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    // 기본 내비게이션 뒤로 버튼이 보이면 화면 안의 뒤로 버튼을 숨긴다.
    let navigationController = self.navigationController
    let hasNavigationBackButton = (navigationController?.viewControllers.count ?? 0) > 1
      && navigationController?.isNavigationBarHidden == false
      && !self.navigationItem.hidesBackButton
    self.backButton.isHidden = hasNavigationBackButton
  }

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    // 앱 창의 테마를 상속하고, 독립 실행 창에서는 저장한 테마를 적용한다.
    let windowStyle = self.view.window?.overrideUserInterfaceStyle ?? .unspecified
    self.view.overrideUserInterfaceStyle = windowStyle == .unspecified
      ? ThemeStore().theme.interfaceStyle : .unspecified
  }

  private func prepareSelection() {
    self.categories = self.draft.selectedCategories.filter {
      self.draft.likedPlacesByCategory[$0]?.isEmpty == false
    }
    if self.activeCategory.map(self.categories.contains) != true {
      self.activeCategory = self.categories.first
    }

    var needsDraftUpdate = false
    for category in self.categories where self.draft.selectedPlacesByCategory[category] == nil {
      guard let place = self.draft.likedPlacesByCategory[category]?.randomElement(),
            self.draft.selectPlace(place)
      else {
        continue
      }
      self.randomlySelectedCategories.insert(category)
      needsDraftUpdate = true
    }

    self.configureCategoryToolbar()
    self.updateVisibleContent()
    if needsDraftUpdate {
      self.onDraftChange?(self.draft)
    }
  }

  private func configureCategoryToolbar() {
    for view in self.categoryStackView.arrangedSubviews {
      self.categoryStackView.removeArrangedSubview(view)
      view.removeFromSuperview()
    }
    self.categoryControls = self.categories.map { category in
      var configuration = UIButton.Configuration.plain()
      configuration.title = category.displayName
      configuration.contentInsets = NSDirectionalEdgeInsets(
        top: 10,
        leading: 12,
        bottom: 10,
        trailing: 12
      )

      let button = UIButton(configuration: configuration)
      button.titleLabel?.adjustsFontForContentSizeCategory = true
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
      button.addAction(UIAction { [weak self] _ in
        self?.activate(category)
      }, for: .touchUpInside)

      let indicator = UIView()
      indicator.backgroundColor = self.view.tintColor
      indicator.heightAnchor.constraint(equalToConstant: 2).isActive = true

      let item = UIStackView(arrangedSubviews: [button, indicator])
      item.axis = .vertical
      self.categoryStackView.addArrangedSubview(item)
      return CategoryControl(button: button, indicator: indicator)
    }
  }

  private func activate(_ category: PlaceCategory) {
    guard self.activeCategory != category else { return }
    self.activeCategory = category
    self.updateVisibleContent()
    self.placesTableView.setContentOffset(.zero, animated: false)
  }

  private func updateVisibleContent() {
    for (category, control) in zip(self.categories, self.categoryControls) {
      let isActive = category == self.activeCategory
      control.indicator.alpha = isActive ? 1 : 0
      if isActive {
        control.button.accessibilityTraits.insert(.selected)
      } else {
        control.button.accessibilityTraits.remove(.selected)
      }
    }

    let isEmpty = self.categories.isEmpty
    self.categoryScrollView.isHidden = isEmpty
    self.instructionsStackView.isHidden = isEmpty
    self.placesTableView.isHidden = isEmpty
    self.emptyLabel.isHidden = !isEmpty
    self.nextButton.isEnabled = !isEmpty && self.onNext != nil
      && self.draft.confirmedPlaces.count == self.categories.count
    self.placesTableView.reloadData()
  }

  @IBAction private func backButtonDidTap(_ sender: UIButton) {
    if let navigationController = self.navigationController,
       navigationController.viewControllers.count > 1 {
      navigationController.popViewController(animated: true)
    } else {
      self.dismiss(animated: true)
    }
  }

  @IBAction private func nextButtonDidTap(_ sender: UIButton) {
    guard sender.isEnabled else { return }
    self.onNext?(self.draft.confirmedPlaces)
  }
}

// MARK: - UITableViewDataSource, UITableViewDelegate

extension PlaceSelectionViewController: UITableViewDataSource, UITableViewDelegate {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.visiblePlaces.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(
      withIdentifier: PlaceSelectionCell.reuseIdentifier,
      for: indexPath
    )
    guard let placeCell = cell as? PlaceSelectionCell else { return cell }

    let place = self.visiblePlaces[indexPath.row]
    let isSelected = self.draft.selectedPlacesByCategory[place.category]?.id == place.id
    placeCell.configure(
      with: place,
      isSelected: isSelected,
      isRandomSelection: isSelected && self.randomlySelectedCategories.contains(place.category)
    )
    return placeCell
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    let place = self.visiblePlaces[indexPath.row]
    guard self.draft.selectPlace(place) else { return }
    self.randomlySelectedCategories.remove(place.category)
    self.updateVisibleContent()
    self.onDraftChange?(self.draft)
  }
}

final class PlaceSelectionCell: UITableViewCell {
  static let reuseIdentifier = "PlaceSelectionCell"

  @IBOutlet private weak var nameLabel: UILabel!
  @IBOutlet private weak var hoursLabel: UILabel!
  @IBOutlet private weak var randomSelectionLabel: UILabel!

  func configure(with place: Place, isSelected: Bool, isRandomSelection: Bool) {
    self.nameLabel.text = place.name
    self.hoursLabel.text = place.openingHours
    self.hoursLabel.isHidden = place.openingHours?.isEmpty != false
    self.randomSelectionLabel.isHidden = !isRandomSelection
    self.accessoryType = isSelected ? .checkmark : .none
    if isSelected {
      self.accessibilityTraits.insert(.selected)
    } else {
      self.accessibilityTraits.remove(.selected)
    }
  }
}

