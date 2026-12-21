import UIKit

final class RouteETACardView: UIView {

  @IBOutlet private weak var headingLabel: UILabel!
  @IBOutlet private weak var destinationMarker: UIView!
  @IBOutlet private weak var destinationNumberLabel: UILabel!
  @IBOutlet private weak var destinationLabel: UILabel!
  @IBOutlet private weak var timeBox: UIView!
  @IBOutlet private weak var arrivalLabel: UILabel!
  @IBOutlet private weak var durationLabel: UILabel!
  @IBOutlet private weak var statusLabel: UILabel!
  @IBOutlet private weak var statusRow: UIStackView!
  @IBOutlet private weak var loadingIndicator: UIActivityIndicatorView!
  @IBOutlet private var timeCaptions: [UILabel]!

  #if DEBUG
  var onDebugToolbarToggle: (() -> Void)?
  #endif

  private static let arrivalTimeFormat: Date.VerbatimFormatStyle = {
    let hour = Date.FormatStyle.Symbol.VerbatimHour.twoDigits(
      clock: .twentyFourHour,
      hourCycle: .zeroBased
    )
    return .verbatim(
      "\(hour: hour):\(minute: .twoDigits)",
      timeZone: .autoupdatingCurrent,
      calendar: .autoupdatingCurrent
    )
  }()

  override func awakeFromNib() {
    super.awakeFromNib()
    self.layer.borderWidth = 1
    self.updateBorderColor()
    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (card: RouteETACardView, _) in
      card.updateBorderColor()
    }

    self.scale(self.headingLabel, for: .body)
    self.scale(self.destinationLabel, for: .title2)
    self.scale(self.arrivalLabel, for: .title1)
    self.scale(self.durationLabel, for: .title1)
    self.statusLabel.adjustsFontForContentSizeCategory = true
    self.loadingIndicator.isAccessibilityElement = false

    self.headingLabel.accessibilityTraits.insert(.header)
    #if DEBUG
    let toggleGesture = UITapGestureRecognizer(
      target: self,
      action: #selector(self.debugToolbarHeadingDidTap)
    )
    toggleGesture.numberOfTapsRequired = 5
    self.headingLabel.isUserInteractionEnabled = true
    self.headingLabel.addGestureRecognizer(toggleGesture)
    #endif
    self.destinationMarker.accessibilityElementsHidden = true
    for caption in self.timeCaptions {
      self.scale(caption, for: .callout)
      caption.isAccessibilityElement = false
    }
  }

  func render(
    destination: String?,
    stopNumber: Int?,
    arrivalDate: Date?,
    duration: String?,
    statusMessage: String?,
    isLoading: Bool,
    isComplete: Bool
  ) {
    self.headingLabel.text = isComplete ? "안내 완료" : "다음 장소"
    #if DEBUG
    self.headingLabel.isUserInteractionEnabled = !isComplete
    #endif
    self.destinationMarker.isHidden = destination == nil
    self.destinationNumberLabel.text = stopNumber.map { String($0) }
    let emptyDestination = isComplete ? "모든 장소에 도착했어요." : "경로 정보 없음"
    self.destinationLabel.text = destination ?? emptyDestination
    if let stopNumber, let destination {
      self.destinationLabel.accessibilityLabel = "\(stopNumber)번째 방문지, \(destination)"
    } else {
      self.destinationLabel.accessibilityLabel = nil
    }
    self.timeBox.isHidden = isComplete

    let arrival = arrivalDate?.formatted(Self.arrivalTimeFormat)
    self.arrivalLabel.text = arrival ?? "—"
    self.arrivalLabel.accessibilityLabel = "도착 예정 시각, \(arrival ?? "정보 없음")"
    self.durationLabel.text = duration ?? "—"
    self.durationLabel.accessibilityLabel = "예상 소요 시간, \(duration ?? "정보 없음")"
    let message = statusMessage ?? (isLoading ? "경로를 찾는 중입니다." : nil)
    self.statusLabel.text = message
    self.statusRow.isHidden = message == nil
    if isLoading {
      self.loadingIndicator.startAnimating()
    } else {
      self.loadingIndicator.stopAnimating()
    }
  }

  #if DEBUG
  @objc private func debugToolbarHeadingDidTap() {
    self.onDebugToolbarToggle?()
  }
  #endif

  private func updateBorderColor() {
    self.layer.borderColor = UIColor(named: "brandTint")?
      .resolvedColor(with: self.traitCollection).cgColor
  }

  private func scale(_ label: UILabel, for style: UIFont.TextStyle) {
    label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: label.font)
    label.adjustsFontForContentSizeCategory = true
  }
}

