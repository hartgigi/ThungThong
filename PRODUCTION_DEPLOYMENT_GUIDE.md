# Production Deployment Guide - OrderPrintListener

## สรุปการปรับปรุง Production-Ready

ระบบ `OrderPrintListener` ได้รับการปรับปรุงให้พร้อมสำหรับ production โดยเพิ่ม:

1. ✅ **Firestore Transaction Retry** - Retry 3 ครั้งพร้อม exponential backoff
2. ✅ **Offline Queue Monitoring** - Auto-cleanup และ monitoring
3. ✅ **Persistent Storage Monitoring** - Auto-cleanup และ monitoring
4. ✅ **Network Timeout** - Timeout 5s พร้อม fallback
5. ✅ **Print Error Retry** - Retry 2 ครั้งพร้อม user alerts

---

## Event Flow Diagram

```
┌─────────────────┐
│ Order Created   │
└────────┬────────┘
         │
         ▼
┌─────────────────────────┐
│ OrderEventService       │
│ .emitOrderCreated()     │
└────────┬────────────────┘
         │
         ▼
┌─────────────────────────┐
│ OrderPrintListener      │
│ ._handleOrderCreated()  │
└────────┬────────────────┘
         │
         ├─► [Validation Checks]
         │   ├─ Restaurant ID match?
         │   ├─ Order ID valid?
         │   ├─ Already printing? (in-memory)
         │   ├─ Debounce check (persistent) ⏱️
         │   ├─ Already printed? (persistent) 💾
         │   ├─ Order status = pending?
         │   └─ Printers available?
         │
         ▼
┌─────────────────────────┐
│ Transaction Retry       │ 🔄
│ (max 3 attempts)        │
└────────┬────────────────┘
         │
         ├─► Attempt 1 → Success? → Continue
         ├─► Attempt 2 → Success? → Continue
         ├─► Attempt 3 → Success? → Continue
         └─► All failed → Log error → Skip
         │
         ▼
┌─────────────────────────┐
│ Network Check           │ 🌐
│ (timeout: 5s)           │
└────────┬────────────────┘
         │
         ├─► Success → Continue to print
         └─► Timeout/Error → Fallback to queue
         │
         ▼
┌─────────────────────────┐
│ Printer Assignment      │ 🖨️
│ (primary → auto → all)  │
└────────┬────────────────┘
         │
         ▼
┌─────────────────────────┐
│ Print with Retry        │ 🔄
│ (max 2 attempts)        │
└────────┬────────────────┘
         │
         ├─► Attempt 1 → Success? → Done
         ├─► Attempt 2 → Success? → Done
         └─► All failed → Log error → Alert user
         │
         ▼
┌─────────────────────────┐
│ Result Handling         │
└────────┬────────────────┘
         │
         ├─► Success → Mark as printed (persistent)
         ├─► Queued → Wait for replay
         └─► Failed → Mark to prevent infinite retry
         │
         ▼
┌─────────────────────────┐
│ Monitoring Tasks        │ 📊
│ (every 1 hour)          │
└────────┬────────────────┘
         │
         ├─► Monitor queue → Cleanup >24h
         └─► Monitor storage → Cleanup old data
```

---

## Configuration

### Retry Configuration
```dart
// Transaction retry
static const _maxTransactionRetries = 3;
static const _transactionRetryDelay = Duration(milliseconds: 500);

// Print retry
static const _maxPrintRetries = 2;
static const _printRetryDelay = Duration(seconds: 2);

// Network timeout
static const _networkCheckTimeout = Duration(seconds: 5);
```

### Cleanup Configuration
```dart
// Storage limits
static const _maxPrintedIdsCache = 1000; // Max printed order IDs
static const _oldPrintTimeCleanupDays = 7; // Cleanup print times >7 days

// Queue cleanup
const Duration(hours: 24) // Cleanup queue items >24 hours

// Monitoring interval
const Duration(hours: 1) // Monitor every 1 hour
```

---

## Monitoring Plan

### 📊 Key Metrics

#### 1. Firestore Transaction
- **Metric**: Transaction success rate
- **Target**: > 95%
- **Alert**: < 90%
- **Check**: Firebase Console → Performance → Transactions

#### 2. Offline Queue
- **Metric**: Queue size
- **Target**: < 100 items
- **Alert**: > 200 items
- **Check**: Logs หรือ manual `monitorOfflineQueue()`

