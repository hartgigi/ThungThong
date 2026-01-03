import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/table_model.dart';
import '../../models/restaurant_model.dart';
import '../../models/order_model.dart';
import '../../providers/cart_provider.dart';
import '../../services/database_service.dart';
import '../../services/network_service.dart';
import '../../services/offline_queue_service.dart';
import '../../providers/auth_provider.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/blur_bottom_bar.dart';
import '../../widgets/apple_checkout_button.dart';
import '../../widgets/apple_card.dart';
import '../../widgets/network_status_indicator.dart';
import 'order_tracking_screen.dart';

class CartScreen extends StatefulWidget {
  final TableModel table;
  final RestaurantModel? restaurant;

  const CartScreen({super.key, required this.table, this.restaurant});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _numberOfPeopleController = TextEditingController(text: '1');
  OrderType _selectedOrderType = OrderType.dineIn;
  bool _isSubmitting = false;
  String? _deliveryRecipientPhone;
  String? _deliveryPlaceName;
  int? _deliveryGrillCount;
  String? _customerName;

  @override
  void dispose() {
    _numberOfPeopleController.dispose();
    super.dispose();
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
              // Handle bar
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
                    orderType == OrderType.pickup
                        ? Icons.directions_car_outlined
                        : Icons.shopping_bag_outlined,
                    color: AppleTheme.posAccent,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  Expanded(
                    child: Text(
                      orderType == OrderType.pickup
                          ? 'ข้อมูลมารับเอง'
                          : 'ข้อมูลซื้อกลับ',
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
                          content: Text('กรุณากรอกชื่อลูกค้า'),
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

    nameController.dispose();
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
              // Handle bar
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
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                          content: Text('กรุณากรอกเบอร์โทรของผู้รับ'),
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
                          content: Text('กรุณากรอกชื่อสถานที่'),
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

    phoneController.dispose();
    placeController.dispose();
    grillCountController.dispose();
  }

  Future<void> _submitOrder() async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('กรุณาเลือกเมนูก่อน'),
          backgroundColor: AppleTheme.systemRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          ),
        ),
      );
      return;
    }

    // Validate number of people for dine-in
    int numberOfPeople;
    if (_selectedOrderType == OrderType.dineIn) {
      numberOfPeople = int.tryParse(_numberOfPeopleController.text) ?? 0;
      if (numberOfPeople < 1) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppleTheme.instagramWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusXL),
            ),
            title: Row(
              children: [
                Icon(Icons.warning_amber, color: AppleTheme.systemOrange),
                const SizedBox(width: AppleTheme.spacingS),
                Expanded(
                  child: Text(
                    'กรุณาใส่จำนวนคน',
                    style: AppleTheme.title3.copyWith(
                      color: AppleTheme.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              'กรุณากรอกจำนวนคนที่มาทานที่ร้านก่อนสั่งอาหาร',
              style: AppleTheme.body.copyWith(color: AppleTheme.secondaryLabel),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ตกลง',
                  style: AppleTheme.headline.copyWith(
                    color: AppleTheme.posAccent,
                  ),
                ),
              ),
            ],
          ),
        );
        setState(() {
          _isSubmitting = false;
        });
        return;
      }
    } else {
      numberOfPeople = int.tryParse(_numberOfPeopleController.text) ?? 1;
      if (numberOfPeople < 1) {
        numberOfPeople = 1;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    // Validate delivery information
    if (_selectedOrderType == OrderType.delivery) {
      if (_deliveryRecipientPhone == null || _deliveryRecipientPhone!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณากรอกเบอร์โทรของผู้รับ'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
        setState(() {
          _isSubmitting = false;
        });
        return;
      }
      if (_deliveryPlaceName == null || _deliveryPlaceName!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณากรอกชื่อสถานที่'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
        setState(() {
          _isSubmitting = false;
        });
        return;
      }
    }

    // Validate customer name for pickup/takeaway
    if (_selectedOrderType == OrderType.pickup ||
        _selectedOrderType == OrderType.takeaway) {
      if (_customerName == null || _customerName!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณากรอกชื่อลูกค้า'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
        setState(() {
          _isSubmitting = false;
        });
        return;
      }
    }

    try {
      final orderId = const Uuid().v4();
      final order = OrderModel(
        id: orderId,
        restaurantId: widget.table.restaurantId,
        tableId: widget.table.id,
        tableNumber: widget.table.tableNumber,
        customerId: authProvider.user?.uid,
        items: cart.toOrderItems(),
        totalPrice: cart.totalPrice,
        numberOfPeople: numberOfPeople,
        orderType: _selectedOrderType,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
        deliveryRecipientPhone: _deliveryRecipientPhone,
        deliveryPlaceName: _deliveryPlaceName,
        deliveryGrillCount: _deliveryGrillCount,
        customerName: _customerName,
      );

      // ตรวจสอบ network ก่อน
      final networkService = NetworkService();
      final isConnected = await networkService.checkConnection();

      if (isConnected) {
        // มี network - สร้าง order โดยตรง
        try {
          await retryWithBackoff<void>(
            operation: () => withTimeout<void>(
              () => DatabaseService().createOrder(order),
              timeout: const Duration(seconds: 15),
              timeoutMessage: 'การสั่งอาหารใช้เวลานานเกินไป',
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
        } catch (e) {
          // ถ้า create order ล้มเหลว ให้ queue แทน
          debugPrint('⚠️ [Cart] Failed to create order directly, queueing: $e');
          await OfflineQueueService().queueOrder(order);
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('สั่งอาหารสำเร็จ! กำลังส่งออเดอร์... (โหมดออฟไลน์)'),
                backgroundColor: Colors.orange,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
                duration: const Duration(seconds: 3),
              ),
            );
          }
          
          cart.clear();
          
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => OrderTrackingScreen(
                  orderId: orderId,
                  table: widget.table,
                  restaurant: widget.restaurant,
                ),
              ),
            );
          }
          return;
        }
      } else {
        // ไม่มี network - queue order
        await OfflineQueueService().queueOrder(order);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('สั่งอาหารสำเร็จ! จะส่งออเดอร์เมื่อเชื่อมต่ออินเทอร์เน็ต'),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }

      cart.clear();

      if (mounted) {
        if (isConnected) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('สั่งอาหารสำเร็จ! ร้านค้ากำลังเตรียมอาหารให้คุณ'),
              backgroundColor: AppleTheme.systemGreen,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => OrderTrackingScreen(
              orderId: orderId,
              table: widget.table,
              restaurant: widget.restaurant,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // แสดง error message ที่สั้นและเข้าใจง่าย
        String errorMessage = 'เกิดข้อผิดพลาดในการสั่งอาหาร';
        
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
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
              _numberOfPeopleController.text = '0';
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
        title: 'ตะกร้าสินค้า',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          const NetworkStatusIndicator(),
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

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(AppleTheme.spacingM),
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
              ),

              // Bottom section
              BlurBottomBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Number of people (for dine-in)
                    if (_selectedOrderType == OrderType.dineIn)
                      TextField(
                        controller: _numberOfPeopleController,
                        decoration: InputDecoration(
                          labelText: 'จำนวนคน',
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

                    if (_selectedOrderType == OrderType.dineIn)
                      const SizedBox(height: AppleTheme.spacingM),

                    // Order type selection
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

                    // Order info display
                    if ((_selectedOrderType == OrderType.pickup ||
                            _selectedOrderType == OrderType.takeaway) &&
                        _customerName != null) ...[
                      const SizedBox(height: AppleTheme.spacingM),
                      AppleCard(
                        padding: const EdgeInsets.all(AppleTheme.spacingM),
                        child: Row(
                          children: [
                            Icon(
                              _selectedOrderType == OrderType.pickup
                                  ? Icons.directions_car_outlined
                                  : Icons.shopping_bag_outlined,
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
                    ],

                    if (_selectedOrderType == OrderType.delivery &&
                        _deliveryRecipientPhone != null &&
                        _deliveryPlaceName != null) ...[
                      const SizedBox(height: AppleTheme.spacingM),
                      AppleCard(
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
                    ],

                    const SizedBox(height: AppleTheme.spacingM),

                    // Total
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'รวมทั้งหมด',
                          style: AppleTheme.title2.copyWith(
                            color: AppleTheme.label,
                            fontWeight: FontWeight.w700,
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

                    const SizedBox(height: AppleTheme.spacingM),

                    // Checkout button
                    AppleCheckoutButton(
                      text: 'สั่งอาหาร',
                      price: '${cart.totalPrice.toStringAsFixed(0)} บาท',
                      onPressed: _submitOrder,
                      isLoading: _isSubmitting,
                      backgroundColor: AppleTheme.label,
                      textColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
          ),
        ],
      ),
    );
  }
}
