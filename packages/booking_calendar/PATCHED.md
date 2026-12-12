# Vendored `booking_calendar` 1.1.10 — patched for Great Yarmouth Nails

This is a local copy of the published `booking_calendar` 1.1.10 package,
kept under `fe/packages/booking_calendar` and used through a path
dependency in `fe/pubspec.yaml`, so `flutter pub get` never overwrites
the fix below. Do not replace it with the published package without
re-applying the patch — the live booking grid would end at 16:45 again.

## The bug

`lib/src/core/booking_controller.dart`, `_maxServiceFitInADay()`, counted
slots from `DateTimeRange(...).duration.inHours`. `inHours` truncates, so
an opening of 09:00 and a closing of 17:15 (8h15m) became 8 hours:
(8 × 60) / 15 = 32 slots, last start 16:45. The stored procedure already
allows a 17:15 start (closing 18:00, 45-minute service), and the
availability API returns 17:15 as available — only the grid hid it.

## The patch

`_maxServiceFitInADay()` now counts in minutes and adds one slot for the
closing time itself, because the closing time is a valid start:

```dart
openingMinutes = DateTimeRange(...).duration.inMinutes;
return (openingMinutes / bookingService.serviceDuration).floor() + 1;
```

- open 09:00, close 17:15 → 495 min → 33 + 1 = 34 slots → last start 17:15.
- open 09:00, close 18:00 → 540 min → 36 + 1 = 37 slots → last start 18:00
  (the availability API marks 17:30/17:45 as `past_closing`, and
  `calendar.dart` marks any grid slot the API never returns as busy, so
  18:00 shows red, not green).

## Verification

`fe/test/booking_controller_grid_test.dart` (run with `flutter test`):
with close 17:15 the controller produces 34 slots ending at 17:15; with
close 18:00 it produces 37 slots ending at 18:00. The old formula gives
32 slots ending at 16:45 for a 17:15 close.