#### 3. Persistent Storage
- **Metric**: Printed IDs count
- **Target**: < 800 IDs
- **Alert**: > 900 IDs (near limit)
- **Check**: Logs หรือ manual `monitorPersistentStorage()`

#### 4. Network
- **Metric**: Network check latency
- **Target**: < 2s average
- **Alert**: > 5s (timeout frequency)
- **Check**: Logs (warning logs)

#### 5. Print Operations
- **Metric**: Print success rate
- **Target**: > 95%
- **Alert**: < 90%
- **Check**: Firebase Console → Crashlytics → Logs

---

## Deployment Checklist

### Pre-Deployment ✅

#### Code Quality
- [x] All linter errors fixed
- [x] Error handling implemented
- [x] Retry logic implemented
- [x] Monitoring implemented
- [x] Cleanup implemented

#### Testing
- [ ] Unit tests: Retry logic
- [ ] Unit tests: Cleanup logic
- [ ] Integration tests: Full flow
- [ ] Load tests: 100 orders/min
- [ ] Network failure simulation
- [ ] Storage limit simulation

#### Configuration Review
- [x] Retry counts: 3 (transaction), 2 (print)
- [x] Timeouts: 5s (network)
- [x] Cleanup: 24h (queue), 7 days (print times)
- [x] Monitoring: 1 hour interval

### Deployment 🚀

#### Firebase Setup
- [ ] Crashlytics enabled ✅ (already enabled)
- [ ] Performance Monitoring enabled ✅ (already enabled)
- [ ] Analytics enabled ✅ (already enabled)
- [ ] Firestore indexes (if needed)

#### Monitoring Setup
- [ ] Review Firebase Console alerts
- [ ] Set up custom alerts (optional)
- [ ] Dashboard setup (optional)

#### Rollout
- [ ] Deploy to staging
- [ ] Monitor for 24 hours
- [ ] Deploy to production
- [ ] Monitor closely first 24 hours

### Post-Deployment 📈

#### First 24 Hours
- [ ] Monitor transaction failures hourly
- [ ] Monitor queue size hourly
- [ ] Monitor storage usage hourly
- [ ] Check Crashlytics for errors
- [ ] Review print success rate

#### First Week
- [ ] Daily metrics review
- [ ] Error log analysis
- [ ] User feedback collection
- [ ] Performance optimization (if needed)

---

## Alert Setup (Firebase Console)

### Critical Alerts (Immediate Action)

1. **Transaction Failure Rate > 10%**
   ```
   Condition: Transaction errors / Total transactions > 0.1
   Action: Notify dev team immediately
   Check: Firestore connection, rate limits, indexes
   ```

2. **Queue Size > 200**
   ```
   Condition: Offline queue size > 200 items
   Action: Investigate network issues
   Check: NetworkService, OfflineQueueService replay
   ```

3. **Storage Near Limit (> 900 IDs)**
   ```
   Condition: Printed IDs count > 900
   Action: Review cleanup logic
   Check: Cleanup tasks running, storage cleanup
   ```

4. **Print Failure Rate > 20%**
   ```
   Condition: Print failures / Total prints > 0.2
   Action: Check printer connectivity
   Check: Network status, printer configuration
   ```

### Warning Alerts (Monitor)

1. **Network Timeout Rate > 5%**
   ```
   Condition: Network timeouts / Total checks > 0.05
   Action: Review network check latency
   Check: NetworkService configuration
   ```

2. **High Retry Count**
   ```
   Condition: Average retries per operation > 1.5
   Action: Review retry logic
   Check: Error patterns in logs
   ```

---

## Error Scenarios & Solutions

### Scenario 1: Firestore Transaction Failures
**Symptoms**: 
- Multiple retry attempts
- High transaction failure rate
- "Transaction failed after retries" logs

**Root Causes**:
- Firestore rate limits
- Network instability
- Concurrent transactions

**Solutions**:
1. Review Firestore quotas
2. Check network connectivity
3. Monitor transaction conflicts
4. Adjust retry logic if needed

**Handling**: 
- Logged to Crashlytics ✅
- Returns false (skip print) ✅
- Marked in persistent storage ✅

---

### Scenario 2: Network Timeout
**Symptoms**: 
- Frequent timeout logs
- Queue growing rapidly
- "Network check timeout" warnings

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
- Falls back to offline queue ✅
- Logs timeout events ✅
- Retries when network back ✅

---

### Scenario 3: Storage Full
**Symptoms**: 
- "Storage near limit" alerts
- Storage cleanup frequent
- High storage usage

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

### Scenario 4: Printer Failures
**Symptoms**: 
- High print failure rate
- Multiple retry attempts
- User alerts frequent

**Root Causes**:
- Printer offline
- Network issues
- Printer configuration errors

**Solutions**:
1. Check printer connectivity
2. Review printer configuration
3. Monitor network status
4. User training (printer setup)

**Handling**:
- Retries 2 times ✅
- Logs errors to Crashlytics ✅
- Alerts user via callback ✅
- Marks as printed (prevents infinite retry) ✅

---

## Performance Benchmarks

### Expected Performance

| Metric | Target | Alert Threshold |
|--------|--------|-----------------|
| Transaction Latency | < 500ms | > 1000ms |
| Network Check | < 2s | > 5s (timeout) |
| Print Latency | < 3s/printer | > 10s/printer |
| Queue Processing | < 10 items/min | > 50 items/min |
| Storage Cleanup | < 1s | > 5s |

### Resource Usage

| Resource | Expected | Alert Threshold |
|----------|----------|-----------------|
| Queue Size | < 100 items | > 200 items |
| Storage (IDs) | < 800 IDs | > 900 IDs |
| Storage (Keys) | < 800 keys | > 900 keys |
| Memory | < 50MB | > 100MB |

---

## Code Examples

### Setup (restaurant_home_screen.dart)
```dart
void _setupOrderPrintListener() {
  final restaurantId = user?.restaurantId;
  if (restaurantId == null) return;

  // Initialize listener
  OrderPrintListener().initialize(restaurantId);
  
  // Set error alert callback (optional)
  OrderPrintListener().onPrintErrorAlert = (message, {details}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message, style: TextStyle(fontWeight: FontWeight.bold)),
              if (details != null && details.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(details, style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 5),
        ),
      );
    }
  };
}
```

### Manual Monitoring (optional)
```dart
// Monitor queue
final queueResult = await OrderPrintListener().monitorOfflineQueue();
print('Queue: ${queueResult.queueSize} items, cleaned: ${queueResult.cleanedCount}');

// Monitor storage
final storageResult = await OrderPrintListener().monitorPersistentStorage();
print('Storage: ${storageResult.printedIdsCount}/1000 IDs, near limit: ${storageResult.isNearLimit}');
```

---

## Troubleshooting Guide

### Issue: High Transaction Failures
**Check**:
1. Firebase Console → Firestore → Usage (check quotas)
2. Logs for "Transaction failed after retries"
3. Network connectivity

**Fix**:
- Increase Firestore quotas if needed
- Review retry logic
- Check network stability

---

### Issue: Queue Growing
**Check**:
1. `monitorOfflineQueue()` - queue size
2. Network connectivity
3. OfflineQueueService replay rate

**Fix**:
- Check network connection
- Review queue replay logic
- Manual cleanup if needed

---

### Issue: Storage Near Limit
**Check**:
1. `monitorPersistentStorage()` - printed IDs count
2. Cleanup task logs
3. Storage usage

**Fix**:
- Verify cleanup running
- Adjust storage limit
- Manual cleanup if needed: `clearPersistentStorage()`

---

### Issue: Print Failures
**Check**:
1. Crashlytics logs - print errors
2. Printer connectivity
3. Network status

**Fix**:
- Check printer configuration
- Verify network connection
- Review printer assignment logic

---

## Summary

### ✅ Production Ready Features
1. **Retry Logic**: Transaction (3x) + Print (2x)
2. **Monitoring**: Queue + Storage (hourly)
3. **Cleanup**: Auto-cleanup old data
4. **Error Handling**: Comprehensive error handling
5. **User Alerts**: Optional callback for user notifications
6. **Logging**: Crashlytics integration

### 📊 Monitoring Points
- Transaction success rate
- Queue size & age
- Storage usage
- Network latency
- Print success rate

### 🚀 Ready for Deployment
- ✅ All features implemented
- ✅ Error handling complete
- ✅ Monitoring in place
- ✅ Cleanup automated
- ✅ Documentation complete

---

## Next Steps

1. **Testing**: Run comprehensive tests
2. **Staging**: Deploy to staging environment
3. **Monitoring**: Set up alerts in Firebase Console
4. **Production**: Deploy with gradual rollout
5. **Review**: Monitor metrics for first week

