import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let CHANNEL = "com.craft.cross/share_intent"
  private let MAIL_CHANNEL = "com.craft.cross/mail_intent"
  
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // 设置方法通道
    if let controller = window?.rootViewController as? FlutterViewController {
      // 分享通道
      let methodChannel = FlutterMethodChannel(name: CHANNEL, binaryMessenger: controller.binaryMessenger)
      methodChannel.setMethodCallHandler { [weak self] (call, result) in
        if call.method == "getInitialSharedContent" {
          self?.getInitialSharedContent(result: result)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      
      // 邮件通道
      let mailChannel = FlutterMethodChannel(name: MAIL_CHANNEL, binaryMessenger: controller.binaryMessenger)
      mailChannel.setMethodCallHandler { [weak self] (call, result) in
        if call.method == "getInitialMailContent" {
          self?.getInitialMailContent(result: result)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  
  // Handle share intents
  override func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
    return handleShareIntent(url: url)
  }
  
  // Handle share extension
  override func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable : Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
    super.application(application, didReceiveRemoteNotification: userInfo, fetchCompletionHandler: completionHandler)
  }
  
  private func handleShareIntent(url: URL) -> Bool {
    // 处理URL scheme分享
    if url.scheme == "cross" {
      // 可以在这里处理自定义URL scheme
      return true
    } else if url.scheme == "mailto" {
      // 处理mailto链接
      handleMailtoIntent(url: url)
      return true
    }
    return false
  }
  
  private func handleMailtoIntent(url: URL) {
    guard let controller = window?.rootViewController as? FlutterViewController else { return }
    
    let mailChannel = FlutterMethodChannel(name: MAIL_CHANNEL, binaryMessenger: controller.binaryMessenger)
    
    // 解析mailto URL
    var mailData: [String: Any] = [:]
    
    // 提取收件人 - 在iOS中，我们需要手动解析URL字符串
    let urlString = url.absoluteString
    if urlString.hasPrefix("mailto:") {
      let mailtoPart = String(urlString.dropFirst(7)) // 移除 "mailto:" 前缀
      let components = mailtoPart.components(separatedBy: "?")
      
      // 提取收件人
      if let to = components.first, !to.isEmpty {
        mailData["to"] = to
      }
      
      // 解析查询参数
      if components.count > 1 {
        let query = components[1]
        let params = query.components(separatedBy: "&")
        for param in params {
          let keyValue = param.components(separatedBy: "=")
          if keyValue.count == 2 {
            let key = keyValue[0]
            let value = keyValue[1].removingPercentEncoding ?? keyValue[1]
            switch key {
            case "subject":
              mailData["subject"] = value
            case "body":
              mailData["body"] = value
            case "cc":
              mailData["cc"] = value
            case "bcc":
              mailData["bcc"] = value
            default:
              break
            }
          }
        }
      }
    }
    
    // 发送到Flutter
    mailChannel.invokeMethod("onMailtoReceived", arguments: mailData)
  }
  
  private func getInitialSharedContent(result: @escaping FlutterResult) {
    // 检查是否有初始分享内容
    if let url = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
       let firstUrl = url.first,
       let schemes = firstUrl["CFBundleURLSchemes"] as? [String] {
      // 这里可以添加更多逻辑来检查初始分享内容
      result(nil)
    } else {
      result(nil)
    }
  }
  
  private func getInitialMailContent(result: @escaping FlutterResult) {
    // 检查是否有初始邮件内容
    // 这里可以添加更多逻辑来检查初始邮件内容
    result(nil)
  }
}
