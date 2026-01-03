import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/stock_item_model.dart';
import '../../models/menu_model.dart';
import '../../services/unit_converter.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';

class AddEditStockScreen extends StatefulWidget {
  final StockItem? stockItem;

  const AddEditStockScreen({super.key, this.stockItem});

  @override
  State<AddEditStockScreen> createState() => _AddEditStockScreenState();
}

class _AddEditStockScreenState extends State<AddEditStockScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _currentQuantityController = TextEditingController();
  final _minQuantityController = TextEditingController();
  final _pricePerUnitController = TextEditingController();
  final _categoryController = TextEditingController();
  final _servingUnitsPerDishController = TextEditingController();

  String _selectedUnit = 'ชิ้น';
  String? _selectedServingUnit; // หน่วยของ servingUnitsPerDish
  String? _selectedMinQuantityUnit; // หน่วยของ minQuantity
  bool _isLoading = false;
  bool _isEditing = false;
  String? _selectedMenuId;
  List<MenuModel> _menus = [];
  bool _isLoadingMenus = false;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.stockItem != null;
    if (_isEditing && widget.stockItem != null) {
      final stock = widget.stockItem!;
      _nameController.text = stock.name;
      _descriptionController.text = stock.description;
      _currentQuantityController.text = stock.currentQuantity.toStringAsFixed(
        2,
      );
      _minQuantityController.text = stock.minQuantity.toStringAsFixed(2);
      _pricePerUnitController.text =
          stock.pricePerUnit?.toStringAsFixed(2) ?? '';
      _categoryController.text = stock.category ?? '';
      _servingUnitsPerDishController.text =
          stock.servingUnitsPerDish?.toStringAsFixed(2) ?? '';
      _selectedUnit = stock.unit;
      _selectedServingUnit = stock.servingUnitsPerDishUnit ?? stock.unit;
      _selectedMinQuantityUnit =
          stock.unit; // minQuantity ใช้หน่วยเดียวกับ currentQuantity
      _selectedMenuId = stock.menuId;
    }
    _loadMenus();
  }

  Future<void> _loadMenus() async {
    setState(() {
      _isLoadingMenus = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;

      if (user?.restaurantId != null) {
        final menus = await DatabaseService().getMenusByRestaurant(
          user!.restaurantId!,
        );
        setState(() {
          _menus = menus;
        });
      }
    } catch (e) {
      debugPrint('Error loading menus: $e');
    } finally {
      setState(() {
        _isLoadingMenus = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _currentQuantityController.dispose();
    _minQuantityController.dispose();
    _pricePerUnitController.dispose();
    _categoryController.dispose();
    _servingUnitsPerDishController.dispose();
    super.dispose();
  }

  // แปลง minQuantity จากหน่วยที่เลือกเป็นหน่วยของ stock
  double _convertMinQuantityToStockUnit(
    double minQuantity,
    String fromUnit,
    String toUnit,
  ) {
    if (fromUnit == toUnit) {
      return minQuantity;
    }
    if (UnitConverter.canConvert(fromUnit, toUnit)) {
      return UnitConverter.convert(minQuantity, fromUnit, toUnit);
    }
    // ถ้าแปลงไม่ได้ ให้ใช้ค่าเดิม (อาจเกิด error ภายหลัง)
    return minQuantity;
  }

  Future<void> _saveStock() async {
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

        // ตรวจสอบว่ามีเมนูที่เลือกหรือไม่
        if (_selectedMenuId == null || _selectedMenuId!.isEmpty) {
          throw Exception('กรุณาเลือกเมนูที่ต้องการเพิ่มสต๊อก');
        }

        // ตรวจสอบว่าเมนูที่เลือกมีอยู่จริงหรือไม่
        final selectedMenu = _menus.firstWhere(
          (menu) => menu.id == _selectedMenuId,
          orElse: () => throw Exception('ไม่พบเมนูที่เลือก กรุณาเลือกเมนูใหม่'),
        );

        // ตรวจสอบว่าชื่อ stock ตรงกับชื่อเมนูหรือไม่ (หรือใช้ชื่อที่เกี่ยวข้อง)
        final stockName = _nameController.text.trim();
        final menuName = selectedMenu.name.trim();

        // ตรวจสอบว่าหมวดหมู่ตรงกันหรือไม่ (ถ้ามี)
        final stockCategory = _categoryController.text.trim();
        final menuCategory = selectedMenu.category?.trim() ?? '';

        // ตรวจสอบความสอดคล้องระหว่าง stock และ menu
        // ถ้าชื่อไม่ตรงกันและหมวดหมู่ไม่ตรงกัน แจ้งเตือน
        if (stockName.toLowerCase() != menuName.toLowerCase() &&
            (stockCategory.isEmpty ||
                menuCategory.isEmpty ||
                stockCategory.toLowerCase() != menuCategory.toLowerCase())) {
          throw Exception(
            'ไม่พบเมนูที่ตรงกับข้อมูลที่กรอก\n'
            'กรุณาตรวจสอบ:\n'
            '- ชื่อ: $stockName ต้องตรงกับชื่อเมนู: $menuName\n'
            '- หมวดหมู่: ${stockCategory.isEmpty ? "ไม่ระบุ" : stockCategory} ต้องตรงกับหมวดหมู่เมนู: ${menuCategory.isEmpty ? "ไม่ระบุ" : menuCategory}',
          );
        }

        final now = DateTime.now();
        final stockItem = StockItem(
          id: _isEditing ? widget.stockItem!.id : const Uuid().v4(),
          restaurantId: user!.restaurantId!,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          currentQuantity: double.parse(_currentQuantityController.text.trim()),
          minQuantity: _convertMinQuantityToStockUnit(
            double.parse(_minQuantityController.text.trim()),
            _selectedMinQuantityUnit ?? _selectedUnit,
            _selectedUnit,
          ),
          unit: _selectedUnit,
          pricePerUnit: _pricePerUnitController.text.trim().isNotEmpty
              ? double.parse(_pricePerUnitController.text.trim())
              : null,
          category: _categoryController.text.trim().isNotEmpty
              ? _categoryController.text.trim()
              : null,
          servingUnitsPerDish:
              _servingUnitsPerDishController.text.trim().isNotEmpty
              ? double.parse(_servingUnitsPerDishController.text.trim())
              : null,
          servingUnitsPerDishUnit:
              _servingUnitsPerDishController.text.trim().isNotEmpty
              ? (_selectedServingUnit ?? _selectedUnit)
              : null,
          menuId: _selectedMenuId,
          menuName: selectedMenu.name,
          createdAt: _isEditing ? widget.stockItem!.createdAt : now,
          updatedAt: now,
        );

        if (_isEditing) {
          await DatabaseService().updateStockItem(stockItem);
        } else {
          await DatabaseService().createStockItem(stockItem);
        }

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _isEditing ? 'อัปเดตสต๊อกสำเร็จ' : 'เพิ่มสต๊อกสำเร็จ',
              ),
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
      appBar: BlurAppBar(title: _isEditing ? 'แก้ไขสต๊อก' : 'เพิ่มสต๊อกใหม่'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppleTheme.spacingM),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Menu Selection
              if (_isLoadingMenus)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppleTheme.spacingL),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  value: _selectedMenuId,
                  decoration: InputDecoration(
                    labelText: 'เลือกเมนู *',
                    labelStyle: AppleTheme.subheadline.copyWith(
                      color: AppleTheme.secondaryLabel,
                    ),
                    helperText: 'กรุณาเลือกเมนูที่ต้องการเพิ่มสต๊อก',
                    helperStyle: AppleTheme.caption1.copyWith(
                      color: AppleTheme.tertiaryLabel,
                    ),
                    prefixIcon: Icon(
                      Icons.restaurant_menu_rounded,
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
                  items: _menus.map((menu) {
                    return DropdownMenuItem<String>(
                      value: menu.id,
                      child: Text(
                        menu.category != null
                            ? '${menu.name} (${menu.category})'
                            : menu.name,
                        style: AppleTheme.body.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedMenuId = value;
                      if (value != null) {
                        final selectedMenu = _menus.firstWhere(
                          (menu) => menu.id == value,
                        );
                        // อัปเดตชื่อและหมวดหมู่ให้ตรงกับเมนูที่เลือก
                        _nameController.text = selectedMenu.name;
                        _categoryController.text = selectedMenu.category ?? '';
                      }
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'กรุณาเลือกเมนู';
                    }
                    return null;
                  },
                ),
              const SizedBox(height: AppleTheme.spacingL),

              // Name (auto-filled from menu selection)
              TextFormField(
                controller: _nameController,
                readOnly: true, // ไม่ให้แก้ไข เพราะมาจากเมนู
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'ชื่อสินค้า *',
                  helperText: 'ชื่อจะถูกตั้งค่าตามเมนูที่เลือก',
                  helperStyle: AppleTheme.caption1.copyWith(
                    color: AppleTheme.tertiaryLabel,
                  ),
                  labelStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.inventory_2_rounded,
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
                    return 'กรุณากรอกชื่อสินค้า';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppleTheme.spacingL),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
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

              // Current Quantity & Unit
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _currentQuantityController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,2}'),
                        ),
                      ],
                      style: AppleTheme.body.copyWith(color: AppleTheme.label),
                      decoration: InputDecoration(
                        labelText: 'จำนวนปัจจุบัน *',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        prefixIcon: Icon(
                          Icons.numbers_rounded,
                          color: AppleTheme.posAccent,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'กรุณากรอกจำนวน';
                        }
                        if (double.tryParse(value) == null) {
                          return 'กรุณากรอกตัวเลข';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedUnit,
                      decoration: InputDecoration(
                        labelText: 'หน่วย',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      items: StockUnits.units.map((unit) {
                        return DropdownMenuItem(value: unit, child: Text(unit));
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedUnit = value;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingL),

              // Min Quantity & Unit
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _minQuantityController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,2}'),
                        ),
                      ],
                      style: AppleTheme.body.copyWith(color: AppleTheme.label),
                      decoration: InputDecoration(
                        labelText: 'จำนวนขั้นต่ำ (สำหรับแจ้งเตือน) *',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        helperText:
                            'ระบบจะแจ้งเตือนเมื่อจำนวนต่ำกว่าหรือเท่ากับจำนวนนี้',
                        helperStyle: AppleTheme.caption1.copyWith(
                          color: AppleTheme.tertiaryLabel,
                        ),
                        prefixIcon: Icon(
                          Icons.warning_amber_rounded,
                          color: AppleTheme.posAccent,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'กรุณากรอกจำนวนขั้นต่ำ';
                        }
                        if (double.tryParse(value) == null) {
                          return 'กรุณากรอกตัวเลข';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedMinQuantityUnit ?? _selectedUnit,
                      decoration: InputDecoration(
                        labelText: 'หน่วย',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      items: StockUnits.units.map((unit) {
                        return DropdownMenuItem(value: unit, child: Text(unit));
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedMinQuantityUnit = value;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingL),

              // Price Per Unit
              TextFormField(
                controller: _pricePerUnitController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                style: AppleTheme.body.copyWith(color: AppleTheme.label),
                decoration: InputDecoration(
                  labelText: 'ราคาต่อหน่วย (บาท)',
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
                  if (value != null && value.isNotEmpty) {
                    if (double.tryParse(value) == null) {
                      return 'กรุณากรอกตัวเลข';
                    }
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
                  hintText: 'เช่น วัตถุดิบ, เครื่องดื่ม, ของใช้',
                  hintStyle: AppleTheme.subheadline.copyWith(
                    color: AppleTheme.tertiaryLabel,
                  ),
                  prefixIcon: Icon(
                    Icons.category_rounded,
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
              ),
              const SizedBox(height: AppleTheme.spacingL),

              // Serving Units Per Dish & Unit
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _servingUnitsPerDishController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,2}'),
                        ),
                      ],
                      style: AppleTheme.body.copyWith(color: AppleTheme.label),
                      decoration: InputDecoration(
                        labelText: 'จำนวนหน่วยต่อจานที่จัดเสริฟ์',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        helperText:
                            'ตัวอย่าง: 1 จานใช้เนื้อหมู 150 กรัม, กรอก 150',
                        helperStyle: AppleTheme.caption1.copyWith(
                          color: AppleTheme.tertiaryLabel,
                        ),
                        prefixIcon: Icon(
                          Icons.restaurant_menu_rounded,
                          color: AppleTheme.posAccent,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (double.tryParse(value) == null) {
                            return 'กรุณากรอกตัวเลข';
                          }
                          final parsed = double.parse(value);
                          if (parsed <= 0) {
                            return 'กรุณากรอกตัวเลขที่มากกว่า 0';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppleTheme.spacingM),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedServingUnit ?? _selectedUnit,
                      decoration: InputDecoration(
                        labelText: 'หน่วย',
                        labelStyle: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingM,
                        ),
                        filled: true,
                        fillColor: AppleTheme.instagramWhite,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccentLight.withOpacity(0.5),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2,
                          ),
                        ),
                      ),
                      items: StockUnits.units.map((unit) {
                        return DropdownMenuItem(value: unit, child: Text(unit));
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedServingUnit = value;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingXL),

              // Save Button
              ElevatedButton(
                onPressed: _isLoading ? null : _saveStock,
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
                        _isEditing ? 'บันทึก' : 'เพิ่มสต๊อก',
                        style: AppleTheme.headline.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
              if (_isEditing) ...[
                const SizedBox(height: AppleTheme.spacingM),
                OutlinedButton(
                  onPressed: _isLoading
                      ? null
                      : () async {
                          if (!mounted) return;
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);

                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('ยืนยันการลบ'),
                              content: Text(
                                'คุณต้องการลบ ${widget.stockItem?.name ?? ''} หรือไม่?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: const Text('ยกเลิก'),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppleTheme.systemRed,
                                  ),
                                  child: const Text('ลบ'),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true) {
                            if (!mounted) return;
                            try {
                              await DatabaseService().deleteStockItem(
                                widget.stockItem!.id,
                              );
                              if (!mounted) return;
                              navigator.pop();
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: const Text('ลบสต๊อกสำเร็จ'),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.toString().replaceAll('Exception: ', ''),
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppleTheme.systemRed,
                    side: BorderSide(color: AppleTheme.systemRed),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppleTheme.spacingM,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                  child: const Text('ลบสต๊อก'),
                ),
              ],
              const SizedBox(height: AppleTheme.spacingM),
            ],
          ),
        ),
      ),
    );
  }
}
