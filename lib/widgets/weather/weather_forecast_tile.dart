import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/weather_model.dart';
import '../../providers/language_provider.dart';

class WeatherForecastTile extends StatelessWidget {
  final WeatherForecastModel item;
  final bool isDark;
  final Color accentColor;

  const WeatherForecastTile({
    super.key,
    required this.item,
    required this.isDark,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final primaryText =
        isDark
            ? Colors.white
            : const Color(0xff17251E);

    final secondaryText =
        isDark
            ? Colors.white60
            : const Color(0xff68746E);

    return Container(
      width: double.infinity,

      margin:
          const EdgeInsets.only(
        bottom: 12,
      ),

      padding:
          const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),

      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xff13231C)
            : Colors.white,

        borderRadius:
            BorderRadius.circular(22),

        border: Border.all(
          color: isDark
              ? Colors.white10
              : const Color(0xffDDE9E0),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha:
                  isDark ? 0.15 : 0.03,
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
            width: 54,
            height: 54,

            decoration: BoxDecoration(
              color: isDark
                  ? accentColor.withValues(
                      alpha: 0.10,
                    )
                  : const Color(
                      0xffF0F8F2,
                    ),
              borderRadius:
                  BorderRadius.circular(
                17,
              ),
            ),

            alignment:
                Alignment.center,

            child: Text(
              item.icon,
              style:
                  const TextStyle(
                fontSize: 27,
              ),
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  item.day,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primaryText,
                    fontSize: 14,
                    fontWeight:
                        FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  item.condition,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 11,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          Column(
            crossAxisAlignment:
                CrossAxisAlignment.end,
            children: [
              Text(
                item.highTemp,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color: primaryText,
                  fontSize: 16,
                  fontWeight:
                      FontWeight.w900,
                ),
              ),

              const SizedBox(height: 5),

              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),

                decoration:
                    BoxDecoration(
                  color: isDark
                      ? accentColor.withValues(
                          alpha: 0.13,
                        )
                      : const Color(
                          0xffE7F5EC,
                        ),
                  borderRadius:
                      BorderRadius.circular(
                    20,
                  ),
                ),

                child: Text(
                  context
                      .watch<
                          LanguageProvider>()
                      .t(
                        "rainChance",
                      )
                      .replaceAll(
                        '{value}',
                        item.rainChance
                            .toString(),
                      ),

                  style: TextStyle(
                    color: accentColor,
                    fontSize: 10,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}