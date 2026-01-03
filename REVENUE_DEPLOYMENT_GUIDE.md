# Revenue & Report System - Deployment Guide

## Overview

คู่มือการ deploy และ monitor Revenue & Report system ที่ใช้ event-based architecture

---

## Architecture Overview

### Event Flow
```
Order Paid → OrderPaidEvent → RevenueListener → Revenue Log → ReportService
```

### Components
- **OrderEventService**: Emit OrderPaidEvent
- **RevenueListener**: Listen to OrderPaidEvent, handle revenue logging
- **ReportService**: Generate revenue reports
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
- [x] Idempotency implemented
- [x] Report generation implemented

### ✅ Configuration
- [x] Retry: 3 attempts, exponential backoff (500ms, 1000ms, 1500ms)
- [x] Network timeout: 5s
- [x] Storage limit: 1000 entries
- [x] Cleanup: 30 days
- [x] Monitoring: 1 hour interval

### ✅ Testing
- [ ] Unit tests: Retry logic
- [ ] Unit tests: Cleanup logic
- [ ] Unit tests: Idempotency
- [ ] Unit tests: Report generation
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
   - Check revenue logging success rate
   - Check storage usage
   - Check Crashlytics for errors
   - Check retry rate
   - Test report generation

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
   - Test report generation
   - Review user feedback

---

## Monitoring Setup

### Firebase Console

#### 1. Crashlytics
- **Location**: Firebase Console → Crashlytics
- **What to Monitor**:
  - Revenue logging errors
  - Network timeout errors
  - Storage cleanup errors

#### 2. Performance Monitoring
- **Location**: Firebase Console → Performance
- **What to Monitor**:
  - Revenue logging latency
  - Report generation latency
  - Network check latency

#### 3. Analytics (Optional)
- **Location**: Firebase Console → Analytics
- **What to Monitor**:
  - Revenue events
  - Order payment events

### Custom Alerts (Recommended)

#### Alert 1: High Revenue Logging Failure Rate
```
Metric: revenue_logging_fail_count / revenue_logging_total_count
Threshold: > 0.1 (10%)
Action: Email/Slack notification to dev team
```

#### Alert 2: Storage Near Limit
```
Metric: revenue_log_storage_entries_count
Threshold: > 900
Action: Email/Slack notification to dev team
```

#### Alert 3: High Retry Rate
```
Metric: revenue_logging_retry_count / revenue_logging_total_count
Threshold: > 0.2 (20%)
Action: Email/Slack notification to dev team
```

---

## Metrics to Monitor

### Daily Metrics

#### 1. Revenue Logging Success Rate
- **Formula**: `success_count / (success_count + fail_count) * 100`
- **Target**: > 95%
- **Alert**: < 90%
- **Location**: Crashlytics logs (every 1 hour)

#### 2. Revenue Logging Retry Rate
- **Formula**: `retry_count / total_count * 100`
- **Target**: < 10%
- **Alert**: > 20%
- **Location**: Crashlytics logs (every 1 hour)

#### 3. Storage Usage
- **Metric**: Revenue log entries count
- **Target**: < 800 entries
- **Alert**: > 900 entries
- **Location**: Crashlytics logs (every 1 hour)

#### 4. Network Timeout Rate
- **Formula**: `timeout_count / total_checks * 100`
- **Target**: < 5%
- **Alert**: > 10%
- **Location**: Crashlytics warning logs

### Weekly Metrics

#### 1. Average Revenue Logging Latency
- **Target**: < 100ms
- **Alert**: > 500ms
- **Location**: Performance Monitoring

#### 2. Average Report Generation Time
- **Target**: < 500ms
- **Alert**: > 2s
- **Location**: Performance Monitoring

