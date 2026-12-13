import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/language_provider.dart';
import '../../providers/weather_provider.dart';
import '../../utils/weather_ui_helper.dart';
import '../../widgets/weather/weather_forecast_tile.dart';
import '../../widgets/weather/weather_main_card.dart';
import '../../widgets/weather/weather_search_field.dart';
import '../../widgets/weather/weather_suggestion_card.dart';

class WeatherForecastScreen extends StatefulWidget {
  const WeatherForecastScreen({super.key});

  @override
  State<WeatherForecastScreen> createState() =>
      _WeatherForecastScreenState();
}

class _WeatherForecastScreenState extends State<WeatherForecastScreen> {
  final TextEditingController _searchController = TextEditingController();

  static const double defaultLatitude = 30.67;
  static const double defaultLongitude = 73.10;

  static const Color darkGreen = Color(0xff075739);
  static const Color softGreen = Color(0xff0E7A52);

  static const Color darkBackground = Color(0xff07120D);
  static const Color darkCard = Color(0xff12231B);

  static const Color lightBackground = Color(0xffF6FAF7);
  static const Color lightGreen = Color(0xff9FF2C1);

  bool get isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get primaryText =>
      isDark ? Colors.white : const Color(0xff14241C);

  Color get secondaryText =>
      isDark ? Colors.white70 : const Color(0xff63716A);

  Color get accentColor =>
      isDark ? lightGreen : darkGreen;

