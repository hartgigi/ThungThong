# Notification System - Deployment Guide

## Overview

คู่มือการ deploy และ monitor Notification system ที่ใช้ event-based architecture

---

## Architecture Overview

### Event Flow
```
Order Created → OrderCreatedEvent → NotificationListener → NotificationService
                                                              ├─ Push Notification
                                                              ├─ TTS
                                                              └─ Sound
```

### Components
- **OrderEventService**: Emit events (OrderCreatedEvent, OrderStatusChangedEvent)
- **NotificationListener**: Listen to events, handle notification logic
- **NotificationService**: Send notifications (Push, TTS, Sound)
- **NetworkService**: Check network connectivity
- **LoggerService**: Log metrics to Crashlytics

---

## Pre-Deployment Checklist

### ✅ Code Quality
- [x] All linter errors fixed
- [x] Error handling implemented
- [x] Retry logic implemented
- [x] Monitoring implemented
- [x] Cleanup implemented

### ✅ Configuration
- [x] Retry: 2 attempts, 1s delay
- [x] Network timeout: 5s
- [x] Debounce: 500ms
- [x] Storage limit: 1000 IDs
- [x] Cleanup: 7 days
- [x] Monitoring: 1 hour interval

### ✅ Testing
- [ ] Unit tests: Retry logic
- [ ] Unit tests: Cleanup logic
- [ ] Integration tests: Full flow
- [ ] Load tests: 100 orders/min
- [ ] Network failure simulation
- [ ] Storage limit simulation

---

## Deployment Steps

### Step 1: Staging Deployment

1. **Build for staging**
   ```bash
   flutter build apk --release
   # หรือ
   flutter build ios --release
   ```

2. **Deploy to staging environment**
   - Upload APK/IPA to staging
   - Test on staging devices

3. **Monitor for 24 hours**
   - Check notification success rate
   - Check storage usage
   - Check Crashlytics for errors
   - Check retry rate

### Step 2: Production Deployment

1. **Build for production**
   ```bash
   flutter build apk --release --obfuscate --split-debug-info=./debug-info
   # หรือ
   flutter build ios --release
   ```

2. **Deploy to production**
   - Upload to Google Play / App Store
   - Gradual rollout (recommended: 10% → 50% → 100%)

3. **Monitor closely first 24 hours**
   - Monitor metrics hourly
   - Check Crashlytics for errors
   - Review user feedback

---

## Monitoring Setup

### Firebase Console

#### 1. Crashlytics
- **Location**: Firebase Console → Crashlytics
- **What to Monitor**:
  - Notification errors
  - Network timeout errors
  - Storage cleanup errors

#### 2. Performance Monitoring
- **Location**: Firebase Console → Performance
- **What to Monitor**:
  - Notification latency
  - Network check latency

#### 3. Analytics (Optional)
- **Location**: Firebase Console → Analytics
- **What to Monitor**:
  - Notification events
  - User engagement

### Custom Alerts (Recommended)

#### Alert 1: High Notification Failure Rate
```
Metric: notification_fail_count / notification_total_count
Threshold: > 0.1 (10%)
Action: Email/Slack notification to dev team
```

#### Alert 2: Storage Near Limit
```
Metric: notification_storage_ids_count
Threshold: > 900
Action: Email/Slack notification to dev team
```

#### Alert 3: High Retry Rate
```
Metric: notification_retry_count / notification_total_count
Threshold: > 0.2 (20%)
Action: Email/Slack notification to dev team
```

---

## Metrics to Monitor

### Daily Metrics

#### 1. Notification Success Rate
- **Formula**: `success_count / (success_count + fail_count) * 100`
- **Target**: > 95%
- **Alert**: < 90%
- **Location**: Crashlytics logs (every 1 hour)

#### 2. Notification Retry Rate
- **Formula**: `retry_count / total_count * 100`
- **Target**: < 10%
- **Alert**: > 20%
- **Location**: Crashlytics logs (every 1 hour)

#### 3. Storage Usage
- **Metric**: Notified IDs count
- **Target**: < 800 IDs
- **Alert**: > 900 IDs
- **Location**: Crashlytics logs (every 1 hour)

#### 4. Network Timeout Rate
- **Formula**: `timeout_count / total_checks * 100`
- **Target**: < 5%
- **Alert**: > 10%
- **Location**: Crashlytics warning logs

### Weekly Metrics

#### 1. Average Notification Latency
- **Target**: < 1s
- **Alert**: > 3s
- **Location**: Performance Monitoring

