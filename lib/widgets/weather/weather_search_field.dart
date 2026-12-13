import 'package:flutter/material.dart';

class WeatherSearchField extends StatelessWidget {
  final TextEditingController controller;
  final bool isDark;
  final Color accentColor;
  final String hintText;
  final void Function(String value) onSearch;

  const WeatherSearchField({
    super.key,
    required this.controller,
    required this.isDark,
    required this.accentColor,
    required this.hintText,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,

      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xff14241C)
            : Colors.white.withValues(
                alpha: 0.90,
              ),

        borderRadius:
            BorderRadius.circular(22),

        border: Border.all(
          color: isDark
              ? Colors.white10
              : const Color(0xffDCE8E0),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha:
                  isDark ? 0.18 : 0.045,
            ),
            blurRadius: 20,
            offset:
                const Offset(0, 7),
          ),
        ],
      ),

      child: TextField(
        controller: controller,

        textInputAction:
            TextInputAction.search,

        onSubmitted: onSearch,

        cursorColor: accentColor,

        style: TextStyle(
          color: isDark
              ? Colors.white
              : const Color(0xff17251E),
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),

        decoration: InputDecoration(
          border: InputBorder.none,

          hintText: hintText,

          hintStyle: TextStyle(
            color: isDark
                ? Colors.white38
                : const Color(0xff78847D),
            fontSize: 14,
            fontWeight:
                FontWeight.w500,
          ),

          prefixIcon: Padding(
            padding:
                const EdgeInsetsDirectional.only(
              start: 15,
              end: 5,
            ),

            child: Icon(
              Icons.search_rounded,
              color: isDark
                  ? Colors.white70
                  : const Color(0xff617069),
              size: 27,
            ),
          ),

          suffixIcon: Padding(
            padding:
                const EdgeInsetsDirectional.only(
              top: 7,
              bottom: 7,
              end: 7,
            ),

            child: Material(
              color: Colors.transparent,

              child: InkWell(
                onTap: () =>
                    onSearch(
                  controller.text,
                ),

                borderRadius:
                    BorderRadius.circular(
                  17,
                ),

                child: Container(
                  width: 44,
                  height: 44,

                  decoration:
                      BoxDecoration(
                    color: isDark
                        ? accentColor
                        : const Color(
                            0xffE7F5EC,
                          ),

                    borderRadius:
                        BorderRadius.circular(
                      17,
                    ),
                  ),

                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: isDark
                        ? const Color(
                            0xff092015,
                          )
                        : accentColor,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),

          prefixIconConstraints:
              const BoxConstraints(
            minWidth: 56,
            minHeight: 58,
          ),

          suffixIconConstraints:
              const BoxConstraints(
            minWidth: 51,
            minHeight: 58,
          ),

          contentPadding:
              const EdgeInsets.symmetric(
            vertical: 0,
          ),
        ),
      ),
    );
  }
}