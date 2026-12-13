import 'package:flutter/material.dart';

abstract final class AppMotion {
  static const micro = Duration(milliseconds: 180);
  static const sidebar = Duration(milliseconds: 240);
  static const drawer = Duration(milliseconds: 300);
  static const feedback = Duration(milliseconds: 300);
  static const listExit = Duration(milliseconds: 250);
  static const page = Duration(milliseconds: 600);

  static Duration duration(BuildContext context, Duration value) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}
