import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:iconsax/iconsax.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../data/datasources/einvoice_api.dart';
import '../../data/models/einvoice_model.dart';

/// بطاقة الفاتورة الإلكترونية (زاتكا) في تفاصيل أي مشترى
/// (حجز / عرض / رحلة / اشتراك / هدية / فعالية).
/// تُخفى تلقائياً إذا لم تصدر فاتورة لهذا المشترى بعد.
class EInvoiceCard extends StatefulWidget {
  final String recordId;
  final EInvoiceSource source;

  const EInvoiceCard({
    super.key,
    required this.recordId,
    this.source = EInvoiceSource.booking,
  });

  @override
  State<EInvoiceCard> createState() => _EInvoiceCardState();
}

class _EInvoiceCardState extends State<EInvoiceCard> {
  late final Future<EInvoiceModel?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<EInvoiceModel?> _load() async {
    try {
      return await EInvoiceApi().getInvoice(widget.source, widget.recordId);
    } catch (_) {
      // الفاتورة غير متاحة - لا نعرض شيئاً ولا نزعج المستخدم
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EInvoiceModel?>(
      future: _future,
      builder: (context, snapshot) {
        final invoice = snapshot.data;
        if (invoice == null) return const SizedBox.shrink();
        return _buildCard(context, invoice);
      },
    );
  }

  Widget _buildCard(BuildContext context, EInvoiceModel invoice) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Iconsax.receipt_2, color: Colors.teal.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'tax_invoice'.tr(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.teal.shade700,
                    ),
                  ),
                ),
                _statusChip(context, invoice),
              ],
            ),
            const SizedBox(height: 16),
            _row(context, 'invoice_number'.tr(), invoice.invoiceNumber),
            if (invoice.issuedAt != null) ...[
              const SizedBox(height: 8),
              _row(
                context,
                'invoice_date'.tr(),
                DateFormat('yyyy-MM-dd HH:mm').format(invoice.issuedAt!),
              ),
            ],
            const Divider(height: 24),
            _row(
              context,
              'amount_excl_vat'.tr(),
              '${invoice.totalExclVat.toStringAsFixed(2)} ${'currency'.tr()}',
            ),
            const SizedBox(height: 8),
            _row(
              context,
              'vat_15'.tr(),
              '${invoice.totalVat.toStringAsFixed(2)} ${'currency'.tr()}',
            ),
            const SizedBox(height: 8),
            _row(
              context,
              'total_incl_vat'.tr(),
              '${invoice.totalInclVat.toStringAsFixed(2)} ${'currency'.tr()}',
              bold: true,
            ),
            if (invoice.qrCode != null && invoice.qrCode!.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showQrSheet(context, invoice),
                  icon: const Icon(Iconsax.scan_barcode, size: 20),
                  label: Text('view_invoice_qr'.tr()),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusChip(BuildContext context, EInvoiceModel invoice) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.verify5, size: 14, color: Colors.green.shade700),
          const SizedBox(width: 4),
          Text(
            'zatca_approved'.tr(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.green.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.grey.shade600,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  void _showQrSheet(BuildContext context, EInvoiceModel invoice) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Iconsax.receipt_2),
                  const SizedBox(width: 8),
                  Text(
                    'invoice_qr'.tr(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Iconsax.close_circle),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: QrImageView(
                    data: invoice.qrCode!,
                    version: QrVersions.auto,
                    size: 220,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  invoice.invoiceNumber,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'invoice_qr_hint'.tr(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
