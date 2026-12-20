import 'package:booking_calendar/booking_calendar.dart';
import 'package:booking_calendar/src/components/booking_slot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:salonappweb/api/api_manager.dart';
import 'package:salonappweb/api/http/http.dart';
import 'package:salonappweb/provider/booking.provider.dart';
import 'package:salonappweb/ui/booking/calendar.dart';

class _SettingsApi extends MyHttp {
  _SettingsApi(this.settings, this.slots);

  final Map<String, dynamic> settings;
  final List<Map<String, dynamic>> slots;

  @override
  Future<Map<String, dynamic>?> fetchBookingSettings() async => {
        'settings': [settings]
      };

  @override
  Future<List<Map<String, dynamic>>> fetchAvailability({
    required DateTime date,
    String staffKey = 'any',
    int serviceKey = 0,
  }) async =>
      slots;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_GB');
  });

  final originalApi = apiManager;
  tearDown(() {
    apiManager = originalApi;
  });

  Future<void> showCalendar(WidgetTester tester, Map<String, dynamic> settings,
      {List<Map<String, dynamic>> slots = const []}) async {
    apiManager = _SettingsApi(settings, slots);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => BookingProvider(),
        child: const MaterialApp(home: BookingCalendarPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows enabled booking message above calendar', (tester) async {
    await showCalendar(tester, {
      'booking_infor': '  Please call before booking.\nThank you.  ',
      'booking_infor_enabled': '1',
    });

    final message = find.text('Please call before booking.\nThank you.');
    expect(message, findsOneWidget);
    expect(tester.getTopLeft(message).dy,
        lessThan(tester.getTopLeft(find.byType(BookingCalendarPage)).dy + 150));
  });

  testWidgets('hides disabled or empty booking messages', (tester) async {
    await showCalendar(tester, {
      'booking_infor': 'Not shown',
      'booking_infor_enabled': 0,
    });
    expect(find.text('Not shown'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await showCalendar(tester, {
      'booking_infor': '   ',
      'booking_infor_enabled': true,
    });
    expect(find.text('   '), findsNothing);
  });

  testWidgets('long messages remain scrollable on a phone', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final message = List.filled(50, 'Please call before booking.').join('\n');
    await showCalendar(tester, {
      'booking_infor': message,
      'booking_infor_enabled': 1,
    });
    expect(find.text(message), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides fully booked message without making slots available',
      (tester) async {
    await showCalendar(tester, {}, slots: [
      {'slot_time': '09:00', 'available': false, 'reason': 'fully_booked'},
      {'slot_time': '09:15', 'available': false, 'reason': 'staff_busy'},
      {'slot_time': '09:30', 'available': true},
    ]);

    expect(find.textContaining('Fully booked at'), findsNothing);
    expect(find.textContaining('is already booked at 09:15'), findsOneWidget);

    final calendar = tester.widget<BookingCalendar>(find.byType(BookingCalendar));
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    final busySlots = await calendar.getBookingStream(
      start: start,
      end: start.add(const Duration(days: 1)),
    )!.first as List<DateTimeRange>;
    expect(
      busySlots,
      contains(DateTimeRange(
        start: start.add(const Duration(hours: 9)),
        end: start.add(const Duration(hours: 9, minutes: 15)),
      )),
    );
    expect(
      busySlots,
      isNot(contains(DateTimeRange(
        start: start.add(const Duration(hours: 9, minutes: 30)),
        end: start.add(const Duration(hours: 9, minutes: 45)),
      ))),
    );
  });

  testWidgets('time slots stay compact on phone and desktop', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [375.0, 768.0]) {
      tester.view.physicalSize = Size(width, 900);
      await showCalendar(tester, {});

      final slots = find.byType(BookingSlot);
      expect(slots, findsWidgets);
      expect(tester.getSize(slots.first).height, 72);
      expect(tester.getTopLeft(slots.at(0)).dy,
          tester.getTopLeft(slots.at(3)).dy);
      expect(tester.getTopLeft(slots.at(4)).dy -
          tester.getTopLeft(slots.at(0)).dy, 72);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
