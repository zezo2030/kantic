class ApiConstants {
  // Base URL - Choose the appropriate one based on your setup:
  // For production server:
  // static const String baseUrl = 'http://192.168.1.5:3000/api/v1';

  // For Android emulator:
  // static const String baseUrl = 'http://10.0.2.2:3000/api/v1';

  // For iOS simulator (if needed):
  // static const String baseUrl = 'http://localhost:3000/api/v1';

  // For physical device on same network (replace with your computer's IP):
  // `flutter run` (debug/profile) talks to the demo server; release builds to
  // production. --dart-define=API_HOST=<url> overrides both.
  static const String appBaseUrl = String.fromEnvironment(
    'API_HOST',
    defaultValue: bool.fromEnvironment('dart.vm.product')
        ? 'https://kinetic-app-sa.org'
        : 'https://demo.kinetic-app-sa.org',
  );
  static const String baseUrl = '$appBaseUrl/api/v1';
  static const String giftCustomSchemeBaseUrl = 'loopmsq://gift/claim';

  static void printEndpoints() {}

  // App version / force-update check.
  // Expected response (optionally wrapped in a `data` object):
  //   { "minRequiredVersion": "2.1.0", "storeUrl": "https://...", "message": "" }
  static const String appVersionEndpoint = '/app/version';

  // Authentication Endpoints
  static const String loginEndpoint = '/auth/login';
  static const String registerEndpoint = '/auth/register';
  static const String sendOtpEndpoint = '/auth/otp/send';
  static const String verifyOtpEndpoint = '/auth/otp/verify';
  static const String registerSendOtpEndpoint = '/auth/register/otp/send';
  static const String registerVerifyOtpEndpoint = '/auth/register/otp/verify';
  static const String completeRegistrationEndpoint = '/auth/register/complete';
  static const String profileEndpoint = '/auth/me';
  static const String refreshTokenEndpoint = '/auth/refresh';
  static const String emailConfigEndpoint = '/auth/email-config';
  static const String updateLanguageEndpoint = '/auth/language';
  static const String forgotPasswordSendOtpEndpoint =
      '/auth/forgot-password/otp/send';
  static const String forgotPasswordResetEndpoint =
      '/auth/forgot-password/reset';

  // User Profile Endpoints
  static const String updateProfileEndpoint = '/users/profile';
  static const String deleteAccountEndpoint = '/users/profile';

  // Coupon Endpoints
  static const String couponPreviewEndpoint = '/coupons/preview';
  static const String couponApplicableEndpoint = '/coupons/applicable';

  // Wallet Endpoints
  static const String walletBalanceEndpoint = '/wallets/me';
  static const String walletTransactionsEndpoint = '/wallets/me/transactions';
  static const String walletRechargeEndpoint = '/wallets/recharge';

  // Loyalty Endpoints
  static const String loyaltyMeEndpoint = '/loyalty/me';
  static const String loyaltyRedeemTicketEndpoint = '/loyalty/redeem-ticket';

  // Referrals Endpoints
  static const String referralMeEndpoint = '/referrals/me';
  static const String referralAttributeEndpoint = '/referrals/attribute';

  // Home Endpoints
  static const String homeEndpoint = '/home';
  static const String branchDetailsEndpoint = '/content/branches';
  static const String branchesEndpoint = '/content/branches';

  // Subscriptions
  static String branchSubscriptionPlans(String branchId) =>
      '/branches/$branchId/subscription-plans';
  static const String subscriptionPurchasesEndpoint = '/subscription-purchases';
  static const String subscriptionUploadHolderPhotoEndpoint =
      '/subscription-purchases/upload-holder-photo';
  static const String subscriptionQuoteEndpoint =
      '/subscription-purchases/quote';
  static const String mySubscriptionsEndpoint = '/subscription-purchases/me';
  static String subscriptionPurchaseDetails(String id) =>
      '/subscription-purchases/$id';
  static String subscriptionPurchaseUsageLogs(String id) =>
      '/subscription-purchases/$id/usage-logs';

  // Offer products & bookings (catalog offers, not booking discounts)
  static String branchOfferProducts(String branchId) =>
      '/branches/$branchId/offer-products';
  static const String offerBookingsEndpoint = '/offer-bookings';
  static const String offerQuoteEndpoint = '/offer-bookings/quote';
  static String offerBookingDetails(String id) => '/offer-bookings/$id';
  static String offerBookingTickets(String id) => '/offer-bookings/$id/tickets';

  // Gift orders
  static const String giftOrdersEndpoint = '/gift-orders';
  static const String giftOrdersQuoteEndpoint = '/gift-orders/quote';
  static const String mySentGiftsEndpoint = '/gift-orders/me/sent';
  static const String myReceivedGiftsEndpoint = '/gift-orders/me/received';
  static String giftOrderDetails(String id) => '/gift-orders/$id';
  static const String giftResolveClaimEndpoint = '/gift-orders/claim/resolve';
  static String giftOrderClaim(String id) => '/gift-orders/$id/claim';
  static String giftOrderResendInvite(String id) =>
      '/gift-orders/$id/resend-invite';
  static String giftOrderCancel(String id) => '/gift-orders/$id/cancel';

  static String paymentDetails(String paymentId) => '/payments/$paymentId';

  // Event Requests Endpoints
  static const String eventsConfigEndpoint = '/events/config';
  static const String eventsRequestsEndpoint = '/events/requests';
  static const String eventsRequestsCreateEndpoint = '/events/requests';
  static String eventsRequestDetailEndpoint(String id) =>
      '/events/requests/$id';

  /// School trips public config (add-ons, time slots for date).
  static const String tripsConfigEndpoint = '/trips/config';

  // Support Tickets Endpoints
  static const String supportEndpoint = '/support';
  static String supportById(String id) => '/support/$id';
  static String supportReply(String id) => '/support/$id/reply';

  // Notifications Endpoints
  static const String notificationsEndpoint = '/notifications';
  static const String notificationsUnreadCountEndpoint =
      '/notifications/unread-count';
  static const String registerDeviceEndpoint = '/notifications/register-device';
  static const String unregisterDeviceEndpoint =
      '/notifications/unregister-device';

  // Headers
  static const String contentTypeHeader = 'Content-Type';
  static const String authorizationHeader = 'Authorization';
  static const String applicationJson = 'application/json';
  static const String bearerPrefix = 'Bearer ';

  // Timeouts
  static const int connectTimeout = 30000; // 30 seconds
  static const int receiveTimeout = 30000; // 30 seconds
  static const int sendTimeout = 30000; // 30 seconds

  // Tap Payments Configuration
  // Test Public Key - Replace with production key when ready
  static const String tapPublicKey = 'pk_test_uwXLKNceB0YZfmVD8xlITM2z';

  // Moyasar publishable key used by Flutter checkout UI.
  static const String moyasarPublishableKey = String.fromEnvironment(
    'MOYASAR_PUBLISHABLE_KEY',
    defaultValue: 'pk_live_MqWVTBDEFeYy2hDWKuizsB2DntZqBRgoWukAcoYz',
  );

  // Apple Pay configuration for Moyasar checkout (iOS only).
  static const String moyasarApplePayMerchantId = String.fromEnvironment(
    'MOYASAR_APPLE_PAY_MERCHANT_ID',
    defaultValue: 'merchant.com.kantic.app',
  );
  static const String moyasarApplePayLabel = String.fromEnvironment(
    'MOYASAR_APPLE_PAY_LABEL',
    defaultValue: 'Kantic',
  );

  static const String moyasarSamsungPayServiceId = String.fromEnvironment(
    'MOYASAR_SAMSUNG_PAY_SERVICE_ID',
    defaultValue: 'e701466e218644048236c7',
  );

  static const String moyasarSamsungPayMerchantName = String.fromEnvironment(
    'MOYASAR_SAMSUNG_PAY_MERCHANT_NAME',
    defaultValue: 'Kantic',
  );
}
