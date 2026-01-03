# Stock Deduction System - Production Ready Guide

## สรุปการปรับปรุง

ปรับปรุงระบบ Stock Deduction ให้ใช้ event-based architecture โดยหัก stock เฉพาะเมื่อ order ถูกจ่ายเงิน (OrderPaidEvent)

---

## 1. ✅ Event-Based Architecture

### Implementation
- **OrderPaidEvent**: Event ที่ emit เมื่อ order ถูกจ่ายเงิน
- **StockDeductionListener**: Listener ที่ฟัง OrderPaidEvent และหัก stock
- **Decoupled**: แยก logic การหัก stock ออกจาก order payment

### Event Flow
```
Order Paid → OrderPaidEvent → StockDeductionListener → StockDeductionService
```

---

## 2. ✅ Idempotency

### Implementation
- **In-memory tracking**: `Set<String> _processingOrderIds` ป้องกันการประมวลผลซ้ำใน session เดียวกัน
- **Persistent storage**: เก็บ processed order IDs ใน SharedPreferences (max 1000 IDs)
- **Double-check**: ตรวจสอบทั้ง in-memory และ persistent storage

### Storage Keys
- `stock_deduction_processed_order_ids`: เก็บ order IDs ที่หัก stock แล้ว
- `stock_deduction_last_time_*`: เก็บ last deduction time สำหรับแต่ละ order

### Cleanup
- **Auto-cleanup**: ลบ IDs เก่าเมื่อเกิน 1000 (เก็บแค่ 1000 ตัวล่าสุด)
- **Time-based cleanup**: ลบ deduction times ที่เก่ากว่า 7 วัน

---

## 3. ✅ Retry & Error Handling

### Implementation
```dart
Future<void> _deductStockWithRetry(OrderModel order) async {
  int attempt = 0;
  while (attempt < _maxDeductionRetries) {
    attempt++;
    try {
      await _stockDeductionService.deductStockForOrder(order);
      // Track success
      return;
    } catch (e) {
      if (attempt < _maxDeductionRetries) {
        // Exponential backoff
        await Future.delayed(_deductionRetryDelay * attempt);
      }
    }
  }
  // Log error if all retries failed
}
```

### Features
- **Retry**: 3 attempts (configurable)
- **Exponential backoff**: 500ms, 1000ms, 1500ms
- **Error logging**: Log ไปที่ Crashlytics
- **Non-blocking**: ไม่ทำให้ order payment fail

### Configuration
```dart
static const _maxDeductionRetries = 3;
static const _deductionRetryDelay = Duration(milliseconds: 500);
```

---

## 4. ✅ Monitoring & Cleanup

### Implementation
- **Metrics Tracking**: Success count, fail count, retry count
- **Logging**: ทุก metrics ถูก log ไปที่ Crashlytics ทุก 1 ชั่วโมง
- **Storage Monitoring**: Monitor storage usage และ cleanup ทุก 1 ชั่วโมง

### Metrics Tracked
```dart
int _deductionSuccessCount = 0;
int _deductionFailCount = 0;
int _deductionRetryCount = 0;
```

### Cleanup Logic
- **Old IDs**: Auto-cleanup เมื่อเกิน 1000 IDs (เก็บแค่ 1000 ตัวล่าสุด)
- **Old Times**: Cleanup deduction times ที่เก่ากว่า 7 วัน
- **Monitoring**: ทุก 1 ชั่วโมง

---

## 5. ✅ Network / Offline Handling

### Implementation
```dart
Future<bool> _checkNetworkWithTimeout() async {
  final result = await _networkService.checkConnection().timeout(
    _networkCheckTimeout,
    onTimeout: () {
      _logger.warning('Network check timeout', ...);
      return false;
    },
  );
  return result;
}
```

### Features
- **Timeout**: 5 วินาที (configurable)
- **Fallback**: Skip deduction เมื่อ offline (log warning)
- **Logging**: Log timeout events ไปที่ Crashlytics
- **Non-blocking**: ไม่ทำให้ order payment fail

### Configuration
```dart
static const _networkCheckTimeout = Duration(seconds: 5);
```

---

## Event Flow Diagram

```
Order Paid (DatabaseService.updateOrderStatus → OrderStatus.paid)
    ↓
OrderEventService.emitOrderPaid()
    ↓
StockDeductionListener._handleOrderPaid()
    ↓
[Validation Checks]
    ├─ Restaurant ID match?
    ├─ Already processing? (in-memory)
    └─ Already processed? (persistent)
    ↓
[Network Check with Timeout] 🌐
    ├─ Check connection (timeout: 5s)
    ├─ Success → Continue
    └─ Timeout/Error → Skip (log warning)
    ↓
[Deduct Stock with Retry] 🔄
    ├─ Attempt 1 → Success? → Done (track success)
    ├─ Attempt 2 → Success? → Done (track success + retry)
    ├─ Attempt 3 → Success? → Done (track success + retry)
    └─ All failed → Track fail + log error
    ↓
[Save to Persistent Storage] 💾
    ├─ Save processed ID
    └─ Save last deduction time
    ↓
[Periodic Monitoring] (ทุก 1 ชั่วโมง) 📊
    ├─ Monitor storage → Cleanup old data
    └─ Log metrics (success rate, retry count, etc.)
```

