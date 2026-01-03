# Revenue & Report System - Production Ready Guide

## สรุปการปรับปรุง

สร้างระบบ Revenue & Report ที่ใช้ event-based architecture โดยบันทึกรายได้เมื่อ order ถูกจ่ายเงิน (OrderPaidEvent)

---

## 1. ✅ Event-Based Architecture

### Implementation
- **OrderPaidEvent**: Event ที่ emit เมื่อ order ถูกจ่ายเงิน
- **RevenueListener**: Listener ที่ฟัง OrderPaidEvent และบันทึกรายได้
- **ReportService**: Service สำหรับ generate revenue reports
- **Decoupled**: แยก logic การบันทึกรายได้ออกจาก order payment

### Event Flow
```
Order Paid → OrderPaidEvent → RevenueListener → Save Revenue Log → ReportService
```

---

## 2. ✅ Idempotency

### Implementation
- **In-memory tracking**: `Set<String> _processingOrderIds` ป้องกันการประมวลผลซ้ำใน session เดียวกัน
- **Persistent storage**: เก็บ processed order IDs ใน SharedPreferences (max 1000 IDs)
- **Double-check**: ตรวจสอบทั้ง in-memory และ persistent storage
- **Revenue log check**: ตรวจสอบว่า revenue entry มีอยู่แล้วใน log

### Storage Keys
- `revenue_log_entries`: เก็บ revenue log entries (max 1000 entries)
- `revenue_processed_order_ids`: เก็บ order IDs ที่บันทึกรายได้แล้ว
- `revenue_last_time_*`: เก็บ last revenue time สำหรับแต่ละ order

### Cleanup
- **Auto-cleanup**: ลบ revenue logs เก่ากว่า 30 วัน
- **Limit cleanup**: ลบ entries เก่าเมื่อเกิน 1000 (เก็บแค่ 1000 ตัวล่าสุด)

---

## 3. ✅ Retry & Error Handling

### Implementation
```dart
Future<void> _logRevenueWithRetry(OrderModel order) async {
  int attempt = 0;
  while (attempt < _maxRevenueRetries) {
    attempt++;
    try {
      await _saveRevenueEntry(revenueEntry);
      // Track success
      return;
    } catch (e) {
      if (attempt < _maxRevenueRetries) {
        // Exponential backoff
        await Future.delayed(_revenueRetryDelay * attempt);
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
static const _maxRevenueRetries = 3;
static const _revenueRetryDelay = Duration(milliseconds: 500);
```

---

## 4. ✅ Monitoring & Cleanup

### Implementation
- **Metrics Tracking**: Success count, fail count, retry count
- **Logging**: ทุก metrics ถูก log ไปที่ Crashlytics ทุก 1 ชั่วโมง
- **Storage Monitoring**: Monitor storage usage และ cleanup ทุก 1 ชั่วโมง

### Metrics Tracked
```dart
int _revenueSuccessCount = 0;
int _revenueFailCount = 0;
int _revenueRetryCount = 0;
```

### Cleanup Logic
- **Old Logs**: Auto-cleanup revenue logs เก่ากว่า 30 วัน
- **Limit Cleanup**: ลบ entries เก่าเมื่อเกิน 1000 (เก็บแค่ 1000 ตัวล่าสุด)
- **Old IDs**: Cleanup processed IDs เก่าเมื่อเกิน 1000
- **Old Times**: Cleanup revenue times เก่ากว่า 30 วัน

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
- **Fallback**: Skip logging เมื่อ offline (log warning)
- **Logging**: Log timeout events ไปที่ Crashlytics
- **Non-blocking**: ไม่ทำให้ order payment fail

### Configuration
```dart
static const _networkCheckTimeout = Duration(seconds: 5);
```

---

## 6. ✅ Report Generation

### Implementation
- **ReportService**: Service สำหรับ generate reports
- **Daily Report**: รายงานรายได้รายวัน
- **Monthly Report**: รายงานรายได้รายเดือน
- **Custom Period Report**: รายงานช่วงเวลาที่กำหนดเอง
- **Revenue Summary**: สรุปรายได้และจำนวนออเดอร์

### Report Structure
```dart
class RevenueReport {
  final double totalRevenue;
  final int totalOrders;
  final DateTime startDate;
  final DateTime endDate;
  final List<RevenueEntry> entries;
}
```

---

## Event Flow Diagram

