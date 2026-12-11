# Privacy Policy — SubWard: Subscription Tracker

**Effective Date:** December 9, 2026  
**Last Updated:** December 10, 2026  
**App Name:** SubWard (`com.helpfulbench.subtracker`)  
**Privacy Policy URL:** [https://helpfulbench.com/apps/subward/privacy](https://helpfulbench.com/apps/subward/privacy)  
**Contact:** [support@helpfulbench.com](mailto:support@helpfulbench.com)

---

## Our Privacy Promise

SubWard is built on a simple principle: **your subscriptions belong on your device, not on our servers.**

- **No account or sign-up required.**
- **No bank login or financial account linking — ever.**
- **No email inbox scanning.**
- **No advertising SDKs, no third-party analytics, and no cross-app tracking.**

---

## 1. Data Stored Locally on Your Device

Everything you enter into SubWard — including subscription names, prices, currencies, billing cycles, free-trial dates, notes, payment method labels, currency rate overrides, and reminder settings — is stored **exclusively on your device** using Apple's local SwiftData storage and App Group container (for Home Screen and Lock Screen widgets).

We do not operate a backend server that collects, reads, or stores your subscription list.

---

## 2. On-Device Smart Scan (Camera & Photos)

When you use **Smart Scan** to import subscriptions from a receipt or a screenshot of your Apple Subscriptions screen:

- All text recognition is performed **100% on-device** using Apple's Vision framework.
- Photos selected via Apple's system photo picker (`PhotosPicker`) or captured with the camera are processed temporarily in memory to extract subscription details and are **never uploaded to any server** or shared with any third party.
- Camera permission (`NSCameraUsageDescription`) is requested only if you choose to scan a paper receipt or screen with the camera, and can be revoked at any time in iOS Settings.

---

## 3. In-App Purchases & RevenueCat (Purchase History)

To unlock and restore **SubWard Pro** (Lifetime one-time purchase or Annual subscription), SubWard uses Apple's StoreKit and **RevenueCat** to validate purchase receipts and manage entitlements.

- RevenueCat processes an **anonymous App User ID** and your **Purchase History** (StoreKit receipt / transaction metadata) solely to verify your Pro entitlement and allow you to restore purchases across devices.
- This purchase data is used exclusively for **App Functionality**, is **not linked to your personal identity**, and is **not used for tracking or advertising**.
- For more information, see [RevenueCat's Privacy Policy](https://www.revenuecat.com/privacy) and [Apple's Privacy Policy](https://www.apple.com/legal/privacy/).

---

## 4. Local Notifications & External Links

- **Local Notifications:** Renewal and Free-Trial Radar reminders are scheduled locally on your device via iOS `UserNotifications`. Notification contents never leave your device.
- **Cancel Guides:** When you tap "Open cancel page" in a Cancel Guide, SubWard opens Apple's Subscriptions settings (`apps.apple.com`), other app store billing settings, or the service provider's official management website in Safari. Once you leave SubWard, that website's own privacy policy applies.
- **Broken Link Reports & Support:** If you tap "Report broken link" or contact support, your Mail app opens a pre-filled email draft to `support@helpfulbench.com` containing only what you see on screen (such as the service ID, locale, and app version). Nothing is sent unless you tap Send.

---

## 5. Offline Currency Conversion

SubWard includes a bundled reference exchange rate table so multi-currency totals work completely offline from first launch. You can also set manual per-currency exchange rate overrides locally on your device. No financial data is transmitted to calculate your totals.

---

## 6. Your Control: Export & Delete All Data

You are always in full control of your data:

- **Export:** You can export your subscriptions to CSV at any time (free) or create/restore a full JSON backup (Pro). Exported files are saved only where you choose via the iOS share sheet.
- **Delete All Data:** You can permanently erase all subscription records, preferences, and local widget snapshots in one step from **Settings → Delete All Data**, or by uninstalling the app. Because SubWard requires no account, there is no remote profile to delete.

---

## 7. Children's Privacy

SubWard is not directed at children under 13 (or the applicable age of digital consent in your jurisdiction), and we do not knowingly collect personal information from children.

---

## 8. Changes to This Policy

If we update this Privacy Policy (for example, when optional iCloud sync is introduced in a future version), we will update the "Last Updated" date above and reflect the changes inside the app's Privacy Policy sheet.

---

## 9. Contact Us

If you have any questions about this Privacy Policy or your privacy in SubWard, please contact us at:

**Email:** [support@helpfulbench.com](mailto:support@helpfulbench.com)
