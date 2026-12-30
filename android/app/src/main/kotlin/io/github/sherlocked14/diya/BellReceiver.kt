package io.github.sherlocked14.diya

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Android wakes this when the alarm goes off, also if the app is closed. */
class BellReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LotusBell(context).ring(intent)
}
