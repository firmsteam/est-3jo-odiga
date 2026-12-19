#if DEBUG
import UIKit

final class DebugRoutePlaybackControls: UIToolbar {
  static let mapControlSpacing: CGFloat = 4
  static let height: CGFloat = 44
  static let preferredWidth: CGFloat = 300

  let stopItem = UIBarButtonItem(image: UIImage(systemName: "stop.fill"))
  let playPauseItem = UIBarButtonItem(image: UIImage(systemName: "play.fill"))
  let speedItem = UIBarButtonItem(image: UIImage(systemName: "forward.fill"), menu: nil)
  let nextItem = UIBarButtonItem(image: UIImage(systemName: "forward.end.fill"))
  let restartItem = UIBarButtonItem(image: UIImage(systemName: "arrow.counterclockwise"))

  init() {
    super.init(frame: .zero)

    self.translatesAutoresizingMaskIntoConstraints = false
    self.isHidden = true

    self.stopItem.accessibilityLabel = "종료"
    self.playPauseItem.accessibilityLabel = "경로 테스트"
    self.speedItem.accessibilityLabel = "배속"
    self.nextItem.accessibilityLabel = "다음 구간"
    self.restartItem.accessibilityLabel = "다시 시작"

    self.items = [
      self.stopItem, self.playPauseItem, self.speedItem, self.nextItem, self.restartItem,
    ]
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func updatePlayback(isPlaying: Bool, canPlay: Bool) {
    let item = self.playPauseItem
    item.isEnabled = isPlaying || canPlay

    let label = isPlaying ? "일시정지" : "경로 테스트"
    guard item.accessibilityLabel != label else { return }
    item.image = UIImage(systemName: isPlaying ? "pause.fill" : "play.fill")
    item.accessibilityLabel = label
  }

  func updateSpeed(_ selectedSpeed: Int, onSelect: @escaping (Int) -> Void) {
    self.speedItem.accessibilityValue = "\(selectedSpeed)x"
    self.speedItem.menu = UIMenu(children: [1, 2, 5, 10, 30].map { speed in
      UIAction(title: "\(speed)x", state: speed == selectedSpeed ? .on : .off) { _ in
        onSelect(speed)
      }
    })
  }
}
#endif

