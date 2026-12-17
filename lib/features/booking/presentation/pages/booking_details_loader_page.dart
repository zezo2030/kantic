import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../activities/data/bookings_api.dart';
import '../../data/models/booking_model.dart';
import 'booking_details_page.dart';

/// Opens [BookingDetailsPage] from just a booking id (notification taps).
class BookingDetailsLoaderPage extends StatefulWidget {
  const BookingDetailsLoaderPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<BookingDetailsLoaderPage> createState() =>
      _BookingDetailsLoaderPageState();
}

class _BookingDetailsLoaderPageState extends State<BookingDetailsLoaderPage> {
  late Future<BookingModel> _booking;

  @override
  void initState() {
    super.initState();
    _booking = BookingsApi().getBookingById(widget.bookingId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BookingModel>(
      future: _booking,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return BookingDetailsPage(booking: snapshot.data!);
        }
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: snapshot.hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('error_loading_data'.tr()),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => setState(() {
                          _booking =
                              BookingsApi().getBookingById(widget.bookingId);
                        }),
                        child: Text('retry'.tr()),
                      ),
                    ],
                  )
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