#### 3. Cleanup Effectiveness
- **Metric**: Cleaned count per week
- **Target**: > 0 (if there's old data)
- **Location**: Crashlytics logs

---

## Troubleshooting Guide

### Issue 1: High Revenue Logging Failure Rate

**Symptoms**:
- Success rate < 90%
- High fail count
- Multiple retry attempts

**Diagnosis**:
1. Check Crashlytics for error patterns
2. Check network connectivity
3. Check storage capacity
4. Check JSON encoding

**Solutions**:
1. **Storage Full**:
   - Check SharedPreferences storage
   - Review cleanup logic
   - Increase storage limit if needed

2. **Network Issues**:
   - Review network infrastructure
   - Check firewall rules
   - Monitor DNS resolution

3. **JSON Encoding Issues**:
   - Review JSON encoding logic
   - Check data structure
   - Test encoding manually

4. **Retry Logic Issues**:
   - Review retry configuration
   - Check retry delay
   - Adjust if needed

---

### Issue 2: Storage Near Limit

**Symptoms**:
- Storage usage > 900 entries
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
- Revenue logs skipped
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

### Issue 4: Duplicate Revenue Entries

**Symptoms**:
- Same order logged multiple times
- Revenue totals incorrect

**Diagnosis**:
1. Check idempotency logs
2. Check persistent storage
3. Check revenue log entries

**Solutions**:
1. **Idempotency Not Working**:
   - Check idempotency logic
   - Verify persistent storage
   - Review in-memory tracking

2. **Storage Issues**:
   - Check SharedPreferences
   - Verify storage keys
   - Test storage operations

3. **Race Conditions**:
   - Review concurrent processing
   - Check event handling
   - Verify locking mechanisms

---

### Issue 5: Report Generation Errors

**Symptoms**:
- Reports not generating
- Incorrect totals
- Missing entries

**Diagnosis**:
1. Check revenue log entries
2. Check date filtering
3. Check calculation logic

**Solutions**:
1. **Missing Entries**:
   - Check revenue log storage
   - Verify entries are saved
   - Test storage retrieval

2. **Date Filtering Issues**:
   - Review date filtering logic
   - Check date comparison
   - Test date ranges

3. **Calculation Issues**:
   - Review calculation logic
   - Check total revenue calculation
   - Test calculations manually

---

## Performance Tuning

### Optimize Revenue Logging Latency

1. **Reduce Storage Operations**
   - Batch storage operations
   - Cache frequently accessed data
   - Use async operations

2. **Optimize JSON Encoding**
   - Minimize data size
   - Use efficient encoding
   - Cache encoded data if possible

3. **Optimize Network Checks**
   - Cache network status
   - Reduce timeout if network is fast
   - Use cached result when available

### Optimize Report Generation

1. **Cache Report Data**
   - Cache recent reports
   - Use incremental updates
   - Pre-calculate summaries

2. **Optimize Data Retrieval**
   - Use efficient queries
   - Filter data early
   - Limit result size

3. **Optimize Calculations**
   - Cache calculations
   - Use efficient algorithms
   - Parallel processing if possible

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
- [ ] Revenue logging success rate (target: > 95%)
- [ ] Retry rate (target: < 10%)
- [ ] Storage usage (target: < 800 entries)
- [ ] Network timeout rate (target: < 5%)
- [ ] Cleanup effectiveness
- [ ] Report generation accuracy

#### Issues to Address
- [ ] High failure rate
- [ ] Storage issues
- [ ] Network timeout issues
- [ ] Report generation issues
- [ ] User feedback

### Month 1 Review

#### Long-term Metrics
- [ ] Average revenue logging latency
- [ ] Peak load performance
- [ ] Storage growth rate
- [ ] Error patterns
- [ ] Report usage patterns

#### Optimizations
- [ ] Tune retry logic
- [ ] Optimize storage cleanup
- [ ] Improve network handling
- [ ] Enhance report generation
- [ ] Enhance monitoring

---

## Summary

### ✅ Ready for Production
- [x] Monitoring implemented
- [x] Error handling complete
- [x] Cleanup automated
- [x] Idempotency implemented
- [x] Report generation implemented
- [x] Documentation complete

### 📊 Monitoring Points
- Revenue logging success rate
- Retry rate
- Storage usage
- Network timeout rate
- Cleanup effectiveness
- Report generation accuracy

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
- **Documentation**: See `REVENUE_PRODUCTION_READY.md`

---

**Last Updated**: 2024
**Version**: 1.0.0

