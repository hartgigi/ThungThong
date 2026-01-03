# 🍽️ Restaurant App Performance Optimization Plan

## 📱 แอปของคุณ vs Facebook

### แอปของคุณ (Restaurant Ordering App):
- ✅ Feed/Posts (เหมือน Facebook - มี pagination, lazy loading)
- ✅ Menus (ไม่เหมือน Facebook - ต้อง optimize เป็นพิเศษ)
- ✅ Orders (ไม่เหมือน Facebook - real-time updates)
- ✅ Cart (ไม่เหมือน Facebook - state management)
- ✅ Tables/QR (ไม่เหมือน Facebook - unique feature)

### Facebook:
- Feed Posts เท่านั้น (ข้อมูลเหมือนกัน)

---

## 🎯 เทคนิคที่ควรใช้สำหรับ Restaurant App

---

## 1. **Menus List Optimization** ⭐⭐⭐⭐⭐ (สำคัญที่สุด!)

### ปัญหาเฉพาะ:
- Menus อาจมีเยอะมาก (100+ menus)
- แต่ user มักดูเฉพาะ 10-20 menus แรก
- Categories filtering ทำให้ต้อง filter ทั้งหมด

### เทคนิคที่เหมาะ:

#### A. **Pagination สำหรับ Menus**
```dart
// Initial load: 30 menus
// Load more: เมื่อ scroll ใกล้ท้าย
Stream<List<MenuModel>> getMenusByRestaurantStream(
  String restaurantId, {
  int limit = 30,
  DocumentSnapshot? startAfter,
}) {
  var query = _firestore
    .collection('menus')
    .where('restaurantId', isEqualTo: restaurantId)
    .orderBy('createdAt', descending: true)
    .limit(limit);
    
  if (startAfter != null) {
    query = query.startAfterDocument(startAfter);
  }
  
  return query.snapshots().map(...);
}
```

#### B. **Category Filtering Optimization**
```dart
// Cache filtered results
Map<String, List<MenuModel>> _categoryCache = {};

List<MenuModel> _getFilteredMenus(String? category) {
  final cacheKey = category ?? 'all';
  if (_categoryCache.containsKey(cacheKey)) {
    return _categoryCache[cacheKey]!;
  }
  
  // Filter from cached menus (ไม่ต้อง query ใหม่)
  final filtered = _allMenus.where((m) => 
    category == null || m.category == category
  ).toList();
  
  _categoryCache[cacheKey] = filtered;
  return filtered;
}
```

#### C. **Lazy Image Loading สำหรับ Menus**
```dart
// โหลดรูปเมนูเมื่อ scroll ใกล้จะเห็น
ListView.builder(
  cacheExtent: 1000, // Preload 1000px
  itemBuilder: (context, index) {
    return InstagramMenuCard(
      menu: menus[index],
      // รูปจะโหลดเมื่อเข้า viewport
    );
  },
)
```

**ผลลัพธ์:** Menu load time ลด 80-90%

---

## 2. **Orders Real-time Optimization** ⭐⭐⭐⭐⭐

### ปัญหาเฉพาะ:
- Orders มี real-time updates (ไม่เหมือน Facebook posts)
- ต้องแสดง orders ปัจจุบัน + history
- มีหลายสถานะ (pending, preparing, ready, completed, paid)

### เทคนิคที่เหมาะ:

#### A. **Filter Orders ที่แสดง**
```dart
// แสดงเฉพาะ orders ที่ relevant
Stream<List<OrderModel>> getOrders({
  String? restaurantId,
  OrderStatus? status, // Filter by status
  DateTime? startDate, // Filter by date
  int limit = 50, // Limit results
}) {
  var query = _firestore.collection('orders');
  
  if (restaurantId != null) {
    query = query.where('restaurantId', isEqualTo: restaurantId);
  }
  
  if (status != null) {
    query = query.where('status', isEqualTo: status.toString());
  }
  
  return query
    .orderBy('createdAt', descending: true)
    .limit(limit)
    .snapshots()
    .map(...);
}
```

#### B. **Separate Active vs History Orders**
```dart
// Active orders (real-time - update บ่อย)
Stream<List<OrderModel>> getActiveOrders(String restaurantId) {
  return _firestore
    .collection('orders')
    .where('restaurantId', isEqualTo: restaurantId)
    .where('status', whereIn: ['pending', 'preparing', 'ready'])
    .orderBy('createdAt', descending: true)
    .limit(20) // Limit active orders
    .snapshots()
    .map(...);
}

// History orders (cached - update น้อย)
Future<List<OrderModel>> getHistoryOrders(String restaurantId) {
  return _firestore
    .collection('orders')
    .where('restaurantId', isEqualTo: restaurantId)
    .where('status', whereIn: ['completed', 'paid'])
    .orderBy('createdAt', descending: true)
    .limit(100)
    .get()
    .then(...);
}
```

#### C. **Debounce Order Updates**
```dart
// Debounce order status updates เพื่อลด rebuilds
Timer? _orderUpdateTimer;
void _handleOrderUpdate(OrderModel order) {
  _orderUpdateTimer?.cancel();
  _orderUpdateTimer = Timer(Duration(milliseconds: 500), () {
    _updateOrderUI(order);
  });
}
```

**ผลลัพธ์:** Order updates smooth, ไม่ rebuild บ่อย

---

## 3. **Cart State Management** ⭐⭐⭐⭐

### ปัญหาเฉพาะ:
- Cart มี state ที่เปลี่ยนบ่อย
- ต้อง sync กับ backend (บางครั้ง)
- ไม่เหมือน Facebook (ไม่มี cart)

### เทคนิคที่เหมาะ:

#### A. **In-Memory Cart (Local-first)**
```dart
// Cart เก็บใน memory (ไม่ต้อง query ทุกครั้ง)
class CartProvider extends ChangeNotifier {
  final List<CartItem> _items = [];
  
  // เก็บ cart ใน memory (fast)
  // Sync กับ backend เมื่อจำเป็น (checkout)
}
```

#### B. **Optimistic Updates**
```dart
// Update UI ทันที (ไม่รอ backend)
void addItem(MenuModel menu) {
  // Update UI ทันที
  _items.add(CartItem(menu: menu));
  notifyListeners();
  
  // Sync กับ backend ใน background (optional)
  _syncCartInBackground();
}
```

#### C. **Cart Persistence (Optional)**
```dart
// Save cart to local storage (SharedPreferences)
// Restore เมื่อ app restart
void _saveCart() {
  final cartData = _items.map((item) => item.toJson()).toList();
  SharedPreferences.getInstance().then((prefs) {
    prefs.setString('cart', jsonEncode(cartData));
  });
}
```

**ผลลัพธ์:** Cart interactions instant, ไม่ lag

---

## 4. **Menu Sales / Recommended Menus** ⭐⭐⭐⭐

### ปัญหาเฉพาะ:
- คำนวณยอดขายจาก orders ทั้งหมด (อาจช้า)
- Real-time updates (เมื่อ order เปลี่ยนสถานะ)
- ไม่เหมือน Facebook (ไม่มี sales ranking)

### เทคนิคที่เหมาะ:

#### A. **Aggregated Data Collection** (แนะนำ!)
```dart
// สร้าง collection สำหรับ aggregated data
// collection: 'menu_sales'
// document: restaurantId
// fields: { menuId: quantity, ... }

// Update เมื่อ order paid (ไม่ใช่คำนวณใหม่ทุกครั้ง)
Future<void> updateMenuSales(String restaurantId, Map<String, int> sales) async {
  await _firestore
    .collection('menu_sales')
    .doc(restaurantId)
    .set(sales, SetOptions(merge: true));
}

// Read จาก aggregated data (เร็วมาก)
Stream<Map<String, int>> getMenuSales(String restaurantId) {
  return _firestore
    .collection('menu_sales')
    .doc(restaurantId)
    .snapshots()
    .map((doc) => doc.data() as Map<String, int>? ?? {});
}
```

#### B. **Cache + Debounce (ปัจจุบันทำแล้ว)**
```dart
// ใช้ cache + debounce (ที่ทำแล้ว)
// แต่ควรเปลี่ยนเป็น aggregated collection
```

**ผลลัพธ์:** Sales calculation เร็วขึ้น 100x (ไม่ต้อง query orders ทั้งหมด)

---

## 5. **Tables/QR Optimization** ⭐⭐⭐

### ปัญหาเฉพาะ:
- Tables ไม่เปลี่ยนบ่อย (cache ได้นาน)
- QR codes ควร cache ไว้

### เทคนิคที่เหมาะ:

#### A. **Cache Tables (Long TTL)**
```dart
// Cache tables ใน memory (ไม่ต้อง query บ่อย)
class TablesCache {
  static Map<String, List<TableModel>> _cache = {};
  static DateTime? _lastUpdate;
  static const Duration _cacheTTL = Duration(hours: 1);
  
  static Future<List<TableModel>> getTables(String restaurantId) async {
    // ใช้ cache ถ้ายังไม่หมดอายุ
    if (_cache.containsKey(restaurantId) && 
        _lastUpdate != null &&
        DateTime.now().difference(_lastUpdate!) < _cacheTTL) {
      return _cache[restaurantId]!;
    }
    
    // Query และ update cache
    final tables = await DatabaseService().getTablesByRestaurant(restaurantId);
    _cache[restaurantId] = tables;
    _lastUpdate = DateTime.now();
    return tables;
  }
}
```

**ผลลัพธ์:** Table load time ลด 90% (ใช้ cache)

---

## 6. **Image Optimization สำหรับ Menus** ⭐⭐⭐⭐⭐

### ปัญหาเฉพาะ:
- Menu images อาจมีเยอะ (100+ images)
- แต่แสดงทีละไม่กี่รูป (viewport)

### เทคนิคที่เหมาะ:

#### A. **Lazy Loading + Thumbnails**
```dart
// สร้าง thumbnails สำหรับ menus
// - Thumbnail: 200x200px (โหลดก่อน)
// - Full: 800x800px (โหลดเมื่อกดดู)

// ใน MenuViewScreen
CachedNetworkImage(
  imageUrl: menu.thumbnailUrl ?? menu.imageUrl, // ใช้ thumbnail ก่อน
  memCacheWidth: 200, // Limit memory cache
  placeholder: (context, url) => SkeletonMenuCard(), // Skeleton
  errorWidget: (context, url, error) => Icon(Icons.restaurant_menu),
)
```

#### B. **Image Preloading**
```dart
// Preload images ของ menus ที่จะเห็นต่อไป
void _preloadMenuImages(List<MenuModel> menus) {
  for (var menu in menus.take(10)) { // Preload 10 menus
    if (menu.imageUrl != null) {
      precacheImage(
        CachedNetworkImageProvider(menu.imageUrl!),
        context,
      );
    }
  }
}
```

**ผลลัพธ์:** Menu images load เร็วขึ้น 70%, Memory ลด 60%

---

## 7. **Search/Filter Optimization** ⭐⭐⭐

### ปัญหาเฉพาะ:
- Menu search/filter (ชื่อ, category)
- อาจต้อง search ใน menus ทั้งหมด

### เทคนิคที่เหมาะ:

#### A. **Client-side Filtering (Recommended)**
```dart
// Filter ใน client (เร็ว - ไม่ต้อง query ใหม่)
List<MenuModel> _filterMenus(String query) {
  if (query.isEmpty) return _allMenus;
  
  return _allMenus.where((menu) {
    return menu.name.toLowerCase().contains(query.toLowerCase()) ||
           menu.category?.toLowerCase().contains(query.toLowerCase()) ?? false;
  }).toList();
}
```

