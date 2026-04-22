package com.example.watch_guard_flutter

import android.app.Activity
import android.os.Bundle
import android.util.TypedValue
import android.widget.ScrollView
import android.widget.TextView

class HealthConnectPermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val density = resources.displayMetrics.density
        val paddingPx = (24 * density).toInt()

        val body =
            TextView(this).apply {
                setPadding(paddingPx, paddingPx, paddingPx, paddingPx)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                text =
                    """
                    Watch Guard запрашивает доступ к Health Connect только для чтения health-метрик, которые пользователь уже разрешил выгружать из companion-приложения часов.

                    Сейчас этот экран объясняет наш use-case:
                    • читаем heart rate, SpO2, steps и calories;
                    • показываем локальный debug snapshot и источник данных, например Mi Fitness;
                    • не используем эти данные для рекламы и не записываем их обратно в Health Connect.

                    Для production этот текст должен совпадать с privacy policy, опубликованной для приложения в Google Play Console.
                    """.trimIndent()
            }

        setContentView(
            ScrollView(this).apply {
                addView(body)
            },
        )
    }
}
