import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'database_helper.dart';

class ProfileScreen extends StatefulWidget {
  final String initialName;
  final int initialCycleLength;
  final int initialPeriodLength;
  final DateTime? initialBirthday;
  final Color accentColor;
  final String flowerName;
  final Future<void> Function({
    required String name,
    required int cycleLength,
    required int periodLength,
    DateTime? birthday,
  }) onSaveProfile;

  const ProfileScreen({
    super.key,
    required this.initialName,
    required this.initialCycleLength,
    required this.initialPeriodLength,
    required this.initialBirthday,
    required this.accentColor,
    required this.flowerName,
    required this.onSaveProfile,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController;
  late int _cycleLength;
  late int _periodLength;
  DateTime? _birthday;
  bool _isSaving = false;

  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _cycleLength = widget.initialCycleLength.clamp(21, 45);
    _periodLength = widget.initialPeriodLength.clamp(2, 12);
    _birthday = widget.initialBirthday;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1950),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: widget.accentColor,
              surface: const Color(0xFF1A1226),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _birthday = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await widget.onSaveProfile(
        name: _nameController.text.trim().isEmpty
            ? 'Kendini her zaman çok sev'
            : _nameController.text.trim(),
        cycleLength: _cycleLength,
        periodLength: _periodLength,
        birthday: _birthday,
      );
      if (mounted) {
        _showSnack('Profil tercihlerin kaydedildi.');
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePasswordDialog() async {
    final passController = TextEditingController();
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1A1226),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: widget.accentColor, width: 0.8),
              ),
              title: const Text(
                'Yeni Şifre Belirle',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              content: TextField(
                controller: passController,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Yeni Şifre (En az 6 karakter)',
                  labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                  prefixIcon: const Icon(Icons.lock_outline_rounded, color: Colors.white60),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('İptal', style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newPass = passController.text.trim();
                          if (newPass.length < 6) {
                            _showSnack('Şifren en az 6 karakter olmalı.');
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          try {
                            await _supabase.auth.updateUser(
                              UserAttributes(password: newPass),
                            );
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                            _showSnack('Şifren başarıyla güncellendi!');
                          } on AuthException catch (e) {
                            _showSnack(e.message);
                          } finally {
                            if (dialogCtx.mounted) setDialogState(() => isSaving = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.accentColor,
                    foregroundColor: const Color(0xFF140B1C),
                  ),
                  child: const Text('Güncelle'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _signOut() async {
    await DatabaseHelper.instance.clearLocalData();
    await _supabase.auth.signOut();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1226),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFFF7A90), width: 0.8),
        ),
        title: const Text(
          'Hesabı Kalıcı Olarak Sil',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        content: const Text(
          'KVKK kapsamında tüm döngü geçmişin, günlük kayıtların ve hesabın kalıcı olarak silinecek. Bu işlem geri alınamaz.',
          style: TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF7A90),
              foregroundColor: const Color(0xFF140B1C),
            ),
            child: const Text('Evet, Tümünü Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _supabase.rpc('delete_user_account');
      await DatabaseHelper.instance.clearLocalData();
      await _supabase.auth.signOut();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (_) {
      _showSnack('Hesap silinirken bir hata oluştu.');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
        ),
        backgroundColor: const Color(0xFF2D1B42),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: widget.accentColor, width: 0.8),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userEmail =
        _supabase.auth.currentUser?.email ?? 'E-posta bulunamadı';

    return Scaffold(
      backgroundColor: const Color(0xFF0D0914),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'Profil & Ayarlar',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.4),
                  radius: 1.1,
                  colors: [
                    widget.accentColor.withValues(alpha: 0.22),
                    const Color(0xFF0D0914),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Hesap Bilgisi Kartı
                    _glassBox(
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor:
                                widget.accentColor.withValues(alpha: 0.2),
                            child: Icon(
                              Icons.spa_rounded,
                              color: widget.accentColor,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _nameController.text.isEmpty
                                      ? 'Bloom & Cycle Üyesi'
                                      : _nameController.text,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  userEmail,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.accentColor
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'Aktif Tema: ${widget.flowerName}',
                                    style: TextStyle(
                                      color: widget.accentColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Kişisel & Döngü Tercihleri
                    _glassBox(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kişisel & Döngü Tercihleri',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _nameController,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Görünen İsim / Karşılama Notu',
                              labelStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              prefixIcon: const Icon(
                                Icons.edit_note_rounded,
                                color: Colors.white60,
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: widget.accentColor),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _stepperRow(
                            label: 'Ortalama Döngü Süresi',
                            valueText: '$_cycleLength Gün',
                            onDecrement: _cycleLength > 21
                                ? () => setState(() => _cycleLength--)
                                : null,
                            onIncrement: _cycleLength < 45
                                ? () => setState(() => _cycleLength++)
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _stepperRow(
                            label: 'Ortalama Regl Süresi',
                            valueText: '$_periodLength Gün',
                            onDecrement: _periodLength > 2
                                ? () => setState(() => _periodLength--)
                                : null,
                            onIncrement: _periodLength < 12
                                ? () => setState(() => _periodLength++)
                                : null,
                          ),
                          const SizedBox(height: 14),
                          InkWell(
                            onTap: _pickBirthday,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.cake_outlined,
                                    color: widget.accentColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      'Doğum Günü',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                  Text(
                                    _birthday == null
                                        ? 'Tarih Seç'
                                        : '${_birthday!.day.toString().padLeft(2, '0')}.${_birthday!.month.toString().padLeft(2, '0')}.${_birthday!.year}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _save,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.accentColor,
                                foregroundColor: const Color(0xFF140B1C),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: _isSaving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text(
                                      'Değişiklikleri Kaydet',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. Hesap & Oturum İşlemleri
                    _glassBox(
                      child: Material(
                        color: Colors.transparent,
                        child: Column(
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.lock_reset_rounded,
                                color: Colors.white70,
                              ),
                              title: const Text(
                                'Şifreyi Değiştir',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: Colors.white54,
                              ),
                              onTap: _changePasswordDialog,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.1)),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.logout_rounded,
                                color: Color(0xFFFF7A90),
                              ),
                              title: const Text(
                                'Çıkış Yap',
                                style: TextStyle(
                                  color: Color(0xFFFF7A90),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onTap: _signOut,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.1)),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.delete_forever_rounded,
                                color: Colors.redAccent,
                              ),
                              title: const Text(
                                'Hesabımı ve Tüm Verilerimi Sil',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 13.5,
                                ),
                              ),
                              onTap: _deleteAccount,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassBox({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _stepperRow({
    required String label,
    required String valueText,
    VoidCallback? onDecrement,
    VoidCallback? onIncrement,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ),
        IconButton(
          onPressed: onDecrement,
          icon: const Icon(Icons.remove_circle_outline_rounded),
          color: Colors.white70,
        ),
        SizedBox(
          width: 64,
          child: Text(
            valueText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        IconButton(
          onPressed: onIncrement,
          icon: const Icon(Icons.add_circle_outline_rounded),
          color: Colors.white70,
        ),
      ],
    );
  }
}