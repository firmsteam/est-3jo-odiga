import CoreData
import UIKit

@main
final class AppDelegate: UIResponder {

  private var recentRouteStoreTask: Task<CoreDataRecentRouteStore, Error>?

  // MARK: - Recent route storage

  func loadRecentRouteStore() async throws -> any RecentRouteStore {
    if let task = self.recentRouteStoreTask {
      return try await task.value
    }

    let task = Task {
      let container = NSPersistentContainer(name: "GLTT")
      let description = container.persistentStoreDescriptions.first
      description?.shouldAddStoreAsynchronously = true
      description?.shouldMigrateStoreAutomatically = true
      description?.shouldInferMappingModelAutomatically = true

      let _: Void = try await withCheckedThrowingContinuation { continuation in
        container.loadPersistentStores { _, error in
          if let error {
            continuation.resume(throwing: error)
          } else {
            continuation.resume()
          }
        }
      }
      return CoreDataRecentRouteStore(container: container)
    }
    self.recentRouteStoreTask = task

    do {
      return try await task.value
    } catch {
      self.recentRouteStoreTask = nil
      throw error
    }
  }
}

// MARK: - UIApplicationDelegate

extension AppDelegate: UIApplicationDelegate {
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Override point for customization after application launch.
    return true
  }

  // MARK: UISceneSession Lifecycle

  func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    // Called when a new scene session is being created.
    // Use this method to select a configuration to create the new scene with.
    return UISceneConfiguration(
      name: "Default Configuration",
      sessionRole: connectingSceneSession.role
    )
  }

  func application(
    _ application: UIApplication,
    didDiscardSceneSessions sceneSessions: Set<UISceneSession>
  ) {
    // Called when the user discards a scene session.
    // If any sessions were discarded while the application was not running, this will be called
    // shortly after application:didFinishLaunchingWithOptions.
    // Use this method to release any resources that were specific to the discarded scenes, as they
    // will not return.
  }
}

