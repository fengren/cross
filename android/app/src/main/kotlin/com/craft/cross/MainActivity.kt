package com.craft.cross

import android.content.Intent
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import android.content.ContentResolver
import android.net.Uri
import java.util.UUID
import android.content.pm.PackageManager

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "MainActivity"
        private const val CHANNEL = "com.craft.cross/share_intent"
        private const val MAIL_CHANNEL = "com.craft.cross/mail_intent"
    }
    
    private lateinit var methodChannel: MethodChannel
    private lateinit var mailChannel: MethodChannel
    private var pendingIntent: Intent? = null
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        mailChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MAIL_CHANNEL)
        Log.d(TAG, "MethodChannels configured")
        
        // 设置分享方法调用处理器
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedContent" -> {
                    Log.d(TAG, "Flutter requested initial shared content")
                    if (pendingIntent != null) {
                        handleIntent(pendingIntent)
                        pendingIntent = null
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        
        // 设置邮件方法调用处理器
        mailChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialMailContent" -> {
                    Log.d(TAG, "Flutter requested initial mail content")
                    if (pendingIntent != null) {
                        handleMailIntent(pendingIntent)
                        pendingIntent = null
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.d(TAG, "MainActivity onCreate called")
        pendingIntent = intent
        Log.d(TAG, "Stored pending intent: ${intent.action}")
    }
    
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        Log.d(TAG, "MainActivity onNewIntent called")
        setIntent(intent)
        // 直接处理新的Intent
        if (isMailIntent(intent)) {
            handleMailIntent(intent)
        } else {
            handleIntent(intent)
        }
    }
    
    private fun handleIntent(intent: Intent?) {
        if (intent == null) {
            Log.d(TAG, "Intent is null")
            return
        }
        
        Log.d(TAG, "=== HANDLING INTENT ===")
        Log.d(TAG, "Action: ${intent.action}")
        Log.d(TAG, "Type: ${intent.type}")
        Log.d(TAG, "Data: ${intent.data}")
        Log.d(TAG, "Extras: ${intent.extras?.keySet()}")
        
        val shareData = mutableMapOf<String, Any?>()
        
        // 获取调用应用的包名
        val callingPackage = getCallingPackage(intent)
        shareData["sourceApp"] = callingPackage
        Log.d(TAG, "Calling package: $callingPackage")
        
        when (intent.action) {
            Intent.ACTION_SEND -> {
                Log.d(TAG, "Received ACTION_SEND intent")
                
                // 提取文本内容
                val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
                if (sharedText != null) {
                    shareData["text"] = sharedText
                    Log.d(TAG, "Extracted text: $sharedText")
                }
                
                // 提取单个文件/图片
                val streamUri = intent.getParcelableExtra<android.net.Uri>(Intent.EXTRA_STREAM)
                if (streamUri != null) {
                    val processedPath = processFileUri(streamUri)
                    if (processedPath != null) {
                        shareData["files"] = listOf(processedPath)
                        Log.d(TAG, "Extracted and processed single file: $processedPath")
                    } else {
                        Log.w(TAG, "Failed to process file URI: $streamUri")
                    }
                }
                
                shareData["type"] = intent.type ?: "unknown"
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                Log.d(TAG, "Received ACTION_SEND_MULTIPLE intent")
                
                // 提取文本内容
                val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
                if (sharedText != null) {
                    shareData["text"] = sharedText
                    Log.d(TAG, "Extracted text: $sharedText")
                }
                
                // 提取多个文件
                val streamUris = intent.getParcelableArrayListExtra<android.net.Uri>(Intent.EXTRA_STREAM)
                if (streamUris != null && streamUris.isNotEmpty()) {
                    val processedPaths = mutableListOf<String>()
                    for (uri in streamUris) {
                        val processedPath = processFileUri(uri)
                        if (processedPath != null) {
                            processedPaths.add(processedPath)
                        } else {
                            Log.w(TAG, "Failed to process file URI: $uri")
                        }
                    }
                    if (processedPaths.isNotEmpty()) {
                        shareData["files"] = processedPaths
                        Log.d(TAG, "Extracted and processed multiple files: $processedPaths")
                    }
                }
                
                shareData["type"] = intent.type ?: "unknown"
            }
            else -> {
                Log.d(TAG, "Unhandled intent action: ${intent.action}")
                return
            }
        }
        
        // 发送数据到Flutter层
        if (shareData.isNotEmpty()) {
            Log.d(TAG, "=== SENDING SHARE DATA TO FLUTTER ===")
            Log.d(TAG, "Share data: $shareData")
            if (::methodChannel.isInitialized) {
                methodChannel.invokeMethod("onShareReceived", shareData)
                Log.d(TAG, "Share data sent to Flutter successfully")
            } else {
                Log.w(TAG, "MethodChannel not initialized yet")
            }
        } else {
            Log.d(TAG, "No share data to send")
        }
     }
     
     /**
      * 获取调用应用的包名
      */
     private fun getCallingPackage(intent: Intent): String {
         return try {
             // 尝试从Intent获取调用包名
             val callingPackage = callingActivity?.packageName
             if (!callingPackage.isNullOrEmpty()) {
                 Log.d(TAG, "Got calling package from callingActivity: $callingPackage")
                 return callingPackage
             }
             
             // 尝试从Intent的extras获取
             val packageName = intent.getStringExtra("android.intent.extra.REFERRER_NAME")
             if (!packageName.isNullOrEmpty()) {
                 Log.d(TAG, "Got package from REFERRER_NAME: $packageName")
                 return packageName.removePrefix("android-app://")
             }
             
             // 尝试从Intent的component获取
             val component = intent.component
             if (component != null) {
                 Log.d(TAG, "Got package from component: ${component.packageName}")
                 return component.packageName
             }
             
             Log.d(TAG, "Could not determine calling package, using unknown")
             "unknown"
         } catch (e: Exception) {
             Log.w(TAG, "Error getting calling package: ${e.message}")
             "unknown"
         }
     }
     
     /**
      * 处理文件URI，将content://协议的文件复制到应用可访问的位置
      */
     private fun processFileUri(uri: Uri): String? {
         return try {
             when (uri.scheme) {
                 "content" -> {
                     Log.d(TAG, "Processing content URI: $uri")
                     copyContentUriToInternalStorage(uri)
                 }
                 "file" -> {
                     Log.d(TAG, "Processing file URI: $uri")
                     uri.path
                 }
                 else -> {
                     Log.w(TAG, "Unsupported URI scheme: ${uri.scheme}")
                     null
                 }
             }
         } catch (e: Exception) {
             Log.e(TAG, "Failed to process URI: $uri", e)
             null
         }
     }
     
     /**
      * 将content://协议的文件复制到内部存储
      */
     private fun copyContentUriToInternalStorage(uri: Uri): String? {
         return try {
             val inputStream: InputStream? = contentResolver.openInputStream(uri)
             if (inputStream == null) {
                 Log.e(TAG, "Failed to open input stream for URI: $uri")
                 return null
             }
             
             // 生成唯一文件名
             val fileName = "shared_${UUID.randomUUID()}"
             val extension = getFileExtensionFromUri(uri)
             val fullFileName = if (extension.isNotEmpty()) "$fileName.$extension" else fileName
             
             // 创建内部存储文件
             val internalDir = File(filesDir, "shared_files")
             if (!internalDir.exists()) {
                 internalDir.mkdirs()
             }
             
             val internalFile = File(internalDir, fullFileName)
             val outputStream = FileOutputStream(internalFile)
             
             // 复制文件
             inputStream.use { input ->
                 outputStream.use { output ->
                     input.copyTo(output)
                 }
             }
             
             Log.d(TAG, "Successfully copied file to: ${internalFile.absolutePath}")
             internalFile.absolutePath
             
         } catch (e: Exception) {
             Log.e(TAG, "Failed to copy content URI to internal storage: $uri", e)
             null
         }
     }
     
     /**
      * 从URI获取文件扩展名
      */
     private fun getFileExtensionFromUri(uri: Uri): String {
         return try {
             val mimeType = contentResolver.getType(uri)
             when (mimeType) {
                 "image/jpeg" -> "jpg"
                 "image/png" -> "png"
                 "image/gif" -> "gif"
                 "image/webp" -> "webp"
                 "text/plain" -> "txt"
                 else -> {
                     // 尝试从URI路径获取扩展名
                     val path = uri.path
                     if (path != null && path.contains(".")) {
                         path.substringAfterLast(".")
                     } else {
                         "dat" // 默认扩展名
                     }
                 }
             }
         } catch (e: Exception) {
             Log.w(TAG, "Failed to get file extension for URI: $uri")
             "dat"
         }
     }
     
     /**
      * 检查是否为邮件相关的Intent
      */
     private fun isMailIntent(intent: Intent): Boolean {
         return when (intent.action) {
             Intent.ACTION_SENDTO -> intent.data?.scheme == "mailto"
             Intent.ACTION_SEND -> intent.type == "message/rfc822"
             Intent.ACTION_VIEW -> intent.data?.scheme == "mailto"
             else -> false
         }
     }
     
     /**
      * 处理邮件Intent
      */
     private fun handleMailIntent(intent: Intent?) {
         if (intent == null) {
             Log.d(TAG, "Mail intent is null")
             return
         }
         
         Log.d(TAG, "=== HANDLING MAIL INTENT ===")
         Log.d(TAG, "Action: ${intent.action}")
         Log.d(TAG, "Data: ${intent.data}")
         Log.d(TAG, "Type: ${intent.type}")
         
         val mailData = mutableMapOf<String, Any?>()
         
         when (intent.action) {
             Intent.ACTION_SENDTO -> {
                 Log.d(TAG, "Received ACTION_SENDTO intent")
                 val data = intent.data
                 if (data != null && data.scheme == "mailto") {
                     val mailtoUri = data.toString()
                     Log.d(TAG, "Mailto URI: $mailtoUri")
                     
                     // 解析mailto参数
                     val uri = Uri.parse(mailtoUri)
                     mailData["to"] = uri.schemeSpecificPart
                     
                     // 解析查询参数
                     val query = uri.query
                     if (query != null) {
                         val params = query.split("&")
                         for (param in params) {
                             val keyValue = param.split("=", limit = 2)
                             if (keyValue.size == 2) {
                                 val key = Uri.decode(keyValue[0])
                                 val value = Uri.decode(keyValue[1])
                                 when (key) {
                                     "subject" -> mailData["subject"] = value
                                     "body" -> mailData["body"] = value
                                     "cc" -> mailData["cc"] = value
                                     "bcc" -> mailData["bcc"] = value
                                 }
                             }
                         }
                     }
                 }
             }
             Intent.ACTION_SEND -> {
                 Log.d(TAG, "Received ACTION_SEND intent for email")
                 
                 // 提取邮件内容
                 val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
                 val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                 val to = intent.getStringArrayExtra(Intent.EXTRA_EMAIL)
                 val cc = intent.getStringArrayExtra(Intent.EXTRA_CC)
                 val bcc = intent.getStringArrayExtra(Intent.EXTRA_BCC)
                 
                 if (subject != null) mailData["subject"] = subject
                 if (text != null) mailData["body"] = text
                 if (to != null && to.isNotEmpty()) mailData["to"] = to.joinToString(",")
                 if (cc != null && cc.isNotEmpty()) mailData["cc"] = cc.joinToString(",")
                 if (bcc != null && bcc.isNotEmpty()) mailData["bcc"] = bcc.joinToString(",")
                 
                 // 处理附件
                 val streamUri = intent.getParcelableExtra<android.net.Uri>(Intent.EXTRA_STREAM)
                 if (streamUri != null) {
                     val processedPath = processFileUri(streamUri)
                     if (processedPath != null) {
                         mailData["attachments"] = listOf(mapOf(
                             "uri" to streamUri.toString(),
                             "path" to processedPath
                         ))
                     }
                 }
             }
             Intent.ACTION_VIEW -> {
                 Log.d(TAG, "Received ACTION_VIEW intent for mailto")
                 val data = intent.data
                 if (data != null && data.scheme == "mailto") {
                     val mailtoUri = data.toString()
                     Log.d(TAG, "Mailto URI: $mailtoUri")
                     
                     // 解析mailto参数
                     val uri = Uri.parse(mailtoUri)
                     mailData["to"] = uri.schemeSpecificPart
                     
                     // 解析查询参数
                     val query = uri.query
                     if (query != null) {
                         val params = query.split("&")
                         for (param in params) {
                             val keyValue = param.split("=", limit = 2)
                             if (keyValue.size == 2) {
                                 val key = Uri.decode(keyValue[0])
                                 val value = Uri.decode(keyValue[1])
                                 when (key) {
                                     "subject" -> mailData["subject"] = value
                                     "body" -> mailData["body"] = value
                                     "cc" -> mailData["cc"] = value
                                     "bcc" -> mailData["bcc"] = value
                                 }
                             }
                         }
                     }
                 }
             }
             else -> {
                 Log.d(TAG, "Unhandled mail intent action: ${intent.action}")
                 return
             }
         }
         
         // 发送邮件数据到Flutter层
         if (mailData.isNotEmpty()) {
             Log.d(TAG, "=== SENDING MAIL DATA TO FLUTTER ===")
             Log.d(TAG, "Mail data: $mailData")
             if (::mailChannel.isInitialized) {
                 when (intent.action) {
                     Intent.ACTION_SENDTO, Intent.ACTION_VIEW -> {
                         mailChannel.invokeMethod("onMailtoReceived", mailData)
                     }
                     Intent.ACTION_SEND -> {
                         mailChannel.invokeMethod("onMailReceived", mailData)
                     }
                 }
                 Log.d(TAG, "Mail data sent to Flutter successfully")
             } else {
                 Log.w(TAG, "MailChannel not initialized yet")
             }
         } else {
             Log.d(TAG, "No mail data to send")
         }
     }
}