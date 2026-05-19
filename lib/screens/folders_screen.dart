import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/storage_service.dart';
import '../l10n/strings.dart';
import 'cloud_folder_screen.dart';
import 'folder_view_screen.dart';

class FoldersScreen extends StatefulWidget {
  const FoldersScreen({super.key});

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> with LocaleAware<FoldersScreen> {
  List<Directory> _folders = [];
  Map<String, int> _fileCounts = {};
  bool _isLoading = true;
  int _driveCount = 0;
  int _megaCount  = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    await StorageService.initFolders();
    final folders = (await StorageService.getFolders())
        .where((d) {
          final n = StorageService.basename(d.path);
          return n != 'Google Drive' && n != 'MEGA';
        })
        .toList();
    final counts = <String, int>{};
    for (final dir in folders) {
      final files = await StorageService.getFilesInDir(dir.path);
      counts[dir.path] = files.length;
    }

    // Cloud folder counts
    final root = await StorageService.getRootDir();
    int driveC = 0, megaC = 0;
    try {
      final driveDir = Directory('${root.path}/Google Drive');
      if (await driveDir.exists()) {
        driveC = driveDir.listSync().whereType<File>().length;
      }
    } catch (_) {}
    try {
      final megaDir = Directory('${root.path}/MEGA');
      if (await megaDir.exists()) {
        megaC = megaDir.listSync().whereType<File>().length;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _folders    = folders;
        _fileCounts = counts;
        _driveCount = driveC;
        _megaCount  = megaC;
        _isLoading  = false;
      });
    }
  }

  Future<void> _createFolder() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: S.textDir,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(S.newFolderTitle,
              style:
                  GoogleFonts.cairo(fontWeight: FontWeight.w800, fontSize: 18)),
          content: TextField(
            controller: ctrl,
            textDirection: S.textDir,
            autofocus: true,
            decoration: InputDecoration(
              hintText: S.folderNameHint,
              hintStyle: GoogleFonts.cairo(),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            style: GoogleFonts.cairo(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(S.cancel, style: GoogleFonts.cairo()),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE8904A),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              child: Text(S.create,
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (name != null && name.isNotEmpty) {
      await StorageService.createFolder(name);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: _load,
                      child: Container(
                        width: 45,
                        height: 45,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.refresh_rounded,
                            color: Colors.black87),
                      ),
                    ),
                    Text(
                      S.folders,
                      style: GoogleFonts.cairo(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFFE8904A)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: const Color(0xFFE8904A),
                        child: Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          child: GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: 1.1,
                            ),
                            itemCount: _folders.length + 2,
                            itemBuilder: (context, index) {
                              // First 2 slots → cloud folder cards
                              if (index == 0) {
                                return CloudFolderCard(
                                  type: CloudFolderType.drive,
                                  fileCount: _driveCount,
                                  onTap: () async {
                                    await Navigator.push(context,
                                        MaterialPageRoute(builder: (_) =>
                                            const CloudFolderScreen(
                                                type: CloudFolderType.drive)));
                                    _load();
                                  },
                                );
                              }
                              if (index == 1) {
                                return CloudFolderCard(
                                  type: CloudFolderType.mega,
                                  fileCount: _megaCount,
                                  onTap: () async {
                                    await Navigator.push(context,
                                        MaterialPageRoute(builder: (_) =>
                                            const CloudFolderScreen(
                                                type: CloudFolderType.mega)));
                                    _load();
                                  },
                                );
                              }
                              // Remaining slots → regular folders
                              final dir = _folders[index - 2];
                              final name =
                                  StorageService.basename(dir.path);
                              final count =
                                  _fileCounts[dir.path] ?? 0;
                              return _FolderCard(
                                name: name,
                                fileCount: count,
                                emoji:
                                    StorageService.folderEmojis[name] ??
                                        '📁',
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => FolderViewScreen(
                                        directory: dir,
                                        title: name,
                                        isRoot: true,
                                      ),
                                    ),
                                  );
                                  _load();
                                },
                              );
                            },
                          ),
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ElevatedButton.icon(
                  onPressed: _createFolder,
                  icon: const Icon(Icons.create_new_folder_rounded,
                      color: Colors.white),
                  label: Text(
                    S.addFolder,
                    style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE8904A),
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    elevation: 6,
                    shadowColor:
                        const Color(0xFFE8904A).withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  final String name;
  final int fileCount;
  final String emoji;
  final VoidCallback onTap;

  const _FolderCard({
    required this.name,
    required this.fileCount,
    required this.emoji,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [
            BoxShadow(
                color: Colors.orange.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        '$fileCount',
                        style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFD4873C)),
                      ),
                    ),
                  ),
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.5),
                        shape: BoxShape.circle),
                    child: Center(
                        child: Text(emoji,
                            style: const TextStyle(fontSize: 24))),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                S.folderDisplayName(name),
                style: GoogleFonts.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87),
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                '$fileCount ${S.filesUnit}',
                style:
                    GoogleFonts.cairo(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