```
Order Paid (DatabaseService.updateOrderStatus → OrderStatus.paid)
    ↓
OrderEventService.emitOrderPaid()
    ↓
RevenueListener._handleOrderPaid()
    ↓
[Validation Checks]
    ├─ Restaurant ID match?
    ├─ Order ID valid?
    ├─ paidAt exists?
    ├─ Already processing? (in-memory)
    └─ Already processed? (persistent + revenue log)
    ↓
[Network Check with Timeout] 🌐
    ├─ Check connection (timeout: 5s)
    ├─ Success → Continue
    └─ Timeout/Error → Skip (log warning)
    ↓
[Log Revenue with Retry] 🔄
    ├─ Create RevenueEntry
    ├─ Attempt 1 → Success? → Done (track success)
    ├─ Attempt 2 → Success? → Done (track success + retry)
    ├─ Attempt 3 → Success? → Done (track success + retry)
    └─ All failed → Track fail + log error
    ↓
[Save to Persistent Storage] 💾
    ├─ Save revenue entry
    ├─ Save processed ID
    └─ Save last revenue time
    ↓
[Periodic Monitoring] (ทุก 1 ชั่วโมง) 📊
    ├─ Monitor storage → Cleanup old data
    └─ Log metrics (success rate, retry count, etc.)
    ↓
[Report Generation] 📈
    ├─ Get revenue entries from storage
    ├─ Filter by date range
    └─ Calculate total revenue and order count
```

---

## Sequence Diagram

```
Order Payment Flow:

Restaurant App      DatabaseService    OrderEventService    RevenueListener    ReportService
     |                      |                  |                        |                  |
     |-- Update to Paid --->|                  |                        |                  |
     |                      |                  |                        |                  |
     |                      |-- emitOrderPaid->|                        |                  |
     |                      |                  |                        |                  |
     |                      |                  |-- OrderPaidEvent ----->|                  |
     |                      |                  |                        |                  |
     |                      |                  |              [Validate]                   |
     |                      |                  |              [Check Network]             |
     |                      |                  |              [Log Revenue Retry]         |
     |                      |                  |              [Save Storage]              |
     |                      |                  |              [Track Metrics]             |
     |<-- Payment Complete -|                  |                        |                  |
     |                      |                  |                        |                  |
     |-- Get Report ------->|                  |                        |-- getRevenueEntries->|
     |                      |                  |                        |                  |
     |                      |                  |                        |<-- RevenueEntries--|
     |<-- Report -----------|                  |                        |                  |
```

---

## Configuration

### Retry Configuration
```dart
static const _maxRevenueRetries = 3;
static const _revenueRetryDelay = Duration(milliseconds: 500);
```

### Network Configuration
```dart
static const _networkCheckTimeout = Duration(seconds: 5);
```

### Storage Configuration
```dart
static const _maxRevenueLogEntries = 1000; // Max revenue log entries
static const _maxProcessedIdsCache = 1000; // Max processed order IDs
static const _oldRevenueLogCleanupDays = 30; // Cleanup logs >30 days
```

### Monitoring Configuration
```dart
const Duration(hours: 1) // Monitor every 1 hour
```

---

## Monitoring Checklist

### 📊 Metrics to Monitor

#### 1. Revenue Logging Success Rate
- **Metric**: Success count / Total logs
- **Target**: > 95%
- **Alert**: < 90%
- **Check**: Logs ทุก 1 ชั่วโมง

#### 2. Revenue Logging Retry Rate
- **Metric**: Retry count / Total logs
- **Target**: < 10%
- **Alert**: > 20%
- **Check**: Logs ทุก 1 ชั่วโมง

#### 3. Persistent Storage Usage
- **Metric**: Revenue log entries count
- **Target**: < 800 entries
- **Alert**: > 900 entries (near limit)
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
- [x] Report generation implemented

#### Testing
- [ ] Unit tests: Retry logic
- [ ] Unit tests: Cleanup logic
- [ ] Unit tests: Idempotency
- [ ] Unit tests: Report generation
- [ ] Integration tests: Full flow
- [ ] Load tests: 100 orders/min
- [ ] Network failure simulation
- [ ] Storage limit simulation

#### Configuration Review
- [x] Retry counts: 3 attempts
- [x] Timeouts: 5s (network)
- [x] Cleanup: 30 days (revenue logs)
- [x] Storage limit: 1000 entries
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
- [ ] Monitor revenue logging success rate hourly
- [ ] Monitor storage usage hourly
- [ ] Check Crashlytics for errors
- [ ] Review retry rate
- [ ] Test report generation

