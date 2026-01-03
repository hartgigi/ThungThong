import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/menu_model.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';

class EditMenuScreen extends StatefulWidget {
  final MenuModel menu;

  const EditMenuScreen({super.key, required this.menu});

  @override
  State<EditMenuScreen> createState() => _EditMenuScreenState();
}

class _EditMenuScreenState extends State<EditMenuScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _categoryController;
  File? _imageFile;
  String? _currentImageUrl;
  bool _isLoading = false;
  late bool _isAvailable;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.menu.name);
    _descriptionController = TextEditingController(
      text: widget.menu.description ?? '',
    );
    _priceController = TextEditingController(
      text: widget.menu.price.toString(),
    );
    _categoryController = TextEditingController(
      text: widget.menu.category ?? '',
    );
    _currentImageUrl = widget.menu.imageUrl;
    _isAvailable = widget.menu.isAvailable;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _currentImageUrl = null;
      });
    }
  }

  Future<void> _updateMenu() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final user = authProvider.user;

        if (user?.restaurantId == null) {
          throw Exception('กรุณาตั้งค่าร้านก่อน');
        }

        String? imageUrl = _currentImageUrl;

        if (_imageFile != null) {
          try {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Text('กำลังอัปโหลดรูปภาพ...'),
                    ],
                  ),
                  duration: Duration(seconds: 30),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
              );
            }
            imageUrl = await DatabaseService().uploadMenuImage(
              _imageFile!,
              widget.menu.id,
            );
            if (mounted) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'อัปโหลดรูปภาพไม่สำเร็จ: ${e.toString().replaceAll('Exception: ', '')}',
                  ),
                  duration: const Duration(seconds: 5),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
              );
            }
            imageUrl = _currentImageUrl;
          }
        }

        final updatedMenu = MenuModel(
          id: widget.menu.id,
          restaurantId: widget.menu.restaurantId,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          price: double.parse(_priceController.text.trim()),
          imageUrl: imageUrl,
          category: _categoryController.text.trim().isEmpty
              ? null
              : _categoryController.text.trim(),
          isAvailable: _isAvailable,
          createdAt: widget.menu.createdAt,
        );

        await DatabaseService().updateMenu(updatedMenu);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('อัปเดตเมนูสำเร็จ'),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(title: 'แก้ไขเมนู'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppleTheme.spacingM),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image Picker
              AppleCard(
                padding: EdgeInsets.zero,
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: AppleTheme.tertiarySystemBackground,
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                    child: _imageFile != null
                        ? Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppleTheme.radiusM,
                                ),
                                child: Image.file(
                                  _imageFile!,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                bottom: AppleTheme.spacingS,
                                right: AppleTheme.spacingS,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppleTheme.spacingM,
                                    vertical: AppleTheme.spacingS,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.edit_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(
                                        width: AppleTheme.spacingXS,
                                      ),
                                      Text(
                                        'เปลี่ยนรูป',
                                        style: AppleTheme.caption1.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : _currentImageUrl != null
                        ? Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppleTheme.radiusM,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: _currentImageUrl!,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                  errorWidget: (context, url, error) => Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_photo_alternate_rounded,
                                        size: 64,
                                        color: AppleTheme.tertiaryLabel,
                                      ),
                                      const SizedBox(
                                        height: AppleTheme.spacingS,
                                      ),
                                      Text(
                                        'คลิกเพื่อเลือกรูปภาพ',
                                        style: AppleTheme.body.copyWith(
                                          color: AppleTheme.secondaryLabel,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: AppleTheme.spacingS,
                                right: AppleTheme.spacingS,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppleTheme.spacingM,
                                    vertical: AppleTheme.spacingS,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.edit_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(
                                        width: AppleTheme.spacingXS,
                                      ),
                                      Text(
                                        'เปลี่ยนรูป',
                                        style: AppleTheme.caption1.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_rounded,
                                size: 64,
                                color: AppleTheme.tertiaryLabel,
                              ),
                              const SizedBox(height: AppleTheme.spacingS),
                              Text(
                                'คลิกเพื่อเลือกรูปภาพ',
                                style: AppleTheme.body.copyWith(
                                  color: AppleTheme.secondaryLabel,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: AppleTheme.spacingL),
              // Menu Name
              TextFormField(
                controller: _nameController,
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'ชื่อเมนู *',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.restaurant_rounded,
                    color: AppleTheme.posAccent,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppleTheme.spacingM,
                    vertical: AppleTheme.spacingM,
                  ),
                  filled: true,
                  fillColor: AppleTheme.instagramWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกชื่อเมนู';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppleTheme.spacingL),
              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'รายละเอียด',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.description_rounded,
                    color: AppleTheme.posAccent,
                  ),
                  contentPadding: const EdgeInsets.all(AppleTheme.spacingM),
                  filled: true,
                  fillColor: AppleTheme.instagramWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppleTheme.spacingL),
              // Price
              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'ราคา (บาท) *',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.attach_money_rounded,
                    color: AppleTheme.posAccent,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppleTheme.spacingM,
                    vertical: AppleTheme.spacingM,
                  ),
                  filled: true,
                  fillColor: AppleTheme.instagramWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกราคา';
                  }
                  if (double.tryParse(value) == null) {
                    return 'กรุณากรอกตัวเลข';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppleTheme.spacingL),
              // Category
              TextFormField(
                controller: _categoryController,
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'หมวดหมู่',
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  hintText: 'เช่น อาหารจานเดียว, เครื่องดื่ม, ของหวาน',
                  hintStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.tertiaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.category_rounded,
                    color: AppleTheme.posAccent,
                  ),
                  helperText: 'ลูกค้าจะสามารถกรองเมนูตามหมวดหมู่นี้ได้',
                  helperStyle: AppleTheme.caption1.copyWith(
                    color: AppleTheme.tertiaryLabel,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppleTheme.spacingM,
                    vertical: AppleTheme.spacingM,
                  ),
                  filled: true,
                  fillColor: AppleTheme.instagramWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    borderSide: BorderSide(
                      color: AppleTheme.posAccent,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppleTheme.spacingL),
              // Availability Switch
              AppleCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppleTheme.spacingM,
                  vertical: AppleTheme.spacingS,
                ),
                child: SwitchListTile(
                  title: Text(
                    'พร้อมจำหน่าย',
                    style: AppleTheme.headline.copyWith(
                      color: AppleTheme.label,
                    ),
                  ),
                  value: _isAvailable,
                  activeColor: AppleTheme.posAccent,
                  onChanged: (value) {
                    setState(() {
                      _isAvailable = value;
                    });
                  },
                ),
              ),
              const SizedBox(height: AppleTheme.spacingXL),
              // Submit Button
              ElevatedButton(
                onPressed: _isLoading ? null : _updateMenu,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppleTheme.posAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: AppleTheme.spacingM,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Text(
                        'บันทึกการแก้ไข',
                        style: AppleTheme.headline.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              const SizedBox(height: AppleTheme.spacingM),
            ],
          ),
        ),
      ),
    );
  }
}
