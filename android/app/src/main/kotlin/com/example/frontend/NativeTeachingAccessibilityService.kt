package com.example.frontend

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.ComponentName
import android.content.Context
import android.graphics.Rect
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.os.Bundle
import android.os.Build
import io.flutter.plugin.common.EventChannel
import java.time.Instant

class NativeTeachingAccessibilityService : AccessibilityService() {
    override fun onServiceConnected() {
        activeService = this
        serviceInfo = serviceInfo.apply {
            eventTypes = AccessibilityEvent.TYPE_VIEW_CLICKED or
                AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED or
                AccessibilityEvent.TYPE_VIEW_SCROLLED or
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = flags or AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            notificationTimeout = 80
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        event ?: return
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_CAPTURING, false)) return
        val targetPackage = prefs.getString(KEY_PACKAGE, null) ?: return
        val eventPackage = event.packageName?.toString() ?: return
        if (eventPackage != targetPackage || eventPackage == packageName) return

        val node = event.source
        val nodeText = node?.text?.toString()
        val description = node?.contentDescription?.toString()
            ?: if (Build.VERSION.SDK_INT >= 26) node?.hintText?.toString() else null
        val resourceId = node?.viewIdResourceName
        val isPassword = node?.isPassword == true ||
            listOfNotNull(resourceId, description, nodeText).any { SENSITIVE.containsMatchIn(it) }
        val eventType = when (event.eventType) {
            AccessibilityEvent.TYPE_VIEW_CLICKED -> "click"
            AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED -> "input"
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> "scroll"
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> "navigation"
            else -> return
        }
        val bounds = Rect()
        node?.getBoundsInScreen(bounds)
        val timestamp = Instant.now().toString()
        val text = if (isPassword) null else nodeText
        val payload = mapOf(
            "timestamp" to timestamp,
            "event_type" to eventType,
            "action" to eventType,
            "package" to eventPackage,
            "activity" to event.className?.toString(),
            "view_class" to (node?.className?.toString() ?: event.className?.toString()),
            "view_text" to if (eventType == "input") null else text,
            "view_content_desc" to if (isPassword) null else description,
            "view_resource_id" to resourceId,
            "view_bounds" to if (node == null) null else mapOf(
                "left" to bounds.left, "top" to bounds.top,
                "right" to bounds.right, "bottom" to bounds.bottom,
            ),
            "input_text" to if (eventType == "input" && !isPassword) nodeText else null,
            "input_type" to if (eventType == "input") if (isPassword) "password" else "text" else null,
            "is_sensitive" to isPassword,
            "raw_event" to mapOf(
                "event_type" to eventType,
                "package" to eventPackage,
                "class_name" to event.className?.toString(),
                "resource_id" to resourceId,
                "direction" to if (Build.VERSION.SDK_INT >= 28 && event.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
                    if (event.scrollDeltaY >= 0) "down" else "up"
                } else null,
            ),
        )
        node?.recycle()
        eventSink?.success(payload)
    }

    override fun onInterrupt() = Unit

    fun executeStep(action: String, target: String, value: String?, direction: String?, targetRole: String?): Map<String, Any> {
        val root = rootInActiveWindow ?: return mapOf("ok" to false, "message" to "No accessible app screen is active")
        try {
            if (action == "scroll") {
                val forward = (direction ?: "down") in setOf("down", "right")
                val node = findScrollable(root) ?: root
                val androidAction = when (direction) {
                    "left" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_BACKWARD.id
                    "right" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_FORWARD.id
                    else -> if (forward) AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_FORWARD.id
                        else AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_BACKWARD.id
                }
                val success = node.performAction(androidAction)
                return mapOf("ok" to success, "message" to if (success) "Scrolled $direction" else "The current screen cannot scroll")
            }

            val matches = findMatches(root, target, targetRole)
            if (matches.isEmpty()) return mapOf("ok" to false, "message" to "Could not find an accessible control named '$target'")
            if (matches.size > 1) return mapOf("ok" to false, "message" to "More than one accessible control matches '$target'; refine the target")
            val node = matches.single()
            return when (action) {
                "click" -> {
                    val clickable = clickableAncestor(node) ?: node
                    val ok = clickable.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                    mapOf("ok" to ok, "message" to if (ok) "Tapped $target" else "Control '$target' is not clickable")
                }
                "input" -> {
                    if (node.isPassword) return mapOf("ok" to false, "message" to "Refusing to enter text in a password field")
                    node.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
                    val args = Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, value ?: "") }
                    val ok = node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
                    mapOf("ok" to ok, "message" to if (ok) "Entered text in $target" else "Could not enter text in '$target'")
                }
                else -> mapOf("ok" to false, "message" to "Unsupported Android action '$action'")
            }
        } finally {
            root.recycle()
        }
    }

    private fun findMatches(root: AccessibilityNodeInfo, target: String, targetRole: String?): List<AccessibilityNodeInfo> {
        val exact = mutableListOf<AccessibilityNodeInfo>()
        val partial = mutableListOf<AccessibilityNodeInfo>()
        fun visit(node: AccessibilityNodeInfo) {
            val text = node.text?.toString().orEmpty()
            val desc = node.contentDescription?.toString().orEmpty()
            val id = node.viewIdResourceName.orEmpty()
            val values = listOf(text, desc, id, id.substringAfterLast('/'))
            val roleMatches = targetRole.isNullOrBlank() || node.className?.toString().orEmpty().equals(targetRole, ignoreCase = true)
            if (roleMatches && values.any { it.equals(target, ignoreCase = true) }) exact.add(node)
            else if (roleMatches && values.any { it.contains(target, ignoreCase = true) }) partial.add(node)
            for (i in 0 until node.childCount) node.getChild(i)?.let(::visit)
        }
        visit(root)
        return if (exact.isNotEmpty()) exact else partial
    }

    private fun clickableAncestor(original: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        var node: AccessibilityNodeInfo? = AccessibilityNodeInfo.obtain(original)
        while (node != null) {
            if (node.isClickable) return node
            val parent = node.parent
            node.recycle()
            node = parent
        }
        return null
    }

    private fun findScrollable(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        if (node.isScrollable) return node
        for (i in 0 until node.childCount) {
            val found = node.getChild(i)?.let(::findScrollable)
            if (found != null) return found
        }
        return null
    }

    companion object {
        private const val PREFS = "taskmind_native_teaching"
        private const val KEY_CAPTURING = "capturing"
        private const val KEY_PACKAGE = "target_package"
        private val SENSITIVE = Regex("password|secret|token|credential|credit.?card|card.?number|cvv|cvc|ssn|pin", RegexOption.IGNORE_CASE)
        @Volatile private var eventSink: EventChannel.EventSink? = null
        @Volatile private var activeService: NativeTeachingAccessibilityService? = null

        val eventStreamHandler = object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { eventSink = events }
            override fun onCancel(arguments: Any?) { eventSink = null }
        }

        fun isEnabled(context: Context): Boolean {
            val enabled = android.provider.Settings.Secure.getString(
                context.contentResolver, android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val expected = ComponentName(context, NativeTeachingAccessibilityService::class.java).flattenToString()
            return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
        }

        fun startCapture(context: Context, targetPackage: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_PACKAGE, targetPackage)
                .putBoolean(KEY_CAPTURING, true)
                .apply()
        }

        fun setCapturing(context: Context, capturing: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_CAPTURING, capturing).apply()
        }

        fun stopCapture(context: Context) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean(KEY_CAPTURING, false).remove(KEY_PACKAGE).apply()
        }

        fun prepareExecution(context: Context, targetPackage: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_PACKAGE, targetPackage)
                .putBoolean(KEY_CAPTURING, false)
                .apply()
        }

        fun executeStep(action: String, target: String, value: String?, direction: String?, targetRole: String?): Map<String, Any> =
            activeService?.executeStep(action, target, value, direction, targetRole)
                ?: mapOf("ok" to false, "message" to "Enable the TaskMind Accessibility service first")
    }
}