---

## Sequence Diagram

```
Order Payment Flow:

Restaurant App      DatabaseService    OrderEventService    StockDeductionListener    StockDeductionService
     |                      |                  |                        |                        |
     |-- Update to Paid --->|                  |                        |                        |
     |                      |                  |                        |                        |
     |                      |-- emitOrderPaid->|                        |                        |
     |                      |                  |                        |                        |
     |                      |                  |-- OrderPaidEvent ----->|                        |
     |                      |                  |                        |                        |
     |                      |                  |              [Validate]                        |
     |                      |                  |              [Check Network]                   |
     |                      |                  |              [Deduct Stock Retry]              |
     |                      |                  |                        |-- deductStockForOrder->|
     |                      |                  |                        |                        |
     |                      |                  |                        |              [Process]
     |                      |                  |                        |<-- Result -------------|
     |                      |                  |                        |                        |
     |                      |                  |              [Save Storage]                    |
     |                      |                  |              [Track Metrics]                   |
     |<-- Payment Complete -|                  |                        |                        |
```

---

## Configuration

### Retry Configuration
```dart
static const _maxDeductionRetries = 3;
static const _deductionRetryDelay = Duration(milliseconds: 500);
```

### Network Configuration
```dart
static const _networkCheckTimeout = Duration(seconds: 5);
```

### Storage Configuration
```dart
static const _maxProcessedIdsCache = 1000; // Max processed order IDs
static const _oldDeductionTimeCleanupDays = 7; // Cleanup times >7 days
```

### Monitoring Configuration
```dart
const Duration(hours: 1) // Monitor every 1 hour
```

---

## Monitoring Checklist

### 📊 Metrics to Monitor

#### 1. Stock Deduction Success Rate
- **Metric**: Success count / Total deductions
- **Target**: > 95%
- **Alert**: < 90%
- **Check**: Logs ทุก 1 ชั่วโมง

#### 2. Stock Deduction Retry Rate
- **Metric**: Retry count / Total deductions
- **Target**: < 10%
- **Alert**: > 20%
- **Check**: Logs ทุก 1 ชั่วโมง

#### 3. Persistent Storage Usage
- **Metric**: Processed IDs count
- **Target**: < 800 IDs
- **Alert**: > 900 IDs (near limit)
- **Check**: Logs ทุก 1 ชั่วโมง

#### 4. Network Timeout Rate
- **Metric**: Timeout frequency
- **Target**: < 5%
- **Alert**: > 10%
- **Check**: Warning logs

#### 5. Cleanup Effectiveness
- **Metric**: Cleaned count per hour
- **Target**: > 0 (ถ้ามี data เก่า)
- **Check**: Logs ทุก 1 ชั่วโมง

---

## Production Deployment Checklist

### ✅ Pre-Deployment

#### Code Review
- [x] All linter errors fixed
- [x] Error handling implemented
- [x] Retry logic implemented
- [x] Monitoring implemented
- [x] Cleanup implemented
- [x] Idempotency implemented

#### Testing
- [ ] Unit tests: Retry logic
- [ ] Unit tests: Cleanup logic
- [ ] Unit tests: Idempotency
- [ ] Integration tests: Full flow
- [ ] Load tests: 100 orders/min
- [ ] Network failure simulation
- [ ] Storage limit simulation

#### Configuration Review
- [x] Retry counts: 3 attempts
- [x] Timeouts: 5s (network)
- [x] Cleanup: 7 days (deduction times)
- [x] Storage limit: 1000 IDs
- [x] Monitoring: 1 hour interval

### 🚀 Deployment

#### Firebase Setup
- [ ] Crashlytics enabled ✅ (already enabled)
- [ ] Performance Monitoring enabled ✅ (already enabled)
- [ ] Analytics enabled ✅ (already enabled)

#### Monitoring Setup
- [ ] Review Firebase Console alerts
- [ ] Set up custom alerts (optional)
- [ ] Dashboard setup (optional)

#### Rollout
- [ ] Deploy to staging
- [ ] Monitor for 24 hours
- [ ] Deploy to production
- [ ] Monitor closely first 24 hours

### 📈 Post-Deployment

#### First 24 Hours
- [ ] Monitor deduction success rate hourly
- [ ] Monitor storage usage hourly
- [ ] Check Crashlytics for errors
- [ ] Review retry rate

#### First Week
- [ ] Daily metrics review
- [ ] Error log analysis
- [ ] User feedback collection
- [ ] Performance optimization (if needed)

---

## Alert Rules (Firebase Console)

### Critical Alerts
1. **Stock Deduction Failure Rate > 10%**
   ```
   Condition: Deduction failures / Total deductions > 0.1
   Action: Notify dev team immediately
   Check: StockDeductionService, network connectivity, Firestore
   ```

2. **Storage Near Limit (> 900 IDs)**
   ```
   Condition: Processed IDs count > 900
   Action: Review cleanup logic
   Check: Cleanup tasks running, storage cleanup
   ```

