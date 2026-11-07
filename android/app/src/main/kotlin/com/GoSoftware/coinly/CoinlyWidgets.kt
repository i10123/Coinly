package com.GoSoftware.coinly

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews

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

/** Total balance with this month's income and expenses. */
class BalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val data = CoinlyWidgets.data(context)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_balance).apply {
                setTextViewText(
                    R.id.widget_title,
                    data.text("title_balance", context.getString(R.string.widget_balance_title)),
                )
                setTextViewText(R.id.widget_balance, data.text("balance", "—"))
                setTextViewText(R.id.widget_month, data.text("month"))
                setTextViewText(R.id.widget_income, data.text("income", "—"))
                setTextViewText(R.id.widget_expense, data.text("expense", "—"))
                setOnClickPendingIntent(R.id.widget_root, CoinlyWidgets.launch(context, "coinly://open"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** Buttons that open the new-operation form directly. */
class QuickAddWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val data = CoinlyWidgets.data(context)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add).apply {
                setTextViewText(
                    R.id.widget_expense_label,
                    data.text("action_expense", context.getString(R.string.widget_action_expense)),
                )
                setTextViewText(
                    R.id.widget_income_label,
                    data.text("action_income", context.getString(R.string.widget_action_income)),
                )
                setTextViewText(
                    R.id.widget_transfer_label,
                    data.text("action_transfer", context.getString(R.string.widget_action_transfer)),
                )
                setOnClickPendingIntent(
                    R.id.widget_expense_button,
                    CoinlyWidgets.launch(context, "coinly://add?kind=expense"),
                )
                setOnClickPendingIntent(
                    R.id.widget_income_button,
                    CoinlyWidgets.launch(context, "coinly://add?kind=income"),
                )
                setOnClickPendingIntent(
                    R.id.widget_transfer_button,
                    CoinlyWidgets.launch(context, "coinly://add?kind=transfer"),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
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
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_categories).apply {
                setTextViewText(
                    R.id.widget_title,
                    data.text("title_categories", context.getString(R.string.widget_categories_title)),
                )
                setTextViewText(R.id.widget_month, data.text("month"))
                var shown = 0
                rows.forEachIndexed { index, (row, name, amount) ->
                    val categoryName = data.text("category_${index}_name")
                    if (categoryName.isEmpty()) {
                        setViewVisibility(row, View.GONE)
                    } else {
                        shown++
                        setViewVisibility(row, View.VISIBLE)
                        setTextViewText(name, categoryName)
                        setTextViewText(amount, data.text("category_${index}_amount"))
                        val color = data.text("category_${index}_color").toLongOrNull()
                        if (color != null) setTextColor(dots[index], color.toInt())
                    }
                }
                setTextViewText(
                    R.id.widget_empty,
                    data.text("empty_categories", context.getString(R.string.widget_categories_empty)),
                )
                setViewVisibility(R.id.widget_empty, if (shown == 0) View.VISIBLE else View.GONE)
                setOnClickPendingIntent(R.id.widget_root, CoinlyWidgets.launch(context, "coinly://open"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
