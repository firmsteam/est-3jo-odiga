import MapKit
import UIKit

final class RouteStopAnnotationView: MKAnnotationView {
  static let reuseIdentifier = "RouteStopAnnotation"

  private enum Metric {
    static let diameter: CGFloat = 34
    static let touchSize: CGFloat = 44
    static let borderWidth: CGFloat = 3
  }

  private let pinBody = UIView()
  private let numberLabel = UILabel()

  override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
    super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
    self.setUpPin()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    self.setUpPin()
  }

  func configure(number: Int, title: String?, fillColor: UIColor) {
    self.pinBody.backgroundColor = fillColor
    self.numberLabel.text = String(number)
    self.accessibilityLabel = ["\(number)번째 방문지", title].compactMap { $0 }
      .joined(separator: ", ")
  }

  private func setUpPin() {
    self.frame.size = CGSize(width: Metric.touchSize, height: Metric.touchSize)
    self.clipsToBounds = false
    self.canShowCallout = true
    self.displayPriority = .required
    self.collisionMode = .circle
    self.isAccessibilityElement = true

    let inset = (Metric.touchSize - Metric.diameter) / 2
    self.pinBody.frame = self.bounds.insetBy(dx: inset, dy: inset)
    self.pinBody.isUserInteractionEnabled = false

    let layer = self.pinBody.layer
    layer.cornerRadius = Metric.diameter / 2
    layer.borderWidth = Metric.borderWidth
    layer.shadowColor = UIColor(red: 31 / 255, green: 26 / 255, blue: 26 / 255, alpha: 1).cgColor
    layer.shadowOpacity = 0.16
    layer.shadowOffset = CGSize(width: 0, height: 4)
    layer.shadowRadius = 5
    layer.shadowPath = UIBezierPath(ovalIn: self.pinBody.bounds).cgPath
    self.updateBorderColor()
    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (pin: RouteStopAnnotationView, _) in
      pin.updateBorderColor()
    }

    self.numberLabel.frame = self.pinBody.bounds.insetBy(dx: Metric.borderWidth, dy: 0)
    self.numberLabel.font = UIFont(name: "AppleSDGothicNeo-ExtraBold", size: 15)
      ?? .systemFont(ofSize: 15, weight: .heavy)
    self.numberLabel.textAlignment = .center
    self.numberLabel.textColor = UIColor(named: "textOnBrand") ?? .white
    self.numberLabel.adjustsFontSizeToFitWidth = true
    self.numberLabel.minimumScaleFactor = 0.75
    self.numberLabel.isAccessibilityElement = false

    self.pinBody.addSubview(self.numberLabel)
    self.addSubview(self.pinBody)
  }

  private func updateBorderColor() {
    let color = UIColor(named: "backgroundSurface") ?? .white
    self.pinBody.layer.borderColor = color.resolvedColor(with: self.traitCollection).cgColor
  }
}

