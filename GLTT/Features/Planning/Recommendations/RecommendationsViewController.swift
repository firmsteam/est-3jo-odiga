import UIKit

final class RecommendationsViewController: UIViewController {

  // MARK: - IBOutlets

  @IBOutlet private weak var progressStackView: UIStackView!
  @IBOutlet private weak var stepLabel: UILabel!
  @IBOutlet private weak var instructionLabel: UILabel!
  @IBOutlet private weak var categoryScrollView: UIScrollView!
  @IBOutlet private weak var categoryStackView: UIStackView!
  @IBOutlet private weak var cardContainerView: UIView!
  @IBOutlet private weak var likeCountLabel: UILabel!
  @IBOutlet private weak var swipeGuideLabel: UILabel!
  @IBOutlet private weak var cardContentView: UIView!
  @IBOutlet private weak var placeCardView: UIView!
  @IBOutlet private weak var placeImageView: UIImageView!
  @IBOutlet private weak var placeNameLabel: UILabel!
  @IBOutlet private weak var businessHoursLabel: UILabel!
  @IBOutlet private weak var buttonStackView: UIStackView!
  @IBOutlet private weak var passButton: UIButton!
  @IBOutlet private weak var likeButton: UIButton!
  @IBOutlet private weak var businessHoursTitleLabel: UILabel!
  @IBOutlet private weak var nextButton: UIButton!

  // MARK: - Planning State

  var draft = PlanningDraft() {
    didSet { self.onDraftChange?(self.draft) }
  }

  var onDraftChange: ((PlanningDraft) -> Void)?
}
