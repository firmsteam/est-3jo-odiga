import UIKit

final class RecommendationsViewController: UIViewController {
  private(set) var planningDraft = PlanningDraft()

  func configure(draft: PlanningDraft) {
    self.planningDraft = draft
  }

  override func viewDidLoad() {
    super.viewDidLoad()
  }
}