  @override
  void initState() {
    super.initState();

    Future.microtask(() {
      context.read<WeatherProvider>().fetchWeatherForecast(
        latitude: defaultLatitude,
        longitude: defaultLongitude,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshWeather(
    WeatherProvider provider,
  ) async {
    await provider.refreshWeather();
  }

  void _searchCity(
    WeatherProvider provider,
    String value,
  ) {
    final city = value.trim();

    if (city.isEmpty) return;

    FocusScope.of(context).unfocus();
    provider.fetchWeatherByCity(city);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final lang = context.watch<LanguageProvider>();

    final weather = provider.weather;

    final uiData = WeatherUiHelper.getUiData(
      weather?.condition ?? "",
      isDark,
    );

    return Scaffold(
      backgroundColor:
          isDark ? darkBackground : lightBackground,

      body: SafeArea(
        child: provider.isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: accentColor,
                  strokeWidth: 3,
                ),
              )
            : provider.errorMessage != null
                ? _errorView(provider)
                : weather == null
                    ? Center(
                        child: Text(
                          lang.t("noWeatherData"),
                          style: TextStyle(
                            color: primaryText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: accentColor,
                        backgroundColor:
                            isDark
                                ? darkCard
                                : Colors.white,
                        onRefresh: () =>
                            _refreshWeather(provider),

                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isDark
                                  ? [
                                      const Color(0xff08150F),
                                      const Color(0xff0D1F17),
                                    ]
                                  : [
                                      const Color(0xffF8FBF9),
                                      const Color(0xffEEF7F1),
                                    ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),

                          child: SingleChildScrollView(
                            physics:
                                const AlwaysScrollableScrollPhysics(),

                            padding:
                                const EdgeInsets.fromLTRB(
                              18,
                              14,
                              18,
                              28,
                            ),

                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                _topBar(context),

                                const SizedBox(height: 22),

                                _location(weather),

                                const SizedBox(height: 18),

                                WeatherSearchField(
                                  controller:
                                      _searchController,
                                  isDark: isDark,
                                  accentColor:
                                      accentColor,
                                  hintText:
                                      lang.t("searchCity"),
                                  onSearch: (value) =>
                                      _searchCity(
                                    provider,
                                    value,
                                  ),
                                ),

                                const SizedBox(height: 22),

                                WeatherMainCard(
                                  weather: weather,
                                  uiData: uiData,
                                  humidityText:
                                      lang.t("humidity"),
                                  windText:
                                      lang.t("wind"),
                                  feelsLikeText:
                                      lang.t("feelsLike"),
                                  uvIndexText:
                                      lang.t("uvIndex"),
                                  visibilityText:
                                      lang.t("visibility"),
                                ),

                                const SizedBox(height: 18),

                                WeatherSuggestionCard(
                                  suggestion:
                                      weather
                                          .farmingSuggestion,
                                  isDark: isDark,
                                ),

                                const SizedBox(height: 26),

                                _forecastHeader(),

                                const SizedBox(height: 12),

                                ...weather.forecast.map(
                                  (item) =>
                                      WeatherForecastTile(
                                    item: item,
                                    isDark: isDark,
                                    accentColor:
                                        accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Row(
      children: [
        _circleButton(
          icon: Icons.arrow_back_rounded,
          onTap: () => Navigator.pop(context),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Weather",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: primaryText,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                context
                    .watch<LanguageProvider>()
                    .t("weatherForecast"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),

        _circleButton(
          icon: Icons.refresh_rounded,
          onTap: () {
            final provider =
            context.read<WeatherProvider>();

            _refreshWeather(provider);
          },
        ),
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius:
            BorderRadius.circular(18),

        child: Container(
          width: 48,
          height: 48,

          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(
                    alpha: 0.06,
                  )
                : Colors.white.withValues(
                    alpha: 0.90,
                  ),

            borderRadius:
                BorderRadius.circular(18),

            border: Border.all(
              color: isDark
                  ? Colors.white10
                  : const Color(0xffDFEAE2),
            ),

            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha:
                      isDark ? 0.18 : 0.035,
                ),
                blurRadius: 14,
                offset:
                    const Offset(0, 5),
              ),
            ],
          ),

          child: Icon(
            icon,
            color: accentColor,
            size: 23,
          ),
        ),
      ),
    );
  }

  Widget _location(weather) {
    final lang =
        context.watch<LanguageProvider>();

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),

      decoration: BoxDecoration(
        color: isDark
            ? darkCard
            : Colors.white.withValues(
                alpha: 0.88,
              ),

        borderRadius:
            BorderRadius.circular(20),

        border: Border.all(
          color: isDark
              ? Colors.white10
              : const Color(0xffDFEAE2),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha:
                  isDark ? 0.14 : 0.035,
            ),
            blurRadius: 16,
            offset:
                const Offset(0, 6),
          ),
        ],
      ),

      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,

            decoration: BoxDecoration(
              color: isDark
                  ? darkGreen.withValues(
                      alpha: 0.25,
                    )
                  : const Color(0xffE8F6ED),
              shape: BoxShape.circle,
            ),

            child: Icon(
              Icons.location_on_rounded,
              color: accentColor,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  lang.t("weatherForecast"),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: secondaryText,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  weather.location,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _forecastHeader() {
    final lang =
        context.watch<LanguageProvider>();

    return Row(
      children: [
        Container(
          width: 42,
          height: 42,

          decoration: BoxDecoration(
            color: isDark
                ? darkGreen.withValues(
                    alpha: 0.25,
                  )
                : const Color(0xffE5F5EB),
            borderRadius:
                BorderRadius.circular(14),
          ),

          child: Icon(
            Icons.calendar_month_rounded,
            color: accentColor,
            size: 21,
          ),
        ),

        const SizedBox(width: 12),

        Text(
          lang.t("nextWeatherUpdates"),
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: primaryText,
          ),
        ),
      ],
    );
  }

  Widget _errorView(
    WeatherProvider provider,
  ) {
    final lang =
        context.watch<LanguageProvider>();

    return Container(
      color: isDark
          ? darkBackground
          : lightBackground,

      child: Center(
        child: Padding(
          padding:
              const EdgeInsets.all(24),

          child: Container(
            width: double.infinity,

            padding:
                const EdgeInsets.all(24),

            decoration: BoxDecoration(
              color: isDark
                  ? darkCard
                  : Colors.white,

              borderRadius:
                  BorderRadius.circular(26),

              border: Border.all(
                color: isDark
                    ? Colors.white10
                    : const Color(
                        0xffDFEAE2,
                      ),
              ),

              boxShadow: [
                BoxShadow(
                  color:
                      Colors.black.withValues(
                    alpha:
                        isDark
                            ? 0.2
                            : 0.05,
                  ),
                  blurRadius: 22,
                  offset:
                      const Offset(0, 10),
                ),
              ],
            ),

            child: Column(
              mainAxisSize:
                  MainAxisSize.min,

              children: [
                Container(
                  width: 64,
                  height: 64,

                  decoration: BoxDecoration(
                    color: Colors.red
                        .withValues(
                      alpha: 0.10,
                    ),
                    shape: BoxShape.circle,
                  ),

                  child: Icon(
                    Icons.cloud_off_rounded,
                    size: 30,
                    color:
                        Colors.red.shade400,
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  provider.errorMessage ??
                      "Failed to load weather",
                  textAlign:
                      TextAlign.center,
                  style: TextStyle(
                    color: primaryText,
                    fontWeight:
                        FontWeight.w700,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 48,

                  child: ElevatedButton.icon(
                    onPressed: () =>
                        _refreshWeather(
                      provider,
                    ),

                    icon: const Icon(
                      Icons.refresh_rounded,
                    ),

                    label: Text(
                      lang.t("retry"),
                      style:
                          const TextStyle(
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),

                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          darkGreen,
                      foregroundColor:
                          Colors.white,
                      elevation: 0,
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          16,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}