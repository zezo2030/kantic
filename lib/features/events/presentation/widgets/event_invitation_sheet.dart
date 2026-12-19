import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/event_requests_api.dart';
import '../../domain/entities/event_request_entity.dart';

/// Fill in the invitation card, then send its link on WhatsApp or elsewhere.
Future<void> showEventInvitationSheet(
  BuildContext context, {
  required EventRequestEntity request,
  required String eventLabel,
  required VoidCallback onSaved,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  builder: (_) => _InvitationForm(
    request: request,
    eventLabel: eventLabel,
    onSaved: onSaved,
  ),
);

class _InvitationForm extends StatefulWidget {
  const _InvitationForm({
    required this.request,
    required this.eventLabel,
    required this.onSaved,
  });

  final EventRequestEntity request;
  final String eventLabel;
  final VoidCallback onSaved;

  @override
  State<_InvitationForm> createState() => _InvitationFormState();
}

class _InvitationFormState extends State<_InvitationForm> {
  final _formKey = GlobalKey<FormState>();
  late final _host = TextEditingController(
    text: widget.request.invitationHostName,
  );
  late final _message = TextEditingController(
    text: widget.request.invitationMessage,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send({required bool whatsapp}) async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final host = _host.text.trim();
      final url = await EventRequestsApi().saveInvitation(
        widget.request.id,
        hostName: host,
        message: _message.text.trim(),
      );
      widget.onSaved();
      final text = 'event_invitation_text'.tr(
        args: [widget.eventLabel, host, url],
      );
      final wa = Uri.parse(
        'whatsapp://send?text=${Uri.encodeComponent(text)}',
      );
      if (whatsapp && await canLaunchUrl(wa)) {
        await launchUrl(wa, mode: LaunchMode.externalApplication);
      } else {
        await Share.share(text);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = 'error_occurred'.tr());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const font = TextStyle(fontFamily: 'MontserratArabic');
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'event_invitation_title'.tr(),
                style: font.copyWith(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                'event_invitation_subtitle'.tr(),
                style: font.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _host,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: 'event_invitation_host'.tr(),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'event_invitation_host_required'.tr()
                    : null,
              ),
              TextFormField(
                controller: _message,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'event_invitation_message'.tr(),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    style: font.copyWith(color: const Color(0xFFB91C1C)),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _busy ? null : () => _send(whatsapp: true),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF128C4A),
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Iconsax.send_2),
                label: Text('event_invitation_whatsapp'.tr(), style: font),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _send(whatsapp: false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Iconsax.share),
                label: Text('event_invitation_share'.tr(), style: font),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
