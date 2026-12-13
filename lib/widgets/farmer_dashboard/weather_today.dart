import 'package:flutter/material.dart';

import 'dashboard_colors.dart';

class WeatherToday extends StatelessWidget {
  final dynamic weather;
  final bool isDark;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final String weatherUpdate;
  final String weatherForecast;
  final String humidityTitle;
  final String windTitle;
  final String rainChanceTitle;
  final String goodConditionsText;
  final VoidCallback onTap;
  final bool isUrdu;

  const WeatherToday({
    super.key,
    required this.weather,
    required this.isDark,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.weatherUpdate,
    required this.weatherForecast,
    required this.humidityTitle,
    required this.windTitle,
    required this.rainChanceTitle,
    required this.goodConditionsText,
    required this.onTap,
    required this.isUrdu,
  });

  @override
  Widget build(BuildContext context) {
    final hasWeather = weather != null;

    final String temperature =
    hasWeather ? _read(weather.temperature, "--") : "--";

    final String location =
    hasWeather ? _read(weather.location, "Location unavailable") : "Location unavailable";

    final String condition =
    hasWeather
        ? _conditionText(weather.condition)
        : (isUrdu ? "موسم دستیاب نہیں" : "Weather unavailable");

    final String humidity =
    hasWeather ? _read(weather.humidity, "--") : "--";

    final String wind =
    hasWeather ? _read(weather.wind, "--") : "--";

    final String rainChance =
    hasWeather ? _read(weather.precipitation, "--") : "--";

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark
              ? cardColor
              : const Color(0xfff4fbff),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? Colors.white12
                : const Color(0xffcce5f5),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark ? 0.12 : 0.035,
              ),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // =====================================================
            // HEADER
            // =====================================================

            Row(
              children: [
                Expanded(
                  child: Text(
                    weatherUpdate,
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xff8fd0ff)
                          : const Color(0xff14567d),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),

                GestureDetector(
                  onTap: onTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        weatherForecast,
                        style: const TextStyle(
                          color: DashboardColors.blueColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: DashboardColors.blueColor,
                        size: 11,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // =====================================================
            // MAIN WEATHER
            // =====================================================

            Row(
              children: [
                Container(
                  height: 62,
                  width: 62,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xff24332a)
                        : Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: DashboardColors.blueColor.withValues(
                          alpha: 0.10,
                        ),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Icon(
                    _weatherIcon(weather),
                    color: const Color(0xffffb52e),
                    size: 38,
                  ),
                ),

                const SizedBox(width: 13),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        temperature,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff176eab),
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 1),

                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 2),

                      Text(
                        condition,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subTextColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // =====================================================
            // WEATHER METRICS
            // =====================================================

            Row(
              children: [
                Expanded(
                  child: _WeatherMetric(
                    icon: Icons.water_drop_outlined,
                    title: humidityTitle,
                    value: humidity,
                    subTextColor: subTextColor,
                    textColor: textColor,
                  ),
                ),

                Expanded(
                  child: _WeatherMetric(
                    icon: Icons.air_rounded,
                    title: windTitle,
                    value: wind,
                    subTextColor: subTextColor,
                    textColor: textColor,
                  ),
                ),

                Expanded(
                  child: _WeatherMetric(
                    icon: Icons.water_drop_rounded,
                    title: rainChanceTitle,
                    value: rainChance,
                    subTextColor: subTextColor,
                    textColor: textColor,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // =====================================================
            // WEATHER UPDATE BUTTON
            // =====================================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: 9,
                horizontal: 10,
              ),
              decoration: BoxDecoration(
                color: DashboardColors.blueColor.withValues(
                  alpha: 0.08,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                hasWeather
                    ? weatherUpdate
                    : goodConditionsText,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: DashboardColors.blueColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // SAFE VALUE READER
  // =============================================================

  String _read(dynamic value, String fallback) {
    if (value == null) {
      return fallback;
    }

    final text = value.toString().trim();

    if (text.isEmpty || text.toLowerCase() == "null") {
      return fallback;
    }

    return text;
  }

  // =============================================================
  // WEATHER CONDITION
  // =============================================================

  String _conditionText(dynamic condition) {
    final text = _read(condition, "");

    if (text.isEmpty) {
      return isUrdu ? "موسم دستیاب نہیں" : "Weather unavailable";
    }

    if (!isUrdu) {
      return text;
    }

    switch (text.toLowerCase()) {
      case "sunny":
      case "clear sky":
      case "clear":
        return "دھوپ";

      case "partly cloudy":
        return "جزوی ابر آلود";

      case "broken clouds":
        return "ٹوٹے ہوئے بادل";

      case "overcast clouds":
      case "overcast":
        return "ابر آلود";

      case "scattered clouds":
        return "چھائے ہوئے بادل";

      case "rain":
      case "light rain":
        return "بارش";

      case "heavy rain":
        return "تیز بارش";

      case "thunderstorm":
        return "گرج چمک";

      case "mist":
        return "دھند";

      case "fog":
        return "کہرا";

      default:
        return text;
    }
  }

  // =============================================================
  // WEATHER ICON
  // =============================================================

  IconData _weatherIcon(dynamic weather) {
    if (weather == null) {
      return Icons.wb_sunny_rounded;
    }

    final condition =
        weather.condition?.toString().toLowerCase() ?? "";

    if (condition.contains("thunder")) {
      return Icons.thunderstorm_rounded;
    }

    if (condition.contains("rain")) {
      return Icons.water_drop_rounded;
    }

    if (condition.contains("cloud")) {
      return Icons.cloud_rounded;
    }

    if (condition.contains("mist") ||
        condition.contains("fog")) {
      return Icons.cloud_rounded;
    }

    return Icons.wb_sunny_rounded;
  }
}

class _WeatherMetric extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color subTextColor;
  final Color textColor;

  const _WeatherMetric({
    required this.icon,
    required this.title,
    required this.value,
    required this.subTextColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: DashboardColors.blueColor,
          size: 18,
        ),

        const SizedBox(height: 5),

        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: subTextColor,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 2),

        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}