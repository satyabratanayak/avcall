import 'package:flutter/material.dart';

/// Single source of truth for every color used in the app.
class HipsterColors {
  HipsterColors._();

  // Core brand
  static const black      = Color(0xFF000000);
  static const deepTeal   = Color(0xFF001817);
  static const teal       = Color(0xFF00B1AC);

  // Backgrounds
  static const bgMint     = Color(0xFFECFFFD);
  static const bgCard     = Color(0xFFE7F5F5);
  static const bgWhite    = Color(0xFFFFFFFF);

  // Text
  static const textPrimary   = Color(0xFF001817);
  static const textSecondary = Color(0xFF6B7D7C);
  static const textMuted     = Color(0xFF9FA5AC);
  static const textOnDark    = Color(0xFFFFFFFF);

  // Semantic states
  static const success   = Color(0xFF00B1AC);
  static const warning   = Color(0xFFFFB347);
  static const error     = Color(0xFFE05C5C);
  static const reconnect = Color(0xFFFF8C42);

  // Call state indicator colors
  static const stateIdle         = Color(0xFF9FA5AC);
  static const stateJoining      = Color(0xFFFFB347);
  static const stateConnected    = Color(0xFF00B1AC);
  static const stateReconnecting = Color(0xFFFF8C42);
  static const stateDisconnected = Color(0xFFE05C5C);
  static const stateFailed       = Color(0xFFE05C5C);
}
