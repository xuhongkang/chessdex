import 'dart:io';

import 'package:chessdex/engine/chess_engine.dart';
import 'package:chessdex/engine/stockfish_engine.dart';
import 'package:chessdex/engine/stockfish_ffi_engine.dart';

/// Creates the platform-appropriate shipped Stockfish engine.
ChessEngine createPracticeEngine() {
  // iOS cannot spawn helper processes from a sandboxed app; use FFI.
  // Android can use either; FFI ships in-process and avoids extract quirks.
  if (Platform.isIOS || Platform.isAndroid) {
    return StockfishFfiEngine();
  }
  return StockfishEngine();
}
