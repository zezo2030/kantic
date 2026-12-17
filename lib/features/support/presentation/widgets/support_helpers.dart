import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/support_ticket_model.dart';

String ticketStatusLabel(TicketStatus status) {
  switch (status) {
    case TicketStatus.open:
      return 'support_status_open'.tr();
    case TicketStatus.inProgress:
      return 'support_status_in_progress'.tr();
    case TicketStatus.waitingForCustomer:
      return 'support_status_waiting_customer'.tr();
    case TicketStatus.resolved:
      return 'support_status_resolved'.tr();
    case TicketStatus.closed:
      return 'support_status_closed'.tr();
  }
}

Color ticketStatusColor(TicketStatus status) {
  switch (status) {
    case TicketStatus.open:
      return AppColors.infoColor;
    case TicketStatus.inProgress:
      return AppColors.warningColor;
    case TicketStatus.waitingForCustomer:
      return AppColors.luxuryGold;
    case TicketStatus.resolved:
      return AppColors.successColor;
    case TicketStatus.closed:
      return AppColors.greyMedium;
  }
}

String ticketCategoryLabel(TicketCategory category) {
  switch (category) {
    case TicketCategory.booking:
      return 'support_category_booking'.tr();
    case TicketCategory.payment:
      return 'support_category_payment'.tr();
    case TicketCategory.technical:
      return 'support_category_technical'.tr();
    case TicketCategory.complaint:
      return 'support_category_complaint'.tr();
    case TicketCategory.suggestion:
      return 'support_category_suggestion'.tr();
    case TicketCategory.other:
      return 'support_category_other'.tr();
  }
}

String ticketPriorityLabel(TicketPriority priority) {
  switch (priority) {
    case TicketPriority.low:
      return 'support_priority_low'.tr();
    case TicketPriority.medium:
      return 'support_priority_medium'.tr();
    case TicketPriority.high:
      return 'support_priority_high'.tr();
    case TicketPriority.urgent:
      return 'support_priority_urgent'.tr();
  }
}

String formatTicketDate(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.inSeconds < 60) return 'support_just_now'.tr();
  if (diff.inMinutes < 60) {
    return 'support_minutes_ago'.tr(args: [diff.inMinutes.toString()]);
  }
  if (diff.inHours < 24) {
    return 'support_hours_ago'.tr(args: [diff.inHours.toString()]);
  }
  if (diff.inDays < 7) {
    return 'support_days_ago'.tr(args: [diff.inDays.toString()]);
  }
  return DateFormat('yyyy-MM-dd').format(date);
}
