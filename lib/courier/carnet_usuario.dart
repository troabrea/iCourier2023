import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:image_picker/image_picker.dart';

import '../design_system/brand_foundations.dart';
import '../design_system/core_components.dart';
import '../design_system/membership_card.dart';
import '../services/courier_service.dart';
import '../services/model/login_model.dart';
import '../theme/brand_config.dart';
import '../theme/brand_tokens.dart';

class CarnetUsuario extends StatefulWidget {
  const CarnetUsuario({super.key, required this.userProfile});

  final UserProfile userProfile;

  @override
  State<CarnetUsuario> createState() => _CarnetUsuarioState();
}

class _CarnetUsuarioState extends State<CarnetUsuario> {
  final _picker = ImagePicker();
  bool _updatingPhoto = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brand;
    final config = GetIt.I<BrandConfig>();
    final profile = widget.userProfile;
    final addresses = profile.buzones.isEmpty
        ? [
            InfoBuzon(
              direccion: profile.direccionBuzon,
              nombre: 'direccion_miami'.tr(),
            ),
          ].where((address) => address.direccion.isNotEmpty).toList()
        : profile.buzones;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        BrandSpace.lg,
        BrandSpace.lg,
        BrandSpace.lg,
        BrandTabBar.height,
      ),
      children: [
        MembershipCard(
          brandName: config.name,
          assets: config.assets,
          name: profile.nombre,
          accountCode: profile.cuenta,
          branch: profile.nombreSucursal,
          photoUrl: profile.fotoPerfilUrl,
          updatingPhoto: _updatingPhoto,
          onPhoto: _updatePhoto,
        ),
        const SizedBox(height: BrandSpace.lg),
        for (final address in addresses)
          BrandCard(
            margin: const EdgeInsets.only(bottom: BrandSpace.sm),
            padding: const EdgeInsets.all(BrandSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (address.nombre.isNotEmpty) ...[
                  Text(
                    address.nombre,
                    style: tokens.body(16, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: BrandSpace.xxs),
                ],
                Text(
                  address.direccion,
                  style: tokens.body(
                    15,
                    color: tokens.readableMuted(tokens.surface),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                BrandOutlineButton(
                  label: 'copiar_direccion'.tr(),
                  icon: Icon(Icons.copy_outlined, size: 18, color: tokens.text),
                  onPressed: () => _copy(address.direccion),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('copiar'.tr())),
    );
  }

  Future<void> _updatePhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) {
      return;
    }
    setState(() => _updatingPhoto = true);
    await GetIt.I<CourierService>().updateProfilePhoto(file);
    final profile = await GetIt.I<CourierService>().getUserProfile();
    if (!mounted) {
      return;
    }
    setState(() {
      widget.userProfile.fotoPerfilUrl = profile.fotoPerfilUrl;
      _updatingPhoto = false;
    });
  }
}
