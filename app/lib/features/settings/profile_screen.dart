import '../../core/app_log.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/cloud/drive_sync.dart';
import '../../core/storage/prefs_store.dart';
import '../../app/l10n/strings_ui.dart';

/// Foydalanuvchi profili (faqat shu telefonda saqlanadi).
class ProfileData {
  final String name;
  final String surname;
  final String avatarPath;
  const ProfileData({this.name = '', this.surname = '', this.avatarPath = ''});

  ProfileData copyWith({String? name, String? surname, String? avatarPath}) => ProfileData(
        name: name ?? this.name,
        surname: surname ?? this.surname,
        avatarPath: avatarPath ?? this.avatarPath,
      );

  String get fullName => '$name $surname'.trim();
}

class ProfileNotifier extends StateNotifier<ProfileData> {
  final PrefsStore _prefs;
  ProfileNotifier(this._prefs)
      : super(ProfileData(
          name: _prefs.getString(PrefsKeys.pName) ?? '',
          surname: _prefs.getString(PrefsKeys.pSurname) ?? '',
          avatarPath: _prefs.getString(PrefsKeys.pAvatar) ?? '',
        ));

  Future<void> setNames(String name, String surname) async {
    await _prefs.setString(PrefsKeys.pName, name.trim());
    await _prefs.setString(PrefsKeys.pSurname, surname.trim());
    state = state.copyWith(name: name.trim(), surname: surname.trim());
  }

  Future<void> pickAvatar() async {
    // Galereya (Photo Picker) ochiladi — fayllar bo'limi emas
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 88,
    );
    if (f == null) return;
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/profile');
    await dir.create(recursive: true);
    final dot = f.path.lastIndexOf('.');
    final ext = dot >= 0 && f.path.length - dot <= 5 ? f.path.substring(dot) : '.jpg';
    final dest = File('${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}$ext');
    await dest.writeAsBytes(await f.readAsBytes(), flush: true);
    await _deleteOld();
    await _prefs.setString(PrefsKeys.pAvatar, dest.path);
    state = state.copyWith(avatarPath: dest.path);
  }

  Future<void> removeAvatar() async {
    await _deleteOld();
    await _prefs.remove(PrefsKeys.pAvatar);
    state = state.copyWith(avatarPath: '');
  }

  Future<void> _deleteOld() async {
    final old = state.avatarPath;
    if (old.isEmpty) return;
    try {
      final f = File(old);
      if (await f.exists()) await f.delete();
    } catch (err, stack) { AppLog.error(err, stack); }
  }
}

final profileProvider = StateNotifierProvider<ProfileNotifier, ProfileData>((ref) {
  return ProfileNotifier(ref.watch(prefsStoreProvider));
});

/// Ko'rsatiladigan ism: profil ismi → Google ismi → "Guest".
String displayNameFor(ProfileData p, DriveSyncState d) {
  if (p.fullName.isNotEmpty) return p.fullName;
  if (d.linked && d.displayName.isNotEmpty) return d.displayName;
  return 'Guest';
}

class ProfileAvatar extends StatelessWidget {
  final String path;
  final String fallbackLetter;
  final double size;
  const ProfileAvatar({super.key, required this.path, required this.fallbackLetter, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final file = path.isNotEmpty ? File(path) : null;
    final has = file != null && file.existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: t.wsel,
        border: Border.all(color: t.bd),
        image: has ? DecorationImage(image: FileImage(file), fit: BoxFit.cover) : null,
      ),
      alignment: Alignment.center,
      child: has
          ? null
          : (fallbackLetter.isEmpty
              ? Icon(Icons.person_rounded, color: t.ac, size: size * 0.55)
              : Text(
                  fallbackLetter,
                  style: TextStyle(color: t.ac, fontSize: size * 0.42, fontWeight: FontWeight.w800),
                )),
    );
  }
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _surname;

  @override
  void initState() {
    super.initState();
    final p = ref.read(profileProvider);
    _name = TextEditingController(text: p.name);
    _surname = TextEditingController(text: p.surname);
  }

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref.read(profileProvider.notifier).setNames(_name.text, _surname.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(UiStr.sSaqlandi)));
    Navigator.of(context).pop();
  }

  InputDecoration _dec(BuildContext c, String label) {
    final t = c.tokens;
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: t.mu),
      filled: true,
      fillColor: t.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: t.bd)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: t.bd)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final profile = ref.watch(profileProvider);
    final drive = ref.watch(driveSyncProvider);
    final shown = displayNameFor(profile, drive);
    final letter = shown == 'Guest' ? '' : shown.characters.first.toUpperCase();

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: t.tx),
        title: Text(UiStr.sProfil, style: TextStyle(color: t.tx, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Center(
            child: Column(
              children: [
                PopupMenuButton<String>(
                  enabled: profile.avatarPath.isNotEmpty,
                  tooltip: '',
                  padding: EdgeInsets.zero,
                  color: t.card,
                  elevation: 6,
                  offset: const Offset(0, 100),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: t.bd),
                  ),
                  onSelected: (v) {
                    if (v == 'remove') ref.read(profileProvider.notifier).removeAvatar();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      value: 'remove',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: t.rd),
                          const SizedBox(width: 8),
                          Text(UiStr.sOlibTashlash,
                              style: TextStyle(color: t.rd, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                  child: ProfileAvatar(path: profile.avatarPath, fallbackLetter: letter, size: 96),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () => ref.read(profileProvider.notifier).pickAvatar(),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(profile.avatarPath.isEmpty ? 'Avatar qo’yish' : 'Avatarni almashtirish'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: t.tx),
            decoration: _dec(context, 'Ism'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _surname,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(color: t.tx),
            decoration: _dec(context, 'Familiya'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.bd),
            ),
            child: Row(
              children: [
                Icon(drive.linked ? Icons.verified_user_outlined : Icons.phone_android_rounded, color: t.ac),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(UiStr.sGoogleAkkaunt, style: TextStyle(color: t.mu, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(
                        drive.linked ? drive.email : 'Ulanmagan (Guest — ma’lumot faqat telefonda)',
                        style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC5824E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _save,
            child: const Text(UiStr.sSaqlash, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
