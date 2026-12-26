import 'dart:convert';

import 'package:flutter/material.dart';

import '../../common.dart';
import '../../models/file_model.dart';
import '../../models/platform_model.dart';

/// Eigene Anpassung: Lieblingsordner in der Dateiübertragung, getrennt für
/// Handy und PC (PC-Favoriten pro Gerät).
class LxFavorites {
  static String _key(bool isLocal, String peerId) =>
      isLocal ? 'lx-fav-local' : 'lx-fav-remote-$peerId';

  static List<String> load(bool isLocal, String peerId) {
    try {
      final raw = bind.mainGetLocalOption(key: _key(isLocal, peerId));
      if (raw.isEmpty) return [];
      return List<String>.from(jsonDecode(raw) as List);
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(bool isLocal, String peerId, List<String> list) =>
      bind.mainSetLocalOption(
          key: _key(isLocal, peerId), value: jsonEncode(list));

  static String name(String path) {
    final parts = path.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty);
    return parts.isEmpty ? path : Uri.decodeComponent(parts.last);
  }
}

class LxFavoritesButton extends StatelessWidget {
  final FileController controller;

  const LxFavoritesButton({Key? key, required this.controller})
      : super(key: key);

  String get peerId => gFFI.id;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Favoriten',
        icon: const Icon(Icons.star_outline),
        onPressed: () => _open(context),
      );

  void _open(BuildContext context) {
    final isLocal = controller.isLocal;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(builder: (ctx, setSheet) {
        final current = controller.directory.value.path;
        final favs = LxFavorites.load(isLocal, peerId);
        final isFav = favs.contains(current);
        Future<void> update(List<String> list) async {
          await LxFavorites.save(isLocal, peerId, list);
          setSheet(() {});
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: Text(
                    isLocal ? 'Favoriten auf dem Handy' : 'Favoriten auf dem PC',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (current.isNotEmpty)
                  ListTile(
                    leading: Icon(isFav ? Icons.star : Icons.star_outline,
                        color: Colors.amber),
                    title: Text(isFav
                        ? 'Diesen Ordner aus Favoriten entfernen'
                        : 'Diesen Ordner als Favorit merken'),
                    subtitle: Text(LxFavorites.name(current)),
                    onTap: () => update(isFav
                        ? (favs..remove(current))
                        : (favs..insert(0, current))),
                  ),
                const Divider(height: 1),
                if (favs.isEmpty)
                  const ListTile(title: Text('Noch keine Favoriten')),
                for (final path in favs)
                  ListTile(
                    leading: const Icon(Icons.folder),
                    title: Text(LxFavorites.name(path)),
                    subtitle: Text(path,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => update(favs..remove(path)),
                    ),
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      final ok = await controller.openDirectory(path);
                      if (!ok) showToast('Ordner nicht erreichbar');
                    },
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// Eigene Anpassung: Mit «Zugriff auf alle Dateien» startet die Handy-Seite
/// der Dateiübertragung im Download-Ordner statt im RustDesk-Speicher.
class LxStorage {
  static const root = '/storage/emulated/0';
  static const downloads = '$root/Download';

  static Future<bool> _allFiles({bool request = false}) async {
    try {
      return await gFFI.invokeMethodWithResult<bool>('lx_all_files', request) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Hook in FileController.onReady (Handy-Seite): liefert den Startordner.
  static Future<String> startDir(FileController local, String savedDir) async {
    if (!await _allFiles()) return savedDir;
    local.homePath = root;
    final usable = savedDir.startsWith(root) && !savedDir.startsWith('$root/Android/data');
    return usable ? savedDir : downloads;
  }

  static Future<void> openDownloads(FileController local) async {
    if (!await _allFiles(request: true)) {
      showToast('Bitte «Zugriff auf alle Dateien» erlauben, dann nochmals wählen');
      return;
    }
    local.homePath = root;
    if (await local.openDirectory(downloads, isBack: true)) {
      local.history.clear();
    } else {
      showToast('Download-Ordner nicht erreichbar');
    }
  }
}