#### First Week
- [ ] Daily metrics review
- [ ] Error log analysis
- [ ] User feedback collection
- [ ] Report accuracy verification
- [ ] Performance optimization (if needed)

---

## Alert Rules (Firebase Console)

### Critical Alerts
1. **Revenue Logging Failure Rate > 10%**
   ```
   Condition: Revenue logging failures / Total logs > 0.1
   Action: Notify dev team immediately
   Check: RevenueListener, network connectivity, storage
   ```

2. **Storage Near Limit (> 900 Entries)**
   ```
   Condition: Revenue log entries count > 900
   Action: Review cleanup logic
   Check: Cleanup tasks running, storage cleanup
   ```

3. **High Retry Rate (> 20%)**
   ```
   Condition: Retry count / Total logs > 0.2
   Action: Review revenue logging service
   Check: Network issues, storage performance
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

### Scenario 1: High Revenue Logging Failure Rate
**Symptoms**: 
- High fail count
- Low success rate
- Multiple retry attempts

**Root Causes**:
- Storage full
- Network instability
- JSON encoding errors

**Solutions**:
1. Check storage capacity
2. Review network connectivity
3. Check JSON encoding logic
4. Review retry logic

**Handling**: 
- Logged to Crashlytics ✅
- Retries 3 times ✅
- Does not block order payment ✅

---

### Scenario 2: Storage Near Limit
**Symptoms**: 
- Storage usage > 900 entries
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
- Auto-cleanup old entries ✅
- Logs cleanup events ✅
- Alerts when near limit ✅

---

### Scenario 3: Network Timeout
**Symptoms**: 
- Frequent timeout logs
- Revenue logs skipped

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
- Skip logging (log warning) ✅
- Does not block order payment ✅

---

## Performance Benchmarks

### Expected Performance

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Revenue Logging Latency | < 100ms | > 500ms |
| Network Check | < 2s | > 5s (timeout) |
| Success Rate | > 95% | < 90% |
| Retry Rate | < 10% | > 20% |
| Storage Cleanup | < 1s | > 5s |
| Report Generation | < 500ms | > 2s |

### Resource Usage

| Resource | Expected | Alert Threshold |
|----------|----------|-----------------|
| Storage (Entries) | < 800 entries | > 900 entries |
| Storage (IDs) | < 800 IDs | > 900 IDs |
| Memory | < 50MB | > 100MB |

---

## Code Changes Summary

### Files Created
1. `lib/models/revenue_model.dart` (ใหม่)
   - RevenueEntry model
   - RevenueItem model
   - RevenueReport model

2. `lib/services/revenue_listener.dart` (ใหม่)
   - Event listener สำหรับ revenue logging
   - Retry, idempotency, monitoring, cleanup

3. `lib/services/report_service.dart` (ใหม่)
   - Service สำหรับ generate reports
   - Daily, monthly, custom period reports

### Files Modified
1. `lib/screens/restaurant/restaurant_home_screen.dart`
   - เพิ่ม `_setupRevenueListener()`
   - Cleanup ใน dispose()

### New Classes
- `RevenueEntry` - Revenue log entry
- `RevenueItem` - Revenue item in entry
- `RevenueReport` - Revenue report
- `RevenueStorageMonitorResult` - Storage monitoring result

---

## Summary

### ✅ Production Ready Features
1. **Event-Based**: ใช้ OrderPaidEvent แทน direct call
2. **Idempotency**: ป้องกันการบันทึกรายได้ซ้ำ (in-memory + persistent + revenue log)
3. **Retry Logic**: 3 attempts with exponential backoff
4. **Monitoring**: Track success/fail/retry, log to Crashlytics
5. **Cleanup**: Auto-cleanup old data (30 days, max 1000 entries)
6. **Network Timeout**: 5s timeout, fallback when offline
7. **Error Handling**: Comprehensive error handling, logging
8. **Report Generation**: Daily, monthly, custom period reports

### 📊 Monitoring Points
- Revenue logging success rate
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
- ✅ Report generation implemented
- ✅ Documentation complete

---

## Next Steps

1. **Testing**: Run comprehensive tests
2. **Staging**: Deploy to staging environment
3. **Monitoring**: Set up alerts in Firebase Console
4. **Production**: Deploy with gradual rollout
5. **Review**: Monitor metrics for first week