#### B. **Debounce Search**
```dart
// Debounce search input
Timer? _searchTimer;
void _onSearchChanged(String query) {
  _searchTimer?.cancel();
  _searchTimer = Timer(Duration(milliseconds: 300), () {
    setState(() {
      _filteredMenus = _filterMenus(query);
    });
  });
}
```

**ผลลัพธ์:** Search instant, ไม่ query backend บ่อย

---

## 📊 สรุป: Priority สำหรับ Restaurant App

### Highest Priority (ทำก่อน):
1. ✅ **Menu Pagination** - ลด load time 90%
2. ✅ **Menu Image Lazy Loading** - ลด network 70%
3. ✅ **Menu Sales Aggregated Collection** - เร็วขึ้น 100x
4. ✅ **Orders Filtering** - ลด updates บ่อย

### High Priority:
5. ✅ **Feed Pagination** - (เหมือน Facebook)
6. ✅ **Multi-level Caching** - ลด load time 80%
7. ✅ **Cart Optimization** - Instant interactions

### Medium Priority:
8. ✅ Tables Cache
9. ✅ Search Optimization
10. ✅ Image Preloading

---

## 🎯 Recommended Approach

### Phase 1: Menu Optimization (สำคัญที่สุด!)
```
1. Menu Pagination
2. Menu Image Lazy Loading
3. Menu Sales Aggregated Collection
4. Category Filtering Cache
```

### Phase 2: Orders & Cart
```
5. Orders Filtering
6. Cart State Optimization
7. Order Updates Debounce
```

### Phase 3: General Optimizations
```
8. Feed Pagination
9. Multi-level Caching
10. Image Preloading
```

---

## 💡 Key Differences: Restaurant App vs Facebook

| Feature | Facebook | Restaurant App | Optimization |
|---------|----------|----------------|--------------|
| **Feed** | ✅ Posts only | ✅ Posts | Pagination, Lazy Loading |
| **Menus** | ❌ | ✅ (100+ items) | **Pagination, Lazy Loading** |
| **Orders** | ❌ | ✅ (Real-time) | **Filtering, Debounce** |
| **Cart** | ❌ | ✅ (State) | **Local-first, Optimistic** |
| **Sales** | ❌ | ✅ (Calculations) | **Aggregated Collection** |
| **Tables** | ❌ | ✅ (Static) | **Cache (Long TTL)** |

---

## 🚀 Quick Start Recommendations

**ทำ 3 ข้อนี้ก่อน (เหมาะกับ Restaurant App):**

1. ✅ **Menu Pagination** - แบ่งโหลด menus ทีละ 30
2. ✅ **Menu Sales Aggregated Collection** - ไม่ต้องคำนวณใหม่ทุกครั้ง
3. ✅ **Menu Image Lazy Loading** - โหลดรูปเมนูเมื่อเห็น

**ผลลัพธ์:** Menu screens จะลื่นขึ้น 90%!

---

## ⚠️ สิ่งที่ไม่ต้องทำ (เพราะไม่ใช่ Facebook)

- ❌ Feed infinite scroll ที่ซับซ้อน (ถ้า posts ไม่เยอะ)
- ❌ Complex social graph algorithms
- ❌ News feed ranking algorithms
- ❌ Video streaming optimizations

---

## 📝 สรุป

**Restaurant App ต้องการ:**
- ✅ Menu optimization (สำคัญที่สุด)
- ✅ Orders real-time optimization
- ✅ Cart state optimization
- ✅ Sales calculation optimization

**Facebook เทคนิคที่ใช้ได้:**
- ✅ Pagination
- ✅ Lazy Loading
- ✅ Caching
- ✅ Image Optimization

**Restaurant App เทคนิคเฉพาะ:**
- ✅ Aggregated Collections (Sales)
- ✅ Client-side Filtering (Menus)
- ✅ Local-first State (Cart)
- ✅ Long TTL Cache (Tables)

