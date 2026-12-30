package io.github.sherlocked14.diya

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

/** The lotus that a bell rings for. */
data class BellPlace(val day: Int, val targetId: String) {
    /** Tells its notification from that of another lotus. */
    val tag get() = "$day/$targetId"

    fun writeTo(intent: Intent): Intent = intent.putExtra(DAY, day).putExtra(TARGET, targetId)

    fun toMap() = mapOf(DAY to day, TARGET to targetId)

    companion object {
        private const val DAY = "day"
        private const val TARGET = "targetId"

        fun of(intent: Intent): BellPlace? {
            val target = intent.getStringExtra(TARGET) ?: return null
            return BellPlace(intent.getIntExtra(DAY, 0), target)
        }

        fun of(map: Map<*, *>) = BellPlace(map[DAY] as Int, map[TARGET] as String)
    }
}

/**
 * Sets one alarm, and shows one notification when it goes off.
 *
 * The notification makes the sound, so the phone's silent mode applies to it.
 */
class LotusBell(private val context: Context) {
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)

    fun ringAt(time: Long, title: String, text: String, place: BellPlace) {
        cancel()
        val intent = place.writeTo(Intent(context, BellReceiver::class.java))
            .putExtra(TITLE, title)
            .putExtra(TEXT, text)
        val alarm = alarm(intent)
        // On Android 12 this would need one more permission. The bell can come
        // late there, by up to an hour for the longest sittings.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, alarm)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, alarm)
        }
    }

    /** Also takes away what the last bell has shown. */
    fun cancel() {
        alarms.cancel(alarm(Intent(context, BellReceiver::class.java)))
        notifications.cancelAll()
    }

    /** Takes away the news of the lotus that the owner is looking at. */
    fun clearSeen() {
        muted?.let { notifications.cancel(it.tag, NOTIFICATION) }
    }

    fun ring(intent: Intent) {
        val place = BellPlace.of(intent) ?: return
        if (isAppInFront && place == muted) return
        // Without the owner's leave, Android shows nothing.
        notifications.notify(
            place.tag,
            NOTIFICATION,
            builder()
                .setSmallIcon(R.drawable.ic_lotus)
                .setContentTitle(intent.getStringExtra(TITLE))
                .setContentText(intent.getStringExtra(TEXT))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(opening(place))
                .setAutoCancel(true)
                .build(),
        )
    }

    private fun builder(): Notification.Builder {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            return Notification.Builder(context).setSound(sound(), attributes)
        }
        // Android keeps the first sound of a channel for good, so another sound
        // needs another channel.
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                "The lotus opens",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { setSound(sound(), attributes) },
        )
        return Notification.Builder(context, CHANNEL)
    }

    /** By name, because the number of a resource changes from build to build. */
    private fun sound(): Uri = Uri.Builder()
        .scheme(ContentResolver.SCHEME_ANDROID_RESOURCE)
        .authority(context.packageName)
        .appendPath("raw")
        .appendPath(context.resources.getResourceEntryName(R.raw.bell))
        .build()

    private fun alarm(intent: Intent) = PendingIntent.getBroadcast(context, 0, intent, FLAGS)

    private fun opening(place: BellPlace) = PendingIntent.getActivity(
        context,
        0,
        place.writeTo(Intent(context, MainActivity::class.java)).addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP,
        ),
        FLAGS,
    )

    companion object {
        private const val CHANNEL = "lotus"
        private const val NOTIFICATION = 1
        private const val TITLE = "title"
        private const val TEXT = "text"
        private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        // These are gone once Android closes the app, and then every bell rings.

        var isAppInFront = false

        /** The lotus on the screen, whose bell stays silent. */
        var muted: BellPlace? = null
    }
}
