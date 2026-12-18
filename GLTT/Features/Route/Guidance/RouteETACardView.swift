import UIKit

final class RouteETACardView: UIView {

  @IBOutlet private weak var headingLabel: UILabel!
  @IBOutlet private weak var destinationMarker: UIView!
  @IBOutlet private weak var destinationLabel: UILabel!
  @IBOutlet private weak var arrivalLabel: UILabel!
  @IBOutlet private weak var durationLabel: UILabel!
  @IBOutlet private weak var statusLabel: UILabel!
  @IBOutlet private var timeCaptions: [UILabel]!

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

    self.headingLabel.accessibilityTraits.insert(.header)
    self.destinationMarker.accessibilityElementsHidden = true
    for caption in self.timeCaptions {
      self.scale(caption, for: .callout)
      caption.isAccessibilityElement = false
    }
  }

  func render(
    destination: String?,
    arrivalDate: Date?,
    duration: String?,
    statusMessage: String?
  ) {
    self.destinationMarker.isHidden = destination == nil
    self.destinationLabel.text = destination ?? "경로 정보 없음"
    self.destinationLabel.accessibilityLabel = destination.map { "첫 번째 방문지, \($0)" }

    let arrival = arrivalDate?.formatted(Self.arrivalTimeFormat)
    self.arrivalLabel.text = arrival ?? "—"
    self.arrivalLabel.accessibilityLabel = "도착 예정 시각, \(arrival ?? "정보 없음")"
    self.durationLabel.text = duration ?? "—"
    self.durationLabel.accessibilityLabel = "예상 소요 시간, \(duration ?? "정보 없음")"
    self.statusLabel.text = statusMessage
    self.statusLabel.isHidden = statusMessage == nil
  }

  private func updateBorderColor() {
    self.layer.borderColor = UIColor(named: "brandTint")?
      .resolvedColor(with: self.traitCollection).cgColor
  }

  private func scale(_ label: UILabel, for style: UIFont.TextStyle) {
    label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: label.font)
    label.adjustsFontForContentSizeCategory = true
  }
}

