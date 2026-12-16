import UIKit

final class RecommendationsViewController: UIViewController {
  var draft = PlanningDraft() {
    didSet { self.onDraftChange?(self.draft) }
  }

  var onDraftChange: ((PlanningDraft) -> Void)?
}

