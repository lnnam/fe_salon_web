import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:salonappweb/api/api_manager.dart';
import 'package:salonappweb/api/http/http.dart';
import 'package:salonappweb/provider/booking.provider.dart';
import 'package:salonappweb/ui/booking/calendar.dart';

class _SettingsApi extends MyHttp {
  _SettingsApi(this.settings);

  final Map<String, dynamic> settings;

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
      [];
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_GB');
  });

  final originalApi = apiManager;
  tearDown(() {
    apiManager = originalApi;
  });

  Future<void> showCalendar(
      WidgetTester tester, Map<String, dynamic> settings) async {
    apiManager = _SettingsApi(settings);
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
}