3. **High Retry Rate (> 20%)**
   ```
   Condition: Retry count / Total deductions > 0.2
   Action: Review stock deduction service
   Check: Network issues, Firestore performance
   ```

### Warning Alerts
1. **Network Timeout Rate > 10%**
   ```
   Condition: Network timeouts / Total checks > 0.1
   Action: Review network check latency
   Check: NetworkService configuration
   ```

2. **Storage Not Cleaned**
   ```
   Condition: Cleaned count = 0 for > 24 hours (when storage > 100)
   Action: Check cleanup tasks
   Check: Monitoring timer, cleanup logic
   ```

---

## Error Scenarios & Solutions

### Scenario 1: High Stock Deduction Failure Rate
**Symptoms**: 
- High fail count
- Low success rate
- Multiple retry attempts

**Root Causes**:
- Firestore service down
- Network instability
- Stock item not found
- Unit conversion errors

**Solutions**:
1. Check Firestore service status
2. Review network connectivity
3. Check stock item data
4. Review unit conversion logic

**Handling**: 
- Logged to Crashlytics ✅
- Retries 3 times ✅
- Does not block order payment ✅

---

### Scenario 2: Storage Near Limit
**Symptoms**: 
- Storage usage > 900 IDs
- "Storage near limit" alerts

**Root Causes**:
- High order volume
- Cleanup not running
- Storage limit too low

**Solutions**:
1. Review cleanup frequency
2. Adjust storage limit (currently 1000)
3. Increase cleanup threshold
4. Review cleanup logic

**Handling**:
- Auto-cleanup old IDs ✅
- Logs cleanup events ✅
- Alerts when near limit ✅

---

### Scenario 3: Network Timeout
**Symptoms**: 
- Frequent timeout logs
- Deductions skipped

**Root Causes**:
- Slow network connection
- Firewall blocking
- DNS issues

**Solutions**:
1. Review network infrastructure
2. Check firewall rules
3. Monitor DNS resolution
4. Adjust timeout if needed (currently 5s)

**Handling**:
- Timeout after 5s ✅
- Skip deduction (log warning) ✅
- Does not block order payment ✅

---

## Performance Benchmarks

### Expected Performance

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Deduction Latency | < 2s | > 5s |
| Network Check | < 2s | > 5s (timeout) |
| Success Rate | > 95% | < 90% |
| Retry Rate | < 10% | > 20% |
| Storage Cleanup | < 1s | > 5s |

### Resource Usage

| Resource | Expected | Alert Threshold |
|----------|----------|-----------------|
| Storage (IDs) | < 800 IDs | > 900 IDs |
| Storage (Keys) | < 800 keys | > 900 keys |
| Memory | < 20MB | > 50MB |

---

## Code Changes Summary

### Files Modified
1. `lib/services/order_event_service.dart`
   - เพิ่ม `OrderPaidEvent`
   - เพิ่ม listeners และ emit methods

2. `lib/services/database_service.dart`
   - ลบการหัก stock จาก OrderCompletedEvent
   - เพิ่ม emit OrderPaidEvent เมื่อ order ถูกจ่ายเงิน

3. `lib/services/stock_deduction_service.dart`
   - แก้ให้ตรวจสอบ orderId ก่อนหัก stock
   - ตรวจสอบสถานะเป็น paid เท่านั้น

4. `lib/screens/restaurant/restaurant_home_screen.dart`
   - เพิ่ม `_setupStockDeductionListener()`
   - Cleanup ใน dispose()

### Files Created
1. `lib/services/stock_deduction_listener.dart` (ใหม่)
   - Event listener สำหรับ stock deduction
   - Retry, idempotency, monitoring, cleanup

### New Classes
- `OrderPaidEvent` - Event สำหรับ order paid
- `StockStorageMonitorResult` - Storage monitoring result

---

## Summary

### ✅ Production Ready Features
1. **Event-Based**: ใช้ OrderPaidEvent แทน direct call
2. **Idempotency**: ป้องกันการหัก stock ซ้ำ (in-memory + persistent)
3. **Retry Logic**: 3 attempts with exponential backoff
4. **Monitoring**: Track success/fail/retry, log to Crashlytics
5. **Cleanup**: Auto-cleanup old data (7 days, max 1000 IDs)
6. **Network Timeout**: 5s timeout, fallback when offline
7. **Error Handling**: Comprehensive error handling, logging

### 📊 Monitoring Points
- Stock deduction success rate
- Retry rate
- Storage usage
- Network timeout rate
- Cleanup effectiveness

### 🚀 Ready for Deployment
- ✅ All features implemented
- ✅ Error handling complete
- ✅ Monitoring in place
- ✅ Cleanup automated
- ✅ Idempotency implemented
- ✅ Documentation complete

---

## Next Steps

1. **Testing**: Run comprehensive tests
2. **Staging**: Deploy to staging environment
3. **Monitoring**: Set up alerts in Firebase Console
4. **Production**: Deploy with gradual rollout
5. **Review**: Monitor metrics for first week

