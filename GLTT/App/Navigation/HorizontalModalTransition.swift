import UIKit

final class HorizontalModalTransition: NSObject {}

extension HorizontalModalTransition: UIViewControllerTransitioningDelegate {
  func animationController(
    forPresented presented: UIViewController,
    presenting: UIViewController,
    source: UIViewController
  ) -> (any UIViewControllerAnimatedTransitioning)? {
    HorizontalModalAnimator(isPresenting: true)
  }

  func animationController(
    forDismissed dismissed: UIViewController
  ) -> (any UIViewControllerAnimatedTransitioning)? {
    HorizontalModalAnimator(isPresenting: false)
  }

  func presentationController(
    forPresented presented: UIViewController,
    presenting: UIViewController?,
    source: UIViewController
  ) -> UIPresentationController? {
    FullScreenPresentationController(presentedViewController: presented, presenting: presenting)
  }
}

private final class FullScreenPresentationController: UIPresentationController {
  override var shouldPresentInFullscreen: Bool { true }
  override var shouldRemovePresentersView: Bool { true }
}

private final class HorizontalModalAnimator: NSObject {
  private let isPresenting: Bool

  init(isPresenting: Bool) {
    self.isPresenting = isPresenting
    super.init()
  }
}

extension HorizontalModalAnimator: UIViewControllerAnimatedTransitioning {
  func transitionDuration(
    using context: (any UIViewControllerContextTransitioning)?
  ) -> TimeInterval {
    UIAccessibility.isReduceMotionEnabled ? 0 : 0.3
  }

  func animateTransition(using context: any UIViewControllerContextTransitioning) {
    let container = context.containerView
    let key: UITransitionContextViewKey = self.isPresenting ? .to : .from
    guard let movingView = context.view(forKey: key) else {
      context.completeTransition(false)
      return
    }
    let distance = container.bounds.width
    let destinationView = context.view(forKey: .to)
    let destinationTransform = destinationView?.transform ?? .identity

    if let destination = context.viewController(forKey: .to),
       let destinationView {
      destinationView.frame = context.finalFrame(for: destination)
      if self.isPresenting {
        container.addSubview(destinationView)
      } else {
        container.insertSubview(destinationView, at: 0)
        destinationView.transform = destinationTransform.translatedBy(x: -distance / 3, y: 0)
      }
    }
    if self.isPresenting {
      movingView.transform = CGAffineTransform(translationX: distance, y: 0)
    }

    UIView.animate(
      withDuration: self.transitionDuration(using: context),
      delay: 0,
      options: .curveEaseInOut
    ) {
      movingView.transform = self.isPresenting
        ? .identity : CGAffineTransform(translationX: distance, y: 0)
      if !self.isPresenting {
        destinationView?.transform = destinationTransform
      }
    } completion: { _ in
      let completed = !context.transitionWasCancelled
      if self.isPresenting && !completed {
        movingView.removeFromSuperview()
      }
      context.completeTransition(completed)
      movingView.transform = .identity
    }
  }
}
