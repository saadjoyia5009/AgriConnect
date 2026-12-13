import 'package:flutter/material.dart';

class WeatherSuggestionCard extends StatelessWidget {
  final String suggestion;
  final bool isDark;

  const WeatherSuggestionCard({
    super.key,
    required this.suggestion,
    required this.isDark,
  });

  static const Color green =
      Color(0xff075739);

  static const Color lightGreen =
      Color(0xff9ff2c1);

  @override
  Widget build(BuildContext context) {
    final accent =
        isDark ? lightGreen : green;

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.all(17),

      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xff132A20)
            : const Color(0xffEAF7EF),

        borderRadius:
            BorderRadius.circular(22),

        border: Border.all(
          color: isDark
              ? Colors.white10
              : const Color(0xffD2EBDD),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha:
                  isDark ? 0.12 : 0.025,
            ),
            blurRadius: 15,
            offset:
                const Offset(0, 6),
          ),
        ],
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,

            decoration: BoxDecoration(
              color: isDark
                  ? green.withValues(
                      alpha: 0.28,
                    )
                  : Colors.white,
              shape: BoxShape.circle,
            ),

            child: Icon(
              Icons.agriculture_rounded,
              color: accent,
              size: 23,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  "Farming Insight",
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  suggestion,
                  style: TextStyle(
                    color: isDark
                        ? Colors.white70
                        : const Color(
                            0xff4B5C52,
                          ),
                    fontSize: 13,
                    fontWeight:
                        FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}