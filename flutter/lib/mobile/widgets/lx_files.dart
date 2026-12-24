import 'dart:async';

import 'package:flutter/material.dart';

import '../../common.dart';
import '../pages/file_manager_page.dart';

/// Eigene Anpassung: Dateiübertragung aus der laufenden Fernsteuerung öffnen.
///
/// Auf dem Handy gibt es nur eine Sitzung gleichzeitig. Darum wird die
/// Fernsteuerung geschlossen, danach die Dateiübertragung geöffnet und beim
/// Verlassen wieder mit dem PC verbunden.
class LxFiles {
  static String? _pendingId;

  static void openFor(String id) {
    _pendingId = id;
    closeConnection();
  }

  /// Wird am Ende von RemotePage.dispose() aufgerufen, wenn die Sitzung zu ist.
  static Future<void> afterRemoteClosed() async {
    final id = _pendingId;
    _pendingId = null;
    final context = globalKey.currentContext;
    if (id == null || context == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FileManagerPage(id: id)),
    );
    // Warten, bis die Dateiübertragung ganz geschlossen ist.
    for (var i = 0; i < 50 && gFFI.id.isNotEmpty; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await Future.delayed(const Duration(milliseconds: 200));
    final again = globalKey.currentContext;
    if (again != null) connect(again, id);
  }
}
