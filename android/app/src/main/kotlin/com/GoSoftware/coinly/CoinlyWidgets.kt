package com.GoSoftware.coinly

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

// Home-screen widgets. All texts are prepared by the Flutter app
// (lib/src/home_widgets.dart); the providers only place them into layouts.

private fun SharedPreferences.text(key: String, fallback: String = ""): String =
    getString(key, null) ?: fallback

private fun launch(context: Context, link: String) =
    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(link))

/** Total balance with this month's income and expenses. */
class BalanceWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_balance).apply {
                setTextViewText(
                    R.id.widget_title,
                    widgetData.text("title_balance", context.getString(R.string.widget_balance_title)),
                )
                setTextViewText(R.id.widget_balance, widgetData.text("balance", "—"))
                setTextViewText(R.id.widget_month, widgetData.text("month"))
                setTextViewText(R.id.widget_income, widgetData.text("income", "—"))
                setTextViewText(R.id.widget_expense, widgetData.text("expense", "—"))
                setOnClickPendingIntent(R.id.widget_root, launch(context, "coinly://open"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** Buttons that open the new-operation form directly. */
class QuickAddWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add).apply {
                setTextViewText(
                    R.id.widget_expense_label,
                    widgetData.text("action_expense", context.getString(R.string.widget_action_expense)),
                )
                setTextViewText(
                    R.id.widget_income_label,
                    widgetData.text("action_income", context.getString(R.string.widget_action_income)),
                )
                setTextViewText(
                    R.id.widget_transfer_label,
                    widgetData.text("action_transfer", context.getString(R.string.widget_action_transfer)),
                )
                setOnClickPendingIntent(
                    R.id.widget_expense_button,
                    launch(context, "coinly://add?kind=expense"),
                )
                setOnClickPendingIntent(
                    R.id.widget_income_button,
                    launch(context, "coinly://add?kind=income"),
                )
                setOnClickPendingIntent(
                    R.id.widget_transfer_button,
                    launch(context, "coinly://add?kind=transfer"),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** Top three expense categories of the current month. */
class CategoriesWidgetProvider : HomeWidgetProvider() {
    private val rows = listOf(
        Triple(R.id.widget_category_0, R.id.widget_category_0_name, R.id.widget_category_0_amount),
        Triple(R.id.widget_category_1, R.id.widget_category_1_name, R.id.widget_category_1_amount),
        Triple(R.id.widget_category_2, R.id.widget_category_2_name, R.id.widget_category_2_amount),
    )
    private val dots = listOf(R.id.widget_category_0_dot, R.id.widget_category_1_dot, R.id.widget_category_2_dot)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_categories).apply {
                setTextViewText(
                    R.id.widget_title,
                    widgetData.text("title_categories", context.getString(R.string.widget_categories_title)),
                )
                setTextViewText(R.id.widget_month, widgetData.text("month"))
                var shown = 0
                rows.forEachIndexed { index, (row, name, amount) ->
                    val categoryName = widgetData.text("category_${index}_name")
                    if (categoryName.isEmpty()) {
                        setViewVisibility(row, View.GONE)
                    } else {
                        shown++
                        setViewVisibility(row, View.VISIBLE)
                        setTextViewText(name, categoryName)
                        setTextViewText(amount, widgetData.text("category_${index}_amount"))
                        val color = widgetData.text("category_${index}_color").toLongOrNull()
                        if (color != null) setTextColor(dots[index], color.toInt())
                    }
                }
                setTextViewText(
                    R.id.widget_empty,
                    widgetData.text("empty_categories", context.getString(R.string.widget_categories_empty)),
                )
                setViewVisibility(R.id.widget_empty, if (shown == 0) View.VISIBLE else View.GONE)
                setOnClickPendingIntent(R.id.widget_root, launch(context, "coinly://open"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
