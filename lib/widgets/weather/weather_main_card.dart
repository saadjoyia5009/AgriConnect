import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/weather_model.dart';
import '../../providers/language_provider.dart';
import '../../utils/weather_ui_helper.dart';

class WeatherMainCard extends StatelessWidget {
  final WeatherModel weather;
  final WeatherUiData uiData;

  final String humidityText;
  final String windText;
  final String feelsLikeText;
  final String uvIndexText;
  final String visibilityText;

  const WeatherMainCard({
    super.key,
    required this.weather,
    required this.uiData,
    required this.humidityText,
    required this.windText,
    required this.feelsLikeText,
    required this.uvIndexText,
    required this.visibilityText,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final primaryGreen = isDark
        ? const Color(0xff0E7A52)
        : const Color(0xff08734B);

    return Container(
      width: double.infinity,

      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            primaryGreen,
            const Color(0xff159B68),
            isDark
                ? const Color(0xff0D6747)
                : const Color(0xff56B87E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),

        borderRadius:
            BorderRadius.circular(30),

        boxShadow: [
          BoxShadow(
            color:
                primaryGreen.withValues(
              alpha: 0.28,
            ),
            blurRadius: 26,
            offset:
                const Offset(0, 12),
          ),
        ],
      ),

      child: ClipRRect(
        borderRadius:
            BorderRadius.circular(30),

        child: Stack(
          children: [
            Positioned(
              right: -25,
              top: -30,

              child: Icon(
                uiData.backgroundIcon,
                size: 180,
                color: Colors.white
                    .withValues(
                  alpha: 0.10,
                ),
              ),
            ),

            Positioned(
              left: -40,
              bottom: -45,

              child: Container(
                width: 160,
                height: 160,

                decoration:
                    BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white
                      .withValues(
                    alpha: 0.05,
                  ),
                ),
              ),
            ),

            Padding(
              padding:
                  const EdgeInsets.all(20),

              child: Column(
                children: [
                  _topSection(),

                  const SizedBox(
                    height: 22,
                  ),

                  _metricsContainer(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topSection() {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.center,
      children: [
        Container(
          width: 76,
          height: 76,

          decoration: BoxDecoration(
            color: Colors.white
                .withValues(
              alpha: 0.14,
            ),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white
                  .withValues(
                alpha: 0.18,
              ),
            ),
          ),

          alignment:
              Alignment.center,

          child: Text(
            uiData.emoji,
            style:
                const TextStyle(
              fontSize: 40,
            ),
          ),
        ),

        const SizedBox(width: 16),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                weather.temperature,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,

                style:
                    const TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  fontWeight:
                      FontWeight.w900,
                  letterSpacing: -1.5,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                weather.condition,
                maxLines: 2,
                overflow:
                    TextOverflow.ellipsis,

                style:
                    const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricsContainer(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 16,
      ),

      decoration: BoxDecoration(
        color: Colors.white
            .withValues(
          alpha: 0.13,
        ),

        borderRadius:
            BorderRadius.circular(22),

        border: Border.all(
          color: Colors.white
              .withValues(
            alpha: 0.13,
          ),
        ),
      ),

      child: Column(
        children: [
          Row(
            children: [
              _info(
                Icons.water_drop_rounded,
                humidityText,
                weather.humidity,
              ),

              _verticalDivider(),

              _info(
                Icons.air_rounded,
                windText,
                weather.wind,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _horizontalDivider(),

          const SizedBox(height: 14),

          Row(
            children: [
              _info(
                Icons.water_drop_outlined,
                lang.t(
                  "rainChanceLabel",
                ),
                weather.precipitation,
              ),

              _verticalDivider(),

              _info(
                Icons.thermostat_rounded,
                feelsLikeText,
                weather.feelsLike,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _horizontalDivider(),

          const SizedBox(height: 14),

          Row(
            children: [
              _info(
                Icons.wb_sunny_rounded,
                uvIndexText,
                weather.uvIndex,
              ),

              _verticalDivider(),

              _info(
                Icons.visibility_rounded,
                visibilityText,
                weather.visibility,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _info(
    IconData icon,
    String title,
    String value,
  ) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,

            decoration:
                BoxDecoration(
              color: Colors.white
                  .withValues(
                alpha: 0.12,
              ),
              shape: BoxShape.circle,
            ),

            child: Icon(
              icon,
              color: Colors.white,
              size: 19,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            title,
            textAlign:
                TextAlign.center,
            maxLines: 2,
            overflow:
                TextOverflow.ellipsis,

            style:
                const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight:
                  FontWeight.w600,
            ),
          ),

          const SizedBox(height: 2),

          Text(
            value,
            textAlign:
                TextAlign.center,
            maxLines: 1,
            overflow:
                TextOverflow.ellipsis,

            style:
                const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 55,
      color: Colors.white
          .withValues(
        alpha: 0.12,
      ),
    );
  }

  Widget _horizontalDivider() {
    return Container(
      height: 1,
      color: Colors.white
          .withValues(
        alpha: 0.10,
      ),
    );
  }
}