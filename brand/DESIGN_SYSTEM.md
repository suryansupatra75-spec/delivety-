# DropJet Design System

Flutter-ready design tokens, vehicle tier specifications, and core Customer App screen layouts for **DropJet** — on-demand "deliver anything" logistics.

---

## 1. Brand Assets

- **Primary Lockup (Light & Dark):** `brand/logo.svg`
- **Square App / Launcher Icon (512x512):** `brand/logo-icon.svg`
- **Brand Tagline:** *Deliver Anything Fast*

---

## 2. Color Palette

### Core Tokens

| Token | Hex | RGB | Flutter `Color` | Usage |
| :--- | :--- | :--- | :--- | :--- |
| `colorPrimary` | `#4F46E5` | `79, 70, 229` | `Color(0xFF4F46E5)` | Electric Indigo — primary CTAs, active route, selected tier border |
| `colorPrimaryLight` | `#818CF8` | `129, 140, 248` | `Color(0xFF818CF8)` | Indigo highlight, dark-mode interactive accents |
| `colorPrimaryDark` | `#3730A3` | `55, 48, 163` | `Color(0xFF3730A3)` | Pressed CTA state, gradient depth |
| `colorAccent` | `#F59E0B` | `245, 158, 11` | `Color(0xFFF59E0B)` | Signal Amber — surge badges, OTP highlight, live ETA pill |
| `colorAccentSoft` | `#FEF3C7` | `254, 243, 199` | `Color(0xFFFEF3C7)` | Amber tint background for warnings / surge callouts |
| `colorSlate` | `#0F172A` | `15, 23, 42` | `Color(0xFF0F172A)` | Deep Slate — primary headings, dark-mode surface, map pins |
| `colorSlateMuted` | `#64748B` | `100, 116, 139` | `Color(0xFF64748B)` | Secondary labels, vehicle dimensions, helper text |
| `colorSurface` | `#F8FAFC` | `248, 250, 252` | `Color(0xFFF8FAFC)` | Light app background, sheet canvas |
| `colorCard` | `#FFFFFF` | `255, 255, 255` | `Color(0xFFFFFFFF)` | Elevated cards, vehicle option tiles |
| `colorBorder` | `#E2E8F0` | `226, 232, 240` | `Color(0xFFE2E8F0)` | Hairline dividers, unselected card borders |
| `colorSuccess` | `#10B981` | `16, 185, 129` | `Color(0xFF10B981)` | Delivered state, pickup verified, driver online dot |
| `colorDanger` | `#EF4444` | `239, 68, 68` | `Color(0xFFEF4444)` | Overweight error, cancel action, invalid OTP |

### Flutter `ThemeData` Snippet

```dart
import 'package:flutter/material.dart';

class DropJetColors {
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryLight = Color(0xFF818CF8);
  static const Color primaryDark = Color(0xFF3730A3);
  static const Color accent = Color(0xFFF59E0B);
  static const Color accentSoft = Color(0xFFFEF3C7);
  static const Color deepSlate = Color(0xFF0F172A);
  static const Color slateMuted = Color(0xFF64748B);
  static const Color surface = Color(0xFFF8FAFC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color success = Color(0xFF10B981);
  static const Color danger = Color(0xFFEF4444);
}
```

---

## 3. Typography Scale

- **Display / Headings:** `Plus Jakarta Sans` (Weights: `700`, `800`)
- **Body / UI / Tabular Numbers:** `Inter` (Weights: `400`, `500`, `600`, `700`, `tabular-nums` for fares, ETAs, and OTPs)

| Style Token | Font Family | Size | Line Height | Weight | Letter Spacing | Usage |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `displayLarge` | Plus Jakarta Sans | `28sp` | `34sp` | `800` | `-0.8` | Hero greeting, OTP modal header |
| `headlineMedium` | Plus Jakarta Sans | `22sp` | `28sp` | `700` | `-0.5` | Sheet titles, fare total |
| `titleLarge` | Plus Jakarta Sans | `18sp` | `24sp` | `700` | `-0.3` | Vehicle tier name, section headers |
| `titleMedium` | Inter | `16sp` | `22sp` | `600` | `-0.1` | Address input text, primary button label |
| `bodyLarge` | Inter | `15sp` | `22sp` | `400` | `0.0` | Standard body copy, driver notes |
| `bodyMedium` | Inter | `13sp` | `18sp` | `500` | `0.0` | Vehicle specs, distance & ETA pills |
| `labelSmall` | Inter | `11sp` | `14sp` | `600` | `0.6` | Status chips (`IN TRANSIT`), uppercase badges |
| `otpDisplay` | Inter (`tabular-nums`) | `32sp` | `38sp` | `800` | `6.0` | 4-digit Pickup / Delivery OTP boxes |

---

## 4. Spacing, Radii & Elevation

| Token | Value | Usage |
| :--- | :--- | :--- |
| `spaceXS` | `4dp` | Tight icon-to-label gaps |
| `spaceSM` | `8dp` | Inline chip padding, compact rows |
| `spaceMD` | `16dp` | Standard screen horizontal padding, card padding |
| `spaceLG` | `24dp` | Section spacing, bottom-sheet top padding |
| `radiusSM` | `8dp` | Status badges, OTP digit boxes |
| `radiusMD` | `12dp` | Input fields, secondary buttons |
| `radiusLG` | `16dp` | Vehicle cards, primary CTA buttons |
| `radiusSheet` | `24dp` | Draggable bottom sheets (top-left & top-right) |
| `elevationCard` | `0 4px 16px rgba(15, 23, 42, 0.06)` | Floating map cards & active vehicle tile |

