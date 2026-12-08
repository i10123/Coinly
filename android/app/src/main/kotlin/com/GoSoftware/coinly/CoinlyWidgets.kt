package com.GoSoftware.coinly

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

// Home-screen widgets. All texts are prepared by the Flutter app
// (lib/src/home_widgets.dart); the providers only place them into layouts.

object CoinlyWidgets {
    const val CHANNEL = "coinly/widgets"
    private const val PREFERENCES = "coinly_widgets"
    private const val ACTION_LAUNCH = "com.GoSoftware.coinly.WIDGET_LAUNCH"

    fun data(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

    fun save(context: Context, values: Map<String, String>) {
        data(context).edit().apply {
            for ((key, value) in values) putString(key, value)
        }.apply()
    }

    /** Redraws every placed widget with the saved data. */
    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (provider in listOf(
            BalanceWidgetProvider::class.java,
            QuickAddWidgetProvider::class.java,
            CategoriesWidgetProvider::class.java,
        )) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            if (ids.isEmpty()) continue
            context.sendBroadcast(
                Intent(context, provider)
                    .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
            )
        }
    }

    /** Opens the app with a `coinly://` link; each link gets its own intent. */
    fun launch(context: Context, link: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(ACTION_LAUNCH)
            .setData(Uri.parse(link))
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            link.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun linkFrom(intent: Intent?): String? =
        if (intent?.action == ACTION_LAUNCH) intent.dataString else null
}

private fun SharedPreferences.text(key: String, fallback: String = ""): String =
    getString(key, null) ?: fallback

/** Total balance across accounts. */
class BalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) update(context, appWidgetManager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            update(context, appWidgetManager, appWidgetId)
        }
    }

    private fun update(context: Context, manager: AppWidgetManager, id: Int) {
        val data = CoinlyWidgets.data(context)
        val title = data.text("title_balance", context.getString(R.string.widget_balance_title))
        val amount = data.text("balance", "—")
        val launch = CoinlyWidgets.launch(context, "coinly://open")
        fun balanceView(wide: Boolean) = RemoteViews(context.packageName, R.layout.widget_balance).apply {
            setTextViewText(R.id.widget_title, title)
            setTextViewText(R.id.widget_balance, amount)
            setViewVisibility(R.id.widget_balance_icon, if (wide) View.VISIBLE else View.GONE)
            setOnClickPendingIntent(R.id.widget_root, launch)
        }
        val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            RemoteViews(
                mapOf(
                    SizeF(110f, 40f) to balanceView(wide = false),
                    SizeF(170f, 40f) to balanceView(wide = true),
                ),
            )
        } else {
            val width = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            balanceView(wide = width >= 170)
        }
        manager.updateAppWidget(id, views)
    }
}

/** Buttons that open the new-operation form directly. */
class QuickAddWidgetProvider : AppWidgetProvider() {
    private enum class Action(
        val key: String,
        val button: Int,
        val label: Int,
        val fallback: Int,
    ) {
        EXPENSE("expense", R.id.widget_expense_button, R.id.widget_expense_label, R.string.widget_action_expense),
        INCOME("income", R.id.widget_income_button, R.id.widget_income_label, R.string.widget_action_income),
        TRANSFER("transfer", R.id.widget_transfer_button, R.id.widget_transfer_label, R.string.widget_action_transfer),
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val data = CoinlyWidgets.data(context)
        val views = RemoteViews(context.packageName, R.layout.widget_quick_add).apply {
            for (action in Action.entries) {
                val label = data.text("action_${action.key}", context.getString(action.fallback))
                setTextViewText(action.label, label)
                setContentDescription(action.button, label)
                setOnClickPendingIntent(
                    action.button,
                    CoinlyWidgets.launch(context, "coinly://add?kind=${action.key}"),
                )
            }
        }
        appWidgetManager.updateAppWidget(appWidgetIds, views)
    }
}

/** Top three expense categories of the current month. */
class CategoriesWidgetProvider : AppWidgetProvider() {
    private val rows = listOf(
        Triple(R.id.widget_category_0, R.id.widget_category_0_name, R.id.widget_category_0_amount),
        Triple(R.id.widget_category_1, R.id.widget_category_1_name, R.id.widget_category_1_amount),
        Triple(R.id.widget_category_2, R.id.widget_category_2_name, R.id.widget_category_2_amount),
    )
    private val dots = listOf(R.id.widget_category_0_dot, R.id.widget_category_1_dot, R.id.widget_category_2_dot)

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val data = CoinlyWidgets.data(context)
        val light = context.withNightMode(Configuration.UI_MODE_NIGHT_NO)
        val dark = context.withNightMode(Configuration.UI_MODE_NIGHT_YES)
        val calendar = Calendar.getInstance()
        val period = calendar.get(Calendar.YEAR) * 100 + calendar.get(Calendar.MONTH) + 1
        val current = data.text("categories_period").toIntOrNull() == period
        val defaultTitle = context.getString(R.string.widget_categories_title)
        val views = RemoteViews(context.packageName, R.layout.widget_categories).apply {
            setTextViewText(
                R.id.widget_title,
                if (current) data.text("title_categories", defaultTitle) else defaultTitle,
            )
            var shown = 0
            rows.forEachIndexed { index, (row, name, amount) ->
                val categoryName = data.text("category_${index}_name")
                if (!current || categoryName.isEmpty()) {
                    setViewVisibility(row, View.GONE)
                } else {
                    shown++
                    setViewVisibility(row, View.VISIBLE)
                    setTextViewText(name, categoryName)
                    setTextViewText(amount, data.text("category_${index}_amount"))
                    val marker = data.text("category_${index}_color").toLongOrNull()?.toInt()
                    val dot = dots[index]
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        setColorInt(dot, "setTextColor", markerColor(light, marker), markerColor(dark, marker))
                    } else {
                        setTextColor(dot, markerColor(context, marker))
                    }
                }
            }
            setTextViewText(
                R.id.widget_empty,
                if (current) {
                    data.text("empty_categories", context.getString(R.string.widget_categories_empty))
                } else {
                    data.text("stale_categories", context.getString(R.string.widget_categories_refresh))
                },
            )
            setViewVisibility(R.id.widget_empty, if (shown == 0) View.VISIBLE else View.GONE)
            setOnClickPendingIntent(R.id.widget_root, CoinlyWidgets.launch(context, "coinly://open"))
        }
        appWidgetManager.updateAppWidget(appWidgetIds, views)
    }

    private fun Context.withNightMode(mode: Int): Context {
        val configuration = Configuration(resources.configuration)
        configuration.uiMode = (configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or mode
        return createConfigurationContext(configuration)
    }

    private fun markerColor(context: Context, marker: Int?): Int {
        val accent = context.getColor(R.color.widget_accent)
        if (marker == null || Color.alpha(marker) != 255) return accent
        val measured = Color.luminance(marker)
        val background = Color.luminance(context.getColor(R.color.widget_row))
        val contrast = (maxOf(measured, background) + .05f) / (minOf(measured, background) + .05f)
        return if (contrast >= 3f) marker else accent
    }
}