#### 2. Cleanup Effectiveness
- **Metric**: Cleaned count per week
- **Target**: > 0 (if there's old data)
- **Location**: Crashlytics logs

---

## Troubleshooting Guide

### Issue 1: High Notification Failure Rate

**Symptoms**:
- Success rate < 90%
- High fail count
- Multiple retry attempts

**Diagnosis**:
1. Check Crashlytics for error patterns
2. Check network connectivity
3. Check FCM service status
4. Check notification permissions

**Solutions**:
1. **FCM Service Down**:
   - Check Firebase Console → Cloud Messaging
   - Check FCM service status
   - Wait for service recovery

2. **Network Issues**:
   - Review network infrastructure
   - Check firewall rules
   - Monitor DNS resolution

3. **Permission Issues**:
   - Check notification permissions
   - Review permission request flow
   - Test on different devices

4. **Retry Logic Issues**:
   - Review retry configuration
   - Check retry delay
   - Adjust if needed

---

### Issue 2: Storage Near Limit

**Symptoms**:
- Storage usage > 900 IDs
- "Storage near limit" alerts
- Cleanup not working

**Diagnosis**:
1. Check cleanup logs
2. Check monitoring timer
3. Check cleanup logic

**Solutions**:
1. **Cleanup Not Running**:
   - Check monitoring timer
   - Verify cleanup is called
   - Restart app if needed

2. **Storage Limit Too Low**:
   - Review storage limit (currently 1000)
   - Increase if needed
   - Monitor after increase

3. **Cleanup Logic Issues**:
   - Review cleanup code
   - Check date parsing
   - Test cleanup manually

---

### Issue 3: Network Timeout

**Symptoms**:
- Frequent timeout logs
- Notifications skipped
- High timeout rate

**Diagnosis**:
1. Check network connectivity
2. Check timeout configuration
3. Check network check logic

**Solutions**:
1. **Slow Network**:
   - Review network infrastructure
   - Check firewall rules
   - Monitor DNS resolution

2. **Timeout Too Short**:
   - Review timeout (currently 5s)
   - Increase if needed
   - Monitor after increase

3. **Network Check Issues**:
   - Review NetworkService
   - Check connectivity plugin
   - Test on different networks

---

### Issue 4: Notifications Not Arriving

**Symptoms**:
- No notifications received
- Success count = 0
- No errors in logs

**Diagnosis**:
1. Check NotificationListener initialization
2. Check event emission
3. Check NotificationService

**Solutions**:
1. **Listener Not Initialized**:
   - Check RestaurantHomeScreen initialization
   - Verify restaurant ID
   - Check listener setup

2. **Events Not Emitted**:
   - Check DatabaseService.createOrder
   - Verify OrderEventService
   - Check event listeners

3. **NotificationService Issues**:
   - Check NotificationService.initialize()
   - Verify permissions
   - Test notification manually

---

## Performance Tuning

### Optimize Notification Latency

1. **Reduce Debounce Duration**
   - Current: 500ms
   - Can reduce to 200ms if needed
   - Monitor for duplicate notifications

2. **Optimize Network Check**
   - Cache network status
   - Reduce timeout if network is fast
   - Use cached result when available

3. **Optimize Storage Operations**
   - Batch storage operations
   - Use async operations
   - Cache frequently accessed data

### Optimize Storage Usage

1. **Increase Cleanup Frequency**
   - Current: Every 1 hour
   - Can reduce to 30 minutes if needed
   - Monitor cleanup performance

2. **Reduce Storage Limit**
   - Current: 1000 IDs
   - Can reduce if order volume is low
   - Monitor for false positives

3. **Optimize Storage Keys**
   - Use shorter keys
   - Remove unnecessary data
   - Compress data if possible

---

## Rollback Plan

### If Issues Occur

1. **Immediate Actions**:
   - Check Crashlytics for errors
   - Review metrics
   - Identify root cause

2. **Temporary Fixes**:
   - Increase retry count
   - Increase timeout
   - Disable problematic features

3. **Rollback Steps**:
   - Revert to previous version
   - Monitor after rollback
   - Fix issues before redeploy

### Rollback Checklist
- [ ] Identify root cause
- [ ] Assess impact
- [ ] Decide on rollback
- [ ] Revert code
- [ ] Deploy previous version
- [ ] Monitor after rollback
- [ ] Fix issues
- [ ] Plan redeploy

---

## Post-Deployment Review

### Week 1 Review

#### Metrics to Review
- [ ] Notification success rate (target: > 95%)
- [ ] Retry rate (target: < 10%)
- [ ] Storage usage (target: < 800 IDs)
- [ ] Network timeout rate (target: < 5%)
- [ ] Cleanup effectiveness

#### Issues to Address
- [ ] High failure rate
- [ ] Storage issues
- [ ] Network timeout issues
- [ ] User feedback

### Month 1 Review

#### Long-term Metrics
- [ ] Average notification latency
- [ ] Peak load performance
- [ ] Storage growth rate
- [ ] Error patterns

#### Optimizations
- [ ] Tune retry logic
- [ ] Optimize storage cleanup
- [ ] Improve network handling
- [ ] Enhance monitoring

---

## Summary

### ✅ Ready for Production
- [x] Monitoring implemented
- [x] Error handling complete
- [x] Cleanup automated
- [x] Documentation complete

### 📊 Monitoring Points
- Notification success rate
- Retry rate
- Storage usage
- Network timeout rate
- Cleanup effectiveness

### 🚀 Deployment Steps
1. Deploy to staging
2. Monitor for 24 hours
3. Deploy to production (gradual rollout)
4. Monitor closely first 24 hours
5. Review metrics weekly

---

## Support & Maintenance

### Regular Maintenance
- **Daily**: Review metrics, check alerts
- **Weekly**: Review trends, optimize if needed
- **Monthly**: Review long-term metrics, plan improvements

### Contact
- **Dev Team**: For technical issues
- **Firebase Support**: For Firebase-related issues
- **Documentation**: See `NOTIFICATION_PRODUCTION_READY.md`

---

**Last Updated**: 2024
**Version**: 1.0.0

