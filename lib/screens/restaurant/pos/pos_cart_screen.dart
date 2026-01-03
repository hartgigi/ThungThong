import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../../models/order_model.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/printer_provider.dart';
import '../../../services/database_service.dart';
import '../../../services/network_service.dart';
import '../../../services/offline_queue_service.dart';
import '../../../theme/apple_theme.dart';
import '../../../widgets/blur_app_bar.dart';
import '../../../widgets/apple_card.dart';
import '../../../widgets/apple_checkout_button.dart';

class PosCartScreen extends StatefulWidget {
  const PosCartScreen({super.key});

  @override
  State<PosCartScreen> createState() => _PosCartScreenState();
}

class _PosCartScreenState extends State<PosCartScreen> {
  final _tableNumberController = TextEditingController();
  final _numberOfPeopleController = TextEditingController(text: '1');
  OrderType _selectedOrderType = OrderType.dineIn;
  bool _isSubmitting = false;
  String? _deliveryRecipientPhone;
  String? _deliveryPlaceName;
  int? _deliveryGrillCount;
  String? _customerName;

  @override
  void dispose() {
    _tableNumberController.dispose();
    _numberOfPeopleController.dispose();
    super.dispose();
  }

  Future<void> _createOrderAndPrint() async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาเข้าสู่ระบบก่อน'),
          backgroundColor: AppleTheme.systemRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาเลือกเมนูก่อน'),
          backgroundColor: AppleTheme.systemRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Validate table number (only for dine-in)
    String tableNumber = _tableNumberController.text.trim();
    if (_selectedOrderType == OrderType.dineIn && tableNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณากรอกเลขโต๊ะ'),
          backgroundColor: AppleTheme.systemRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Validate number of people for dine-in
    int numberOfPeople;
    if (_selectedOrderType == OrderType.dineIn) {
      numberOfPeople = int.tryParse(_numberOfPeopleController.text) ?? 0;
      if (numberOfPeople < 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณากรอกจำนวนคน'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    } else {
      numberOfPeople = 1;
      // Use customer name or "POS" as table number for non-dine-in orders
      if (tableNumber.isEmpty) {
        tableNumber = _customerName ?? 'POS';
      }
    }

    // Validate delivery information
    if (_selectedOrderType == OrderType.delivery) {
      if (_deliveryRecipientPhone == null || _deliveryRecipientPhone!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณากรอกเบอร์โทรของผู้รับ'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      if (_deliveryPlaceName == null || _deliveryPlaceName!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณากรอกชื่อสถานที่'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    // Validate customer name for pickup/takeaway
    if (_selectedOrderType == OrderType.pickup ||
        _selectedOrderType == OrderType.takeaway) {
      if (_customerName == null || _customerName!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณากรอกชื่อลูกค้า'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Create a dummy table ID (since we're just using table number)
      final tableId = 'pos_${tableNumber}_${DateTime.now().millisecondsSinceEpoch}';
      final restaurantId = user!.restaurantId!;

      final orderId = const Uuid().v4();
      final order = OrderModel(
        id: orderId,
        restaurantId: restaurantId,
        tableId: tableId,
        tableNumber: tableNumber,
        customerId: null, // POS orders don't have customer ID
        items: cart.toOrderItems(),
        totalPrice: cart.totalPrice,
        numberOfPeople: 1, // Default to 1 for POS
        orderType: OrderType.dineIn,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
      );

      // Check network connection
      final networkService = NetworkService();
      final isConnected = await networkService.checkConnection();

      if (isConnected) {
        // Has network - create order directly
        try {
          await retryWithBackoff<void>(
            operation: () => withTimeout<void>(
              () => DatabaseService().createOrder(order),
              timeout: const Duration(seconds: 15),
              timeoutMessage: 'การสร้างออเดอร์ใช้เวลานานเกินไป',
            ),
            maxRetries: 3,
            initialDelay: const Duration(milliseconds: 500),
            shouldRetry: (error) {
              final errorStr = error.toString().toLowerCase();
              return errorStr.contains('network') ||
                  errorStr.contains('timeout') ||
                  errorStr.contains('unavailable');
            },
          );

          // Order created successfully - print immediately from POS to prevent duplicate printing
          // Mark as printed first to prevent auto-print system from printing again
          try {
            if (!mounted) return;
            final printerProvider = Provider.of<PrinterProvider>(context, listen: false);
            await printerProvider.attachRestaurant(restaurantId);
            
            // Wait a bit for printer provider to initialize
            await Future.delayed(const Duration(milliseconds: 300));
            
            // Print immediately and mark as printed (skipDuplicateCheck=false to prevent duplicate)
            final printResults = await printerProvider.printOrderToAllPrinters(
              order,
              skipDuplicateCheck: false, // Use duplicate check to prevent auto-print from printing again
            );
            
            if (printResults.isNotEmpty && printResults.values.any((success) => success)) {
              // Print successful
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('สร้างออเดอร์สำเร็จ! พิมพ์บิลแล้ว'),
                    backgroundColor: AppleTheme.systemGreen,
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            } else {
              // No printer or print failed - auto-print system will handle it
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('สร้างออเดอร์สำเร็จ! กำลังพิมพ์บิล...'),
                    backgroundColor: AppleTheme.systemGreen,
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            }
          } catch (e) {
            // Print error - let auto-print system handle it
            debugPrint('⚠️ [POS] Print error: $e - auto-print system will handle');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('สร้างออเดอร์สำเร็จ! กำลังพิมพ์บิล...'),
                  backgroundColor: AppleTheme.systemGreen,
                  behavior: SnackBarBehavior.floating,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          }

          // Clear cart
          cart.clear();

          // Reset table number
          _tableNumberController.clear();

          // Go back to POS screen
          if (mounted) {
            Navigator.of(context).pop();
          }
        } catch (e) {
          // If create order fails, queue it
          debugPrint('⚠️ [POS] Failed to create order directly, queueing: $e');
          await OfflineQueueService().queueOrder(order);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('สร้างออเดอร์สำเร็จ! จะส่งออเดอร์เมื่อเชื่อมต่ออินเทอร์เน็ต'),
                backgroundColor: Colors.orange,
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 3),
              ),
            );
          }

          cart.clear();
          _resetForm();

          if (mounted) {
            Navigator.of(context).pop();
          }
        }
      } else {
        // No network - queue order
        await OfflineQueueService().queueOrder(order);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('สร้างออเดอร์สำเร็จ! จะส่งออเดอร์เมื่อเชื่อมต่ออินเทอร์เน็ต'),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }

        cart.clear();
        _resetForm();
        _numberOfPeopleController.text = '1';
        _selectedOrderType = OrderType.dineIn;
        _customerName = null;
        _deliveryRecipientPhone = null;
        _deliveryPlaceName = null;
        _deliveryGrillCount = null;

        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'เกิดข้อผิดพลาดในการสร้างออเดอร์';

        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('network') || errorStr.contains('timeout')) {
          errorMessage = 'ไม่สามารถเชื่อมต่อได้ กรุณาตรวจสอบอินเทอร์เน็ต';
        } else if (errorStr.contains('unavailable')) {
          errorMessage = 'บริการไม่พร้อมใช้งานชั่วคราว กรุณาลองอีกครั้ง';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _resetForm() {
    _tableNumberController.clear();
    _numberOfPeopleController.text = '1';
    _selectedOrderType = OrderType.dineIn;
    _customerName = null;
    _deliveryRecipientPhone = null;
    _deliveryPlaceName = null;
    _deliveryGrillCount = null;
  }

  Future<void> _showCustomerNameDialog(OrderType orderType) async {
    final nameController = TextEditingController(text: _customerName ?? '');

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: AppleTheme.instagramWhite,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppleTheme.radiusXL),
            topRight: Radius.circular(AppleTheme.radiusXL),
          ),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppleTheme.spacingL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppleTheme.spacingL),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiaryLabel,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Icon(
                    Icons.directions_car_outlined,
                    color: AppleTheme.posAccent,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  Expanded(
                    child: Text(
                      'ข้อมูลมารับเอง',
                      style: AppleTheme.title3.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingXL),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'ชื่อลูกค้า',
                  hintText: 'กรอกชื่อลูกค้า',
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                autofocus: true,
                style: AppleTheme.body,
              ),
              const SizedBox(height: AppleTheme.spacingXL),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (nameController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('กรุณากรอกชื่อลูกค้า'),
                          backgroundColor: AppleTheme.systemRed,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() {
                      _selectedOrderType = orderType;
                      _customerName = nameController.text.trim();
                      _deliveryRecipientPhone = null;
                      _deliveryPlaceName = null;
                      _deliveryGrillCount = null;
                    });
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppleTheme.posAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppleTheme.spacingM,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                  child: Text(
                    'ยืนยัน',
                    style: AppleTheme.headline.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDeliveryDialog() async {
    final phoneController = TextEditingController(
      text: _deliveryRecipientPhone ?? '',
    );
    final placeController = TextEditingController(
      text: _deliveryPlaceName ?? '',
    );
    final grillCountController = TextEditingController(
      text: _deliveryGrillCount?.toString() ?? '0',
    );

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: AppleTheme.instagramWhite,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppleTheme.radiusXL),
            topRight: Radius.circular(AppleTheme.radiusXL),
          ),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppleTheme.spacingL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppleTheme.spacingL),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiaryLabel,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.delivery_dining_outlined,
                    color: AppleTheme.posAccent,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  Expanded(
                    child: Text(
                      'ข้อมูลการจัดส่ง',
                      style: AppleTheme.title3.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppleTheme.spacingXL),
              TextField(
                controller: phoneController,
                decoration: InputDecoration(
                  labelText: 'เบอร์โทรของผู้รับ',
                  hintText: 'กรอกเบอร์โทรศัพท์',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                keyboardType: TextInputType.phone,
                autofocus: true,
                style: AppleTheme.body,
              ),
              const SizedBox(height: AppleTheme.spacingM),
              TextField(
                controller: placeController,
                decoration: InputDecoration(
                  labelText: 'ชื่อสถานที่',
                  hintText: 'กรอกชื่อสถานที่หรือที่อยู่',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                maxLines: 2,
                style: AppleTheme.body,
              ),
              const SizedBox(height: AppleTheme.spacingM),
              TextField(
                controller: grillCountController,
                decoration: InputDecoration(
                  labelText: 'จำนวนเตากระทะ',
                  hintText: 'กรอกจำนวนเตากระทะ (ถ้าไม่ต้องการให้ใส่ 0)',
                  prefixIcon: const Icon(Icons.local_fire_department_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                keyboardType: TextInputType.number,
                style: AppleTheme.body,
              ),
              const SizedBox(height: AppleTheme.spacingXL),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (phoneController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('กรุณากรอกเบอร์โทรของผู้รับ'),
                          backgroundColor: AppleTheme.systemRed,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    if (placeController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('กรุณากรอกชื่อสถานที่'),
                          backgroundColor: AppleTheme.systemRed,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    final grillCount =
                        int.tryParse(grillCountController.text.trim()) ?? 0;
                    setState(() {
                      _selectedOrderType = OrderType.delivery;
                      _deliveryRecipientPhone = phoneController.text.trim();
                      _deliveryPlaceName = placeController.text.trim();
                      _deliveryGrillCount = grillCount;
                      _customerName = null;
                    });
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppleTheme.posAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppleTheme.spacingM,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                  child: Text(
                    'ยืนยัน',
                    style: AppleTheme.headline.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderTypeChip({
    required IconData icon,
    required String label,
    required OrderType type,
  }) {
    final isSelected = _selectedOrderType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (type == OrderType.pickup || type == OrderType.takeaway) {
            _showCustomerNameDialog(type);
          } else if (type == OrderType.delivery) {
            _showDeliveryDialog();
          } else {
            setState(() {
              _selectedOrderType = type;
              _numberOfPeopleController.text = '1';
            });
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: AppleTheme.spacingM,
            horizontal: AppleTheme.spacingS,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppleTheme.posAccentLight
                : AppleTheme.posAccentLight.withOpacity(0.3),
            borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            border: Border.all(
              color: isSelected
                  ? AppleTheme.posAccent
                  : AppleTheme.posAccentMedium.withOpacity(0.4),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppleTheme.posAccent.withOpacity(0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isSelected
                    ? AppleTheme.posAccent
                    : AppleTheme.secondaryLabel,
                size: 24,
              ),
              const SizedBox(height: AppleTheme.spacingXS),
              Text(
                label,
                style: AppleTheme.caption1.copyWith(
                  color: isSelected
                      ? AppleTheme.posAccent
                      : AppleTheme.secondaryLabel,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(
        title: 'ตะกร้า POS',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Consumer<CartProvider>(
              builder: (context, cart, _) {
                if (cart.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.shopping_bag_outlined,
                          size: 64,
                          color: AppleTheme.tertiaryLabel,
                        ),
                        const SizedBox(height: AppleTheme.spacingM),
                        Text(
                          'ตะกร้าว่างเปล่า',
                          style: AppleTheme.headline.copyWith(
                            color: AppleTheme.label,
                          ),
                        ),
                        const SizedBox(height: AppleTheme.spacingL),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppleTheme.posAccent,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'เลือกเมนู',
                            style: AppleTheme.headline.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return SingleChildScrollView(
                  child: Column(
                    children: [
                      // Table number input (only for dine-in)
                      if (_selectedOrderType == OrderType.dineIn)
                        Padding(
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: AppleCard(
                            padding: const EdgeInsets.all(AppleTheme.spacingM),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'เลขโต๊ะ',
                                  style: AppleTheme.subheadline.copyWith(
                                    color: AppleTheme.label,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: AppleTheme.spacingS),
                                TextField(
                                  controller: _tableNumberController,
                                  decoration: InputDecoration(
                                    hintText: 'กรอกเลขโต๊ะ (เช่น 1, A1, VIP-1)',
                                    prefixIcon: const Icon(Icons.table_restaurant_outlined),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppleTheme.radiusM,
                                      ),
                                    ),
                                  ),
                                  keyboardType: TextInputType.text,
                                  style: AppleTheme.body,
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Order type selection
                      Padding(
                        padding: const EdgeInsets.all(AppleTheme.spacingM),
                        child: AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ประเภทการสั่ง',
                                style: AppleTheme.subheadline.copyWith(
                                  color: AppleTheme.label,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: AppleTheme.spacingS),
                              Row(
                                children: [
                                  _buildOrderTypeChip(
                                    icon: Icons.restaurant_outlined,
                                    label: 'ทานที่ร้าน',
                                    type: OrderType.dineIn,
                                  ),
                                  const SizedBox(width: AppleTheme.spacingS),
                                  _buildOrderTypeChip(
                                    icon: Icons.directions_car_outlined,
                                    label: 'มารับเอง',
                                    type: OrderType.pickup,
                                  ),
                                  const SizedBox(width: AppleTheme.spacingS),
                                  _buildOrderTypeChip(
                                    icon: Icons.delivery_dining_outlined,
                                    label: 'จัดส่ง',
                                    type: OrderType.delivery,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Number of people (for dine-in)
                    if (_selectedOrderType == OrderType.dineIn)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                        ),
                        child: AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'จำนวนคน',
                                style: AppleTheme.subheadline.copyWith(
                                  color: AppleTheme.label,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: AppleTheme.spacingS),
                              TextField(
                                controller: _numberOfPeopleController,
                                decoration: InputDecoration(
                                  hintText: 'กรุณากรอกจำนวนคน',
                                  prefixIcon: const Icon(Icons.people_outline),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                ),
                                keyboardType: TextInputType.number,
                                style: AppleTheme.body,
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Customer name display (for pickup/takeaway)
                    if ((_selectedOrderType == OrderType.pickup ||
                            _selectedOrderType == OrderType.takeaway) &&
                        _customerName != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                        ),
                        child: AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: Row(
                            children: [
                              Icon(
                                Icons.person_outline,
                                color: AppleTheme.systemGreen,
                                size: 20,
                              ),
                              const SizedBox(width: AppleTheme.spacingS),
                              Expanded(
                                child: Text(
                                  'ชื่อลูกค้า: $_customerName',
                                  style: AppleTheme.subheadline.copyWith(
                                    color: AppleTheme.label,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  _showCustomerNameDialog(_selectedOrderType);
                                },
                                child: Text(
                                  'แก้ไข',
                                  style: AppleTheme.caption1.copyWith(
                                    color: AppleTheme.posAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Delivery info display
                    if (_selectedOrderType == OrderType.delivery &&
                        _deliveryRecipientPhone != null &&
                        _deliveryPlaceName != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                        ),
                        child: AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.delivery_dining_outlined,
                                    color: AppleTheme.systemGreen,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppleTheme.spacingS),
                                  Text(
                                    'ข้อมูลการจัดส่ง',
                                    style: AppleTheme.subheadline.copyWith(
                                      color: AppleTheme.label,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppleTheme.spacingS),
                              Text(
                                'เบอร์โทร: $_deliveryRecipientPhone',
                                style: AppleTheme.caption1.copyWith(
                                  color: AppleTheme.secondaryLabel,
                                ),
                              ),
                              Text(
                                'สถานที่: $_deliveryPlaceName',
                                style: AppleTheme.caption1.copyWith(
                                  color: AppleTheme.secondaryLabel,
                                ),
                              ),
                              if (_deliveryGrillCount != null &&
                                  _deliveryGrillCount! > 0)
                                Text(
                                  'จำนวนเตากระทะ: $_deliveryGrillCount',
                                  style: AppleTheme.caption1.copyWith(
                                    color: AppleTheme.secondaryLabel,
                                  ),
                                ),
                              const SizedBox(height: AppleTheme.spacingS),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _showDeliveryDialog,
                                  child: Text(
                                    'แก้ไข',
                                    style: AppleTheme.caption1.copyWith(
                                      color: AppleTheme.posAccent,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Cart items
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(
                        left: AppleTheme.spacingM,
                        right: AppleTheme.spacingM,
                        bottom: AppleTheme.spacingS,
                      ),
                      itemCount: cart.items.length,
                      itemBuilder: (context, index) {
                        final item = cart.items[index];
                        return AppleCard(
                          margin: const EdgeInsets.only(
                            bottom: AppleTheme.spacingM,
                          ),
                          padding: const EdgeInsets.all(AppleTheme.spacingM),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Menu info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.menu.name,
                                      style: AppleTheme.headline.copyWith(
                                        color: AppleTheme.label,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppleTheme.spacingXS),
                                    Text(
                                      '${item.menu.price.toStringAsFixed(0)} บาท x ${item.quantity}',
                                      style: AppleTheme.subheadline.copyWith(
                                        color: AppleTheme.secondaryLabel,
                                      ),
                                    ),
                                    if (item.notes != null &&
                                        item.notes!.isNotEmpty) ...[
                                      const SizedBox(height: AppleTheme.spacingXS),
                                      Text(
                                        'หมายเหตุ: ${item.notes}',
                                        style: AppleTheme.caption1.copyWith(
                                          color: AppleTheme.tertiaryLabel,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: AppleTheme.spacingS),
                                    Text(
                                      '${item.subtotal.toStringAsFixed(0)} บาท',
                                      style: AppleTheme.title3.copyWith(
                                        color: AppleTheme.label,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Quantity controls
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      if (item.quantity > 1) {
                                        cart.updateQuantity(
                                          item.menu.id,
                                          item.quantity - 1,
                                        );
                                      } else {
                                        cart.removeItem(item.menu.id);
                                      }
                                    },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: AppleTheme.tertiarySystemBackground,
                                        borderRadius: BorderRadius.circular(
                                          AppleTheme.radiusS,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.remove,
                                        size: 18,
                                        color: AppleTheme.label,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppleTheme.spacingM,
                                    ),
                                    child: Text(
                                      '${item.quantity}',
                                      style: AppleTheme.headline.copyWith(
                                        color: AppleTheme.label,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      cart.updateQuantity(
                                        item.menu.id,
                                        item.quantity + 1,
                                      );
                                    },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: AppleTheme.posAccent,
                                        borderRadius: BorderRadius.circular(
                                          AppleTheme.radiusS,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.add,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
              },
            ),
          ),

          // Bottom section
          Consumer<CartProvider>(
            builder: (context, cart, _) {
              if (cart.isEmpty) return const SizedBox.shrink();

              return Container(
                decoration: BoxDecoration(
                  color: AppleTheme.blurBackground.withOpacity(0.95),
                  border: Border(
                    top: BorderSide(
                      color: AppleTheme.posAccentLight.withOpacity(0.3),
                      width: 0.5,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingS,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Total
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'รวมทั้งหมด',
                                style: AppleTheme.title2.copyWith(
                                  color: AppleTheme.label,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${cart.totalPrice.toStringAsFixed(0)} บาท',
                              style: AppleTheme.title1.copyWith(
                                color: AppleTheme.label,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppleTheme.spacingS),

                        // Print Bill button
                        AppleCheckoutButton(
                          text: 'พิมพ์บิล',
                          price: '${cart.totalPrice.toStringAsFixed(0)} บาท',
                          onPressed: _createOrderAndPrint,
                          isLoading: _isSubmitting,
                          backgroundColor: AppleTheme.posAccent,
                          textColor: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

