# Cric Score Board - Production Deployment Guide

## Complete End-to-End Flow

---

## Phase 1: Pre-Launch Bug Fixes (CRITICAL)

### Bug 1: Scorer Change - RLS Error on `balls` table
**Problem:** When scorer is changed from Phone A to Phone B, Phone B gets `PostgrestException: new row violates row-level security policy for table "balls"`

**Fix:** Run this SQL in Supabase SQL Editor:
```sql
-- Drop existing INSERT policy on balls table
DROP POLICY IF EXISTS "Users can insert balls" ON balls;

-- Create new policy that allows the match scorer OR creator to insert balls
CREATE POLICY "Scorer or creator can insert balls"
  ON balls FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM innings i
      JOIN matches m ON m.id = i.match_id
      WHERE i.id = balls.innings_id
      AND (
        m.scorer_id = auth.uid()
        OR m.created_by = auth.uid()
      )
    )
  );

-- Also update the UPDATE policy for editing balls
DROP POLICY IF EXISTS "Users can update balls" ON balls;
CREATE POLICY "Scorer or creator can update balls"
  ON balls FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM innings i
      JOIN matches m ON m.id = i.match_id
      WHERE i.id = balls.innings_id
      AND (
        m.scorer_id = auth.uid()
        OR m.created_by = auth.uid()
      )
    )
  );

-- Also update DELETE policy
DROP POLICY IF EXISTS "Users can delete balls" ON balls;
CREATE POLICY "Scorer or creator can delete balls"
  ON balls FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM innings i
      JOIN matches m ON m.id = i.match_id
      WHERE i.id = balls.innings_id
      AND (
        m.scorer_id = auth.uid()
        OR m.created_by = auth.uid()
      )
    )
  );
```

### Bug 2: Match Completion Showing 0/0 on Phone B
**Problem:** When scorer changes and Phone B completes the match, final score shows 0/0.
**Root Cause:** Phone B's innings data may not be fully loaded when the completion dialog appears.
**Investigation Needed:** Check `_showInningsCompleteDialog()` and ensure it reads from the database, not local state.

### Bug 3: Match Still Shows LIVE on Phone A After Completion
**Problem:** After Phone B completes the match, Phone A still shows it as LIVE.
**Fix:** The realtime subscription should detect the status change. Verify realtime is enabled on the `matches` table in Supabase.

---

## Phase 2: Google Play Store Deployment

### Step 1: Developer Account ✅ DONE
- Google Play Developer Console: https://play.google.com/console
- One-time fee: $25

### Step 2: App Signing ✅ DONE
- Keystore generated and configured
- Stored at: `C:\Users\Buragadda\upload-keystore.jks`
- key.properties configured in `android/`
- **IMPORTANT: NEVER lose the keystore file or password - you cannot update the app without it**

### Step 3: Build Release AAB ✅ DONE
```bash
flutter build appbundle --release
```
Output: `build/app/outputs/bundle/release/app-release.aab`

### Step 4: Version Management
- Version is in `pubspec.yaml`: `version: 1.0.0+2`
- Format: `major.minor.patch+buildNumber`
- **Every new upload requires incrementing the build number (+N)**
- Example for next update: `version: 1.0.1+3`

### Step 5: Store Listing ✅ DONE
- App name: Cric Score Board
- Category: Sports
- Privacy policy: https://cricscoreboard.com/privacy.html
- Contact email: hb00469838@gmail.com
- Website: https://cricscoreboard.com

### Step 6: Closed Testing (CURRENT PHASE)
- Status: Submitted for review
- **Need 12 testers opted-in for 14 days**
- After approval, share the opt-in link with testers
- Testers install from Play Store (closed track)

### Step 7: Production Release (After 14 Days)
1. Go to Production → "Apply for production"
2. Answer the questionnaire
3. Create new release → upload latest AAB
4. Submit for review (1-3 days)
5. App goes live on Google Play Store!

---

## Phase 3: Post-Launch Checklist

### Monitoring
- [ ] Check Supabase dashboard for database usage
- [ ] Monitor error_logs table for crashes
- [ ] Check Google Play Console for ANRs and crashes
- [ ] Review user ratings and feedback

### Update Process
1. Fix bugs / add features in code
2. Increment version in `pubspec.yaml` (e.g., `1.0.1+3`)
3. Build: `flutter build appbundle --release`
4. Upload new AAB to Production → Create new release
5. Add release notes describing changes
6. Submit for review

### Supabase Monitoring
- Dashboard: https://supabase.com/dashboard/project/flethffednarebpiirrf
- Check: Database size, API requests, Auth users
- Free tier limits: 500MB DB, 1GB storage, 50K monthly active users

---

## Phase 4: Ads Implementation (Future)

### Google AdMob Setup
1. Create account at https://admob.google.com
2. Register app → get App ID
3. Create Interstitial Ad Unit → get Ad Unit ID
4. Add to `android/app/src/main/AndroidManifest.xml`:
```xml
<meta-data
    android:name="com.google.android.gms.ads.APPLICATION_ID"
    android:value="ca-app-pub-XXXXXXXX~XXXXXXXX"/>
```
5. Add dependency: `google_mobile_ads` in pubspec.yaml

### Custom City-Based Ads (Supabase)
- Table: `local_ads` (create SQL provided earlier)
- Flow: After match completion → check city → show local ad OR AdMob fallback
- Admin can manage ads from the app

### Ad Placement
- After match completion (interstitial)
- Priority: Local business ad > Google AdMob

---

## Phase 5: Scaling Checklist

### When to Upgrade Supabase (Pro Plan - $25/month)
- [ ] Database approaching 500MB
- [ ] More than 50K monthly active users
- [ ] Need point-in-time recovery
- [ ] Need daily backups with longer retention
- [ ] Performance issues with concurrent connections

### Future Features to Consider
- [ ] Push notifications (match updates, team invites)
- [ ] In-app purchases (premium features)
- [ ] Tournament bracket visualization
- [ ] Player statistics & leaderboards
- [ ] Match highlights / ball-by-ball commentary sharing

---

## Important Files & Credentials

| Item | Location |
|------|----------|
| Keystore | `C:\Users\Buragadda\upload-keystore.jks` |
| key.properties | `android/key.properties` |
| App Icon | `assets/images/app_icon.png` |
| Supabase Config | `lib/config/supabase_config.dart` |
| Privacy Policy | https://cricscoreboard.com/privacy.html |
| Play Console | https://play.google.com/console |
| Supabase Dashboard | https://supabase.com/dashboard |
| AdMob (future) | https://admob.google.com |

### ⚠️ NEVER share or commit:
- `upload-keystore.jks`
- `key.properties`
- Supabase service role key
- AdMob credentials

---

## Quick Commands

```bash
# Build debug APK
flutter build apk --debug

# Build release AAB for Play Store
flutter build appbundle --release

# Build release APK for direct install
flutter build apk --release

# Run on device
flutter run

# Check for outdated packages
flutter pub outdated

# Regenerate launcher icons
dart run flutter_launcher_icons

# Clean build
flutter clean && flutter pub get
```
