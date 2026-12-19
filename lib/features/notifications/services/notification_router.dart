import 'package:flutter/material.dart';

import '../../../core/routes/app_route_generator.dart';
import '../../wallet/presentation/screens/wallet_screen.dart';

/// Opens the screen a notification of [type] points to.
///
/// Shared by the in-app notifications list and push taps (system tray, cold
/// start) so both land on the same page. Returns false when the type has no
/// target screen.
bool openNotificationTarget(
  NavigatorState navigator,
  String? type,
  Map<String, dynamic> data,
) {
  String? id(List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  switch (type) {
    case 'booking':
    case 'BOOKING_CONFIRMED':
    case 'BOOKING_REMINDER':
    case 'BOOKING_END':
    case 'BOOKING_CANCELLED':
    case 'TICKETS_ISSUED':
    case 'RATING_REQUEST':
      final bookingId = id(['bookingId']);
      if (bookingId == null) return false;
      navigator.pushNamed(
        AppRoutes.bookingDetails,
        arguments: {'bookingId': bookingId},
      );
      return true;
    case 'trip':
    case 'TRIP_STATUS':
      final tripId = id(['tripId', 'tripRequestId', 'requestId']);
      if (tripId == null) return false;
      navigator.pushNamed(
        AppRoutes.schoolTripsDetails,
        arguments: {'requestId': tripId},
      );
      return true;
    case 'offer':
    case 'PROMO':
      navigator.pushNamed(AppRoutes.offers);
      return true;
    case 'EXPIRY_REMINDER':
      // The server sends the id of whichever one is about to expire.
      for (final (key, route, arg) in [
        (
          'subscriptionPurchaseId',
          AppRoutes.subscriptionDetails,
          'purchaseId',
        ),
        ('offerBookingId', AppRoutes.offerBookingDetails, 'bookingId'),
        ('bookingId', AppRoutes.bookingDetails, 'bookingId'),
      ]) {
        final value = id([key]);
        if (value == null) continue;
        navigator.pushNamed(route, arguments: {arg: value});
        return true;
      }
      return false;
    case 'SUBSCRIPTION_PURCHASE_SUCCESS':
      final purchaseId = id(['subscriptionPurchaseId', 'purchaseId']);
      if (purchaseId != null) {
        navigator.pushNamed(
          AppRoutes.subscriptionDetails,
          arguments: {'purchaseId': purchaseId},
        );
      } else {
        navigator.pushNamed(AppRoutes.mySubscriptions);
      }
      return true;
    case 'OFFER_PURCHASE_SUCCESS':
      final bookingId = id(['offerBookingId', 'bookingId']);
      if (bookingId != null) {
        navigator.pushNamed(
          AppRoutes.offerBookingDetails,
          arguments: {'bookingId': bookingId},
        );
      } else {
        navigator.pushNamed(AppRoutes.myOfferBookings);
      }
      return true;
    case 'WALLET_RECHARGED':
    case 'WALLET_REWARD_CREDITED':
      navigator.push<void>(
        MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
      );
      return true;
    case 'GIFT_INVITE':
      // The recipient can't view gift details before claiming (API returns
      // 403), so open the claim screen with the link's token instead.
      final claimUrl = id(['claimUrl', 'deepLinkUrl']);
      final token = claimUrl == null
          ? null
          : Uri.tryParse(claimUrl)?.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        navigator.pushNamed(
          AppRoutes.giftClaimPreview,
          arguments: {'token': token},
        );
      } else {
        navigator.pushNamed(AppRoutes.myGifts);
      }
      return true;
    case 'GIFT_CLAIMED':
    case 'GIFT_EXPIRED':
      final giftOrderId = id(['giftOrderId']);
      if (giftOrderId != null) {
        navigator.pushNamed(
          AppRoutes.giftDetails,
          arguments: {'giftOrderId': giftOrderId},
        );
      } else {
        navigator.pushNamed(AppRoutes.myGifts);
      }
      return true;
    default:
      return false;
  }
}
