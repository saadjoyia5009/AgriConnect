import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/crop_model.dart';
import '../../providers/crop_provider.dart';
import '../../providers/language_provider.dart';
import '../../widgets/crop_form/crop_photo_editor.dart';
import '../../services/crop_service.dart';
import '../../utils/crop_photo_error.dart';
import '../../widgets/crop_form/crop_submit_button.dart';
import '../../widgets/crop_form/edit_crop_form_card.dart';

class EditCropScreen extends StatefulWidget {
  const EditCropScreen({super.key});

  @override
  State<EditCropScreen> createState() => _EditCropScreenState();
}

class _EditCropScreenState extends State<EditCropScreen> {
  static const Color darkGreen = Color(0xff075739);

  late final TextEditingController cropNameController;
  late final TextEditingController quantityController;
  late final TextEditingController priceController;
  late final TextEditingController locationController;
  late final TextEditingController descriptionController;

  bool _photosBlocked = false;
  bool _pickingCover = false;
  XFile? selectedImage;
  Uint8List? selectedImageBytes;
  String get currentImageUrl => originalCrop.imageUrl;

  late String selectedCategory;
  late String selectedStatus;
  late CropModel originalCrop;

  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is! CropModel) {
        throw StateError('EditCropScreen requires a CropModel route argument.');
      }

      originalCrop = args;
      cropNameController = TextEditingController(text: args.name);
      quantityController = TextEditingController(text: args.quantity);
      priceController = TextEditingController(text: args.price);

      locationController = TextEditingController(text: args.location);
      descriptionController = TextEditingController(text: args.description);
      selectedCategory = args.category;
      selectedStatus = args.status;
      _isInitialized = true;
    }
  }

  @override
  void dispose() {
    cropNameController.dispose();
    quantityController.dispose();
    priceController.dispose();
    locationController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_photosBlocked || _pickingCover || context.read<CropProvider>().isSubmitting) return;
    setState(() => _pickingCover = true);
    try {
      // Replacing an existing cover does not increase the total photo count.
      CropService.validatePhotoCount(originalCrop.displayImages.length,
        originalCrop.imageUrl.isEmpty ? 1 : 0);
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 1920,
      );
      if (image == null) return;
      final bytes = await CropService.readCropImage(image);
      if (!mounted) return;
      setState(() { selectedImage = image; selectedImageBytes = bytes; });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(cropPhotoError(error, context.read<LanguageProvider>())),
      ));
    } finally {
      if (mounted) setState(() => _pickingCover = false);
    }
  }

  Future<void> _saveChanges() async {
    if (_photosBlocked || _pickingCover || context.read<CropProvider>().isSubmitting) return;
    final lang = context.read<LanguageProvider>();

    if (cropNameController.text.trim().isEmpty ||
        quantityController.text.trim().isEmpty ||
        priceController.text.trim().isEmpty ||
        locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(lang.t("pleaseFillRequiredFields"))),
      );
      return;
    }

    final updatedCrop = originalCrop.copyWith(
      name: cropNameController.text.trim(),
      quantity: quantityController.text.trim(),
      price: priceController.text.trim(),
      category: selectedCategory,
      status: selectedStatus,
      location: locationController.text.trim(),
      description: descriptionController.text.trim(),
    );

    final success = await context.read<CropProvider>().updateCrop(
      updatedCrop,
      originalCrop: originalCrop,
      imageFile: selectedImage,
      imageBytes: selectedImageBytes,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? lang.t("cropUpdatedSuccessfully")
              : (context.read<CropProvider>().errorMessage ?? lang.t("failedUpdateCrop")).replaceFirst('Exception: ', ''),
        ),
        backgroundColor: success ? darkGreen : Colors.red,
      ),
    );

    if (success) {
      Navigator.pushReplacementNamed(context, '/myCrops');
    }
  }

  @override
  Widget build(BuildContext context) {
    final submitting = context.watch<CropProvider>().isSubmitting;
    final isSubmitting = submitting || _photosBlocked || _pickingCover;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(isSubmitting),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _imageHeader(),
                    if (_pickingCover) const LinearProgressIndicator(),
                    if (selectedImage != null) Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(children: [
                        Text(context.watch<LanguageProvider>().t('cropPhotosCoverPending')),
                        TextButton(
                          onPressed: submitting ? null : () => setState(() {
                            selectedImage = null;
                            selectedImageBytes = null;
                          }),
                          child: Text(context.watch<LanguageProvider>().t('cropPhotosDiscard')),
                        ),
                      ]),
                    ),
                    CropPhotoEditor(
                      crop: originalCrop,
                      disabled: submitting || _pickingCover || selectedImage != null,
                      onBlockedChanged: (blocked) {
                        if (mounted) setState(() => _photosBlocked = blocked);
                      },
                      onChanged: (crop) {
                        // Refresh the snapshot while keeping unsaved form text.
                        setState(() => originalCrop = originalCrop.copyWith(
                          images: crop.images, imageUrl: crop.imageUrl,
                        ));
                        context.read<CropProvider>().cachePhotoCrop(crop);
                      },
                    ),
                    Transform.translate(
                      offset: const Offset(0, -18),
                      child: EditCropFormCard(
                        isSubmitting: isSubmitting,
                        cropNameController: cropNameController,
                        quantityController: quantityController,
                        priceController: priceController,
                        locationController: locationController,
                        descriptionController: descriptionController,
                        selectedCategory: selectedCategory,
                        selectedStatus: selectedStatus,
                        onCategoryChanged: (value) {
                          setState(() => selectedCategory = value!);
                        },
                        onStatusChanged: (value) {
                          setState(() => selectedStatus = value!);
                        },
                      ),
                    ),
                    const SizedBox(height: 70),
                  ],
                ),
              ),
            ),
            _bottomSaveSection(submitting),
          ],
        ),
      ),
    );
  }

  Widget _topBar(bool isSubmitting) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.watch<LanguageProvider>();

    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      color: Theme.of(context).cardColor,
      child: Row(
        children: [
          GestureDetector(
            onTap: isSubmitting ? null : () => Navigator.pop(context),
            child: Icon(
              Icons.arrow_back,
              color: isDark ? Colors.white : darkGreen,
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                lang.t("editCropListing"),
                style: TextStyle(
                  color: isDark ? Colors.white : darkGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const Icon(Icons.delete_outline, color: Colors.red),
        ],
      ),
    );
  }

  Widget _imageHeader() {
    final lang = context.watch<LanguageProvider>();

    return Stack(
      alignment: Alignment.center,
      children: [
        selectedImageBytes != null
            ? Image.memory(
                selectedImageBytes!,
                height: 250,
                width: double.infinity,
                fit: BoxFit.cover,
              )
            : currentImageUrl.isNotEmpty
            ? Image.network(
                currentImageUrl,
                height: 250,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 250,
                  width: double.infinity,
                  color: Colors.grey.shade300,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.image_outlined,
                    size: 60,
                    color: Colors.grey,
                  ),
                ),
              )
            : Container(
                height: 250,
                width: double.infinity,
                color: Colors.grey.shade300,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.image_outlined,
                  size: 60,
                  color: Colors.grey,
                ),
              ),
        Container(height: 250, color: Colors.black.withOpacity(0.15)),
        ElevatedButton.icon(
          onPressed: _photosBlocked || _pickingCover || context.watch<CropProvider>().isSubmitting ? null : _pickImage,
          icon: const Icon(Icons.camera_alt, size: 18),
          label: Text(lang.t("changePhoto")),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: darkGreen,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bottomSaveSection(bool isSubmitting) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.watch<LanguageProvider>();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          CropSubmitButton(
            isSubmitting: isSubmitting,
            title: lang.t("saveChanges"),
            loadingTitle: lang.t("savingChanges"),
            icon: Icons.save_outlined,
            borderRadius: 28,
            onPressed: _photosBlocked || _pickingCover ? null : _saveChanges,
          ),
          const SizedBox(height: 8),
          Text(
            lang.t("saveListingTerms"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white60 : const Color(0xff333333),
            ),
          ),
        ],
      ),
    );
  }
}
