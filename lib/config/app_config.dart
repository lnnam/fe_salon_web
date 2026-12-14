class AppConfig {
  static const api_url = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://apiclient.greatyarmouthnails.com',
  );
  static const api_url_login = '$api_url/api/auth/signin';
  //static const api_url_booking_home = '$api_url/api/booking/list';
  static const api_url_booking_staff = '$api_url/api/booking/staff';
  static const api_url_booking_service = '$api_url/api/booking/service';
  static const api_url_booking_customer = '$api_url/api/booking/customer';
  static const api_url_bookingweb_save = '$api_url/api/booking/websave';
  static const api_url_booking_del = '$api_url/api/booking/customer/cancel';
  // Owner delete uses a different endpoint (DELETE /api/booking/del/:pkey).
  // NOTE: deleteBooking() used to DELETE ${api_url_booking_del}/<id>, a route
  // that does not exist on the backend, so every owner delete failed with
  // 404 and the app showed "Failed to cancel booking. Please try again."
  static const api_url_booking_del_owner = '$api_url/api/booking/del';
  static const api_url_booking_getavailability =
      '$api_url/api/booking/getavailability';
  static const api_url_customer_profile =
      '$api_url/api/booking/customer/profile';
  static const api_url_customer_reset_password =
      '$api_url/api/booking/customer/reset-password';
  static const api_url_customer_bookings =
      '$api_url/api/booking/customer/bookings';
  static const api_url_customer_login = '$api_url/api/booking/customer/login';
  static const api_url_customer_cancel_booking =
      '$api_url/api/booking/customer/cancel';
  static const api_url_customer_register_member =
      '$api_url/api/booking/customer/register-member';
  static const api_url_customer_register =
      '$api_url/api/booking/customer/register';
  static const api_url_booking_send_confirmation =
      '$api_url/api/booking/send-confirmation';
  static const api_url_booking_settings = '$api_url/api/booking/setting';
  // Application display name
  static const appName = 'USA NAILS GT-YARMOUTH';
}