---

## 5. Vehicle Tiers (Exact Specifications)

Aligned with backend pricing & dispatch tier IDs:

| Tier Name | Backend ID | Max Weight | Cargo Dimensions (`L x W x H`) | Typical Use Cases |
| :--- | :--- | :--- | :--- | :--- |
| **2-Wheeler** | `bike` | `20 kg` | `40 cm x 40 cm x 40 cm` (1.4 ft cube) | Documents, keys, small parcels, food/pharmacy boxes, urgent intra-city drops |
| **3-Wheeler / Auto** | `three_wheeler` | `500 kg` | `5.5 ft x 4.5 ft x 5.0 ft` | Appliances, wholesale cartons, luggage, market inventory, medium retail stock |
| **Mini Truck 7ft** | `mini_truck` | `750 kg` | `7.0 ft x 4.8 ft x 5.0 ft` | 1BHK shifting, furniture, commercial crates, palletized B2B stock |
| **Pickup 8ft** | `pickup_8ft` | `1200 kg` | `8.0 ft x 5.0 ft x 5.5 ft` | 2BHK+ house moves, heavy hardware, industrial machinery, bulk warehouse loads |

### Tier UI Rules
- Disable and dim (`opacity: 0.45`) any tier whose `maxWeight < enteredPackageWeight`, showing an inline `"Overweight (>X kg)"` pill in `colorDanger`.
- Highlight the lowest-cost eligible tier with a `"Best Value"` badge in `colorSuccess`.

---

## 6. Core Customer App Screen Wireframes

### Screen 1: Home / Quick Book
- **Top Bar (56dp):** DropJet wordmark left, saved addresses / profile avatar right.
- **Full-Bleed Interactive Map (Top ~55%):** Shows live nearby driver pins color-coded by vehicle tier, centered on current GPS pickup pin.
- **Quick Book Bottom Sheet (`radiusSheet: 24dp`, `colorSurface`):**
  1. **Route Card (`colorCard`, `radiusLG`):**
     - Green dot (`#10B981`) -> Pickup address field (with `"Use current GPS"` chip).
     - Vertical connector line -> Amber pin (`#F59E0B`) -> Drop-off address field.
     - Swap button on the right edge.
  2. **Package Quick-Config Row:**
     - Weight stepper / preset chips (`< 5kg`, `20kg`, `100kg+`, custom input).
     - Toggle chips: `Fragile Handling` and `Need Helper`.
  3. **Primary CTA (`height: 54dp`, `colorPrimary`, `radiusLG`):** `"Check Fares & Vehicles"` -> navigates to / expands Vehicle & Quote Sheet.

### Screen 2: Vehicle & Quote Sheet
- **Header:** Route summary (`Pickup -> Dropoff · X.X km · ~XX min`), edit icon, and optional `Surge x1.X` badge in `colorAccentSoft` / `colorAccent` when `surgeMultiplier > 1.0`.
- **Scrollable Vehicle Tier List (4 Cards):**
  - Left: Isometric vehicle icon + Tier Name + ETA (`"4 mins away"`).
  - Middle: Max weight (`"Up to 20 kg"`) + Cargo dimensions.
  - Right: Tabular bold fare (`₹149` / `$14.90`) + `"View breakdown"` link.
  - Selected card gets `2dp` border in `colorPrimary` (`#4F46E5`) and `#EEF2FF` tint.
- **Expandable Fare Breakdown Drawer:**
  - Base Fare, Distance Charge (`perKmRate * km`), Weight Surcharge, Helper Fee, Fragile Fee, Surge Multiplier, Platform Fee (5%), GST (18%), **Total**.
- **Sticky Footer CTA (`colorPrimary`):** `"Book <Vehicle Tier> · ₹<Total>"`.

### Screen 3: Live Tracking + OTP
- **Live Map (Top ~50%):** Animated driver vehicle marker moving along polyline toward pickup (`DRIVER_ASSIGNED` -> `ARRIVED_AT_PICKUP`) and then toward drop-off (`IN_TRANSIT` -> `DELIVERED`).
- **Status Stepper Bar (`colorCard`):**
  - 5-step progress indicator: `Searching` -> `Assigned` -> `Arrived` -> `In Transit` -> `Delivered`.
- **OTP Verification Card (`colorAccentSoft` border `colorAccent`):**
  - **Pre-Pickup (`DRIVER_ASSIGNED` / `ARRIVED_AT_PICKUP`):** Displays **4-digit Pickup OTP** (`otpDisplay` style) with instruction: *"Share this Pickup OTP with driver to start trip"*.
  - **In-Transit (`IN_TRANSIT`):** Displays **4-digit Delivery OTP** with instruction: *"Share Delivery OTP with driver upon receiving parcel"*.
- **Driver & Vehicle Card:**
  - Driver avatar, name, rating (`4.9 ★`), vehicle model & license plate pill, and `Call` / `Share Live Link` icon buttons.
- **Cancel Action (Pre-Pickup Only):**
  - Outlined text button in `colorDanger` (`"Cancel Booking"`), hidden once state reaches `PICKUP_VERIFIED` / `IN_TRANSIT`.
