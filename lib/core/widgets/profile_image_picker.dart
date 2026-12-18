import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// Result returned when picking or clearing a profile photo.
class PickedPhotoResult {
  const PickedPhotoResult({this.bytes, this.cleared = false});

  final Uint8List? bytes;
  final bool cleared;
}

/// Shared avatar widget that renders uploaded [bytes], network [imageUrl],
/// or falls back to [initials] / person icon.
class ProfileAvatarView extends StatelessWidget {
  const ProfileAvatarView({
    super.key,
    this.bytes,
    this.imageUrl,
    this.initials = '',
    this.radius = 26,
    this.borderColor,
  });

  final Uint8List? bytes;
  final String? imageUrl;
  final String initials;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    final hasBytes = bytes != null && bytes!.isNotEmpty;
    final hasUrl = imageUrl != null && imageUrl!.trim().isNotEmpty;

    Widget content;
    if (hasBytes) {
      content = Image.memory(
        bytes!,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    } else if (hasUrl) {
      content = Image.network(
        imageUrl!.trim(),
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    } else {
      content = _fallback();
    }

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primarySoft,
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1.5)
            : null,
      ),
      child: ClipOval(child: content),
    );
  }

  Widget _fallback() {
    final cleanInitials = initials.trim();
    if (cleanInitials.isNotEmpty) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primarySoft, Color(0xFFDCEAFE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          cleanInitials,
          style: TextStyle(
            fontSize: radius * 0.72,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      );
    }
    return Center(
      child: Icon(
        Icons.person_rounded,
        size: radius * 1.1,
        color: AppColors.primary,
      ),
    );
  }
}

/// Opens a clean modal sheet letting the user pick a photo from Gallery or Camera,
/// or remove the existing photo.
Future<PickedPhotoResult?> showProfilePhotoPickerSheet(
  BuildContext context, {
  required bool hasExistingPhoto,
}) {
  return showModalBottomSheet<PickedPhotoResult>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      Future<void> pickFrom(ImageSource source) async {
        final messenger = ScaffoldMessenger.of(context);
        final navigator = Navigator.of(sheetContext);
        try {
          final picker = ImagePicker();
          final file = await picker.pickImage(
            source: source,
            maxWidth: 900,
            maxHeight: 900,
            imageQuality: 85,
          );
          if (file == null) return;
          final data = await file.readAsBytes();
          if (navigator.mounted) {
            navigator.pop(PickedPhotoResult(bytes: data));
          }
        } catch (e) {
          if (navigator.mounted) {
            navigator.pop();
          }
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                source == ImageSource.camera
                    ? 'Camera not available on this device. Please choose from gallery.'
                    : 'Unable to pick image: $e',
              ),
            ),
          );
        }
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Upload Profile Image',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.primarySoft,
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.primary,
                  ),
                ),
                title: const Text(
                  'Choose from Gallery / Files',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Select PNG or JPG image'),
                onTap: () => pickFrom(ImageSource.gallery),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.accentGreen.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.accentGreenDark,
                  ),
                ),
                title: const Text(
                  'Take a Photo',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Capture using camera'),
                onTap: () => pickFrom(ImageSource.camera),
              ),
              if (hasExistingPhoto)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.danger.withValues(alpha: 0.1),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                    ),
                  ),
                  title: const Text(
                    'Remove Photo',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(
                    const PickedPhotoResult(cleared: true),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
