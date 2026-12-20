import 'package:flutter/material.dart';
import '../models/pond_models.dart';
import '../services/api_service.dart';
import '../theme/hydrowatch_theme.dart';

class PondFormScreen extends StatefulWidget {
  final Pond? pond; // null = TAMBAH KOLAM, non-null = EDIT KOLAM

  const PondFormScreen({super.key, this.pond});

  bool get isEdit => pond != null;

  @override
  State<PondFormScreen> createState() => _PondFormScreenState();
}

class _PondFormScreenState extends State<PondFormScreen> {
  late final TextEditingController _namaCtrl;
  late final TextEditingController _jenisIkanCtrl;
  late final TextEditingController _jumlahIkanCtrl;
  late final TextEditingController _volumeCtrl;
  late final TextEditingController _lokasiCtrl;
  late final TextEditingController _kodeAlatCtrl;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.pond;
    _namaCtrl = TextEditingController(text: p?.namaKolam ?? '');
    _jenisIkanCtrl = TextEditingController(text: p?.jenisIkan ?? '');
    _jumlahIkanCtrl = TextEditingController(
      text: p?.jumlahIkan?.toString() ?? '',
    );
    _volumeCtrl = TextEditingController(
      text: p?.volumeM3 != null ? p!.volumeM3!.toStringAsFixed(0) : '',
    );
    _lokasiCtrl = TextEditingController(text: p?.lokasi ?? '');
    _kodeAlatCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _jenisIkanCtrl.dispose();
    _jumlahIkanCtrl.dispose();
    _volumeCtrl.dispose();
    _lokasiCtrl.dispose();
    _kodeAlatCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nama = _namaCtrl.text.trim();
    if (nama.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama Kolam wajib diisi')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final jenisIkan = _jenisIkanCtrl.text.trim().isEmpty
          ? null
          : _jenisIkanCtrl.text.trim();
      final jumlahIkan = int.tryParse(_jumlahIkanCtrl.text.trim());
      final volumeM3 = double.tryParse(_volumeCtrl.text.trim());
      final lokasi = _lokasiCtrl.text.trim().isEmpty
          ? null
          : _lokasiCtrl.text.trim();
      final kodeAlat = _kodeAlatCtrl.text.trim().isEmpty
          ? null
          : _kodeAlatCtrl.text.trim();

      if (widget.isEdit) {
        await ApiService.updatePond(
          pondId: widget.pond!.id,
          namaKolam: nama,
          jenisIkan: jenisIkan,
          jumlahIkan: jumlahIkan,
          volumeM3: volumeM3,
          lokasi: lokasi,
        );
      } else {
        await ApiService.createPond(
          namaKolam: nama,
          jenisIkan: jenisIkan,
          jumlahIkan: jumlahIkan,
          volumeM3: volumeM3,
          lokasi: lokasi,
          kodeAlat: kodeAlat,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEdit ? 'EDIT KOLAM' : 'TAMBAH KOLAM';
    final buttonText = widget.isEdit ? 'Perbarui' : 'Tambahkan';

    return Scaffold(
      backgroundColor: HydroColors.bgSoft,
      body: SingleChildScrollView(
        child: Column(
          children: [
            CurvedHeader(
              height: 165,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            HydroDropLogo(size: 32),
                            SizedBox(width: 8),
                            Text(
                              'Hydro Watch',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.menu, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _PondLabel('Nama Kolam'),
                    _PondField(
                      controller: _namaCtrl,
                      hint: widget.isEdit ? 'Kolam 1' : 'Kolam 4',
                    ),
                    const SizedBox(height: 12),
                    const _PondLabel('Jenis Ikan'),
                    _PondField(
                      controller: _jenisIkanCtrl,
                      hint: widget.isEdit ? 'Nila' : 'Arwana',
                    ),
                    const SizedBox(height: 12),
                    const _PondLabel('Jumlah Ikan'),
                    _PondField(
                      controller: _jumlahIkanCtrl,
                      hint: '100',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    const _PondLabel('Volume m³'),
                    _PondField(
                      controller: _volumeCtrl,
                      hint: '100',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    const _PondLabel('Lokasi'),
                    _PondField(
                      controller: _lokasiCtrl,
                      hint: 'Desa sebelah',
                    ),
                    if (!widget.isEdit) ...[
                      const SizedBox(height: 12),
                      const _PondLabel('Kode Alat'),
                      _PondField(
                        controller: _kodeAlatCtrl,
                        hint: '1234',
                      ),
                    ],
                    const SizedBox(height: 26),
                    SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HydroColors.ultraDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                buttonText,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PondLabel extends StatelessWidget {
  final String text;
  const _PondLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: HydroColors.ultraDark,
        ),
      ),
    );
  }
}

class _PondField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;

  const _PondField({
    required this.controller,
    required this.hint,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 13, color: HydroColors.ultraDark),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(color: HydroColors.ultraDark.withValues(alpha: 0.45)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        filled: true,
        fillColor: HydroColors.fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}