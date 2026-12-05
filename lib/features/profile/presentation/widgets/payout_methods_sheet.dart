import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/payout_methods_service.dart';
import '../../../../core/widgets/payment_method_logo.dart';

/// Full "Method" selection & account binding bottom sheet showing all 10 official
/// payout methods (bKash, Nagad, Binance BEP20, Rocket, Epay, Google Pay,
/// PhonePe, Paytm, PKR Bank Transfer, Easypaisa) with account binding and
/// default payout account selection.
class PayoutMethodsSheet extends StatefulWidget {
  final List<BoundPayoutAccount> initialAccounts;
  final String? selectedMethod;

  const PayoutMethodsSheet({
    super.key,
    required this.initialAccounts,
    this.selectedMethod,
  });

  static Future<BoundPayoutAccount?> show(
    BuildContext context, {
    required List<BoundPayoutAccount> initialAccounts,
    String? selectedMethod,
  }) {
    return showModalBottomSheet<BoundPayoutAccount>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PayoutMethodsSheet(
        initialAccounts: initialAccounts,
        selectedMethod: selectedMethod,
      ),
    );
  }

  @override
  State<PayoutMethodsSheet> createState() => _PayoutMethodsSheetState();
}

class _PayoutMethodsSheetState extends State<PayoutMethodsSheet> {
  late List<BoundPayoutAccount> _accounts;

  @override
  void initState() {
    super.initState();
    _accounts = List<BoundPayoutAccount>.from(widget.initialAccounts);
    _refreshLatest();
  }

  Future<void> _refreshLatest() async {
    final loaded = await PayoutMethodsService.loadBoundAccounts();
    if (mounted && loaded.isNotEmpty) {
      setState(() => _accounts = loaded);
    }
  }

  BoundPayoutAccount? _findAccount(String methodName) {
    for (final a in _accounts) {
      if (a.methodName.toLowerCase() == methodName.toLowerCase()) {
        return a;
      }
    }
    return null;
  }

  Future<void> _openAccountEditor(PayoutMethodSpec spec) async {
    final existing = _findAccount(spec.name);
    final isBound = existing != null;
    final accCtrl = TextEditingController(text: existing?.accountNumber ?? '');
    final nameCtrl = TextEditingController(text: existing?.holderName ?? '');
    final bankCtrl = TextEditingController(text: existing?.bankName ?? '');
    bool isDefault = existing?.isDefault ?? _accounts.isEmpty;

    final saved = await showModalBottomSheet<BoundPayoutAccount>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppColors.dialogSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      PaymentMethodLogo(methodName: spec.name, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isBound ? 'Edit ${spec.name} Account' : 'Add ${spec.name} Account',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${spec.feeLabel} • ${spec.arrivalLabel} • Admin manual payout',
                              style: const TextStyle(color: Colors.white60, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white54),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (spec.requiresBankName) ...[
                    TextField(
                      controller: bankCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Bank Name',
                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                        hintText: 'e.g. Meezan Bank, HBL, UBL, Alfalah',
                        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: accCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: spec.accountLabel,
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      hintText: spec.accountHint,
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Account Holder Full Name',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      hintText: 'Full legal name registered on ${spec.name}',
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.gemEmerald,
                    title: const Text(
                      'Set as Default Payout Account',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'Admin will pay your withdrawals directly to this account by default',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    value: isDefault,
                    onChanged: (val) => setModalState(() => isDefault = val),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gemEmerald,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final err = PayoutMethodsService.validateAccount(
                        methodName: spec.name,
                        accountNumber: accCtrl.text,
                        holderName: nameCtrl.text,
                        bankName: bankCtrl.text,
                      );
                      if (err != null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(err), backgroundColor: Colors.redAccent),
                        );
                        return;
                      }
                      final newAccount = BoundPayoutAccount(
                        methodName: spec.name,
                        accountNumber: accCtrl.text.trim(),
                        holderName: nameCtrl.text.trim(),
                        bankName: bankCtrl.text.trim(),
                        isDefault: isDefault,
                        updatedAt: DateTime.now(),
                      );
                      final updatedList = await PayoutMethodsService.saveBoundAccount(newAccount);
                      if (mounted) {
                        setState(() => _accounts = updatedList);
                      }
                      if (ctx.mounted) {
                        Navigator.pop(ctx, newAccount);
                      }
                    },
                    child: const Text(
                      'Save Account',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved != null && mounted) {
      Navigator.pop(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: const BoxDecoration(
        color: Color(0xFFF4F6FA),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Color(0xFF0F172A)),
                onPressed: () => Navigator.pop(context),
              ),
              const Expanded(
                child: Text(
                  'Method',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Select & add account details for Admin manual payout (set one as Default)',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: PayoutMethodsService.allMethods.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final spec = PayoutMethodsService.allMethods[index];
                final bound = _findAccount(spec.name);
                final isBound = bound != null;
                final isDefault = bound?.isDefault == true;

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (isBound) {
                      Navigator.pop(context, bound);
                    } else {
                      _openAccountEditor(spec);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDefault
                            ? const Color(0xFF10B981)
                            : const Color(0xFFE2E8F0),
                        width: isDefault ? 1.6 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        PaymentMethodLogo(methodName: spec.name, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      spec.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isDefault) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'DEFAULT',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _metaChip(spec.feeLabel),
                                  _metaChip(spec.arrivalLabel),
                                ],
                              ),
                              if (isBound) ...[
                                const SizedBox(height: 5),
                                Text(
                                  '${bound.bankName.isNotEmpty ? '${bound.bankName} • ' : ''}${bound.accountNumber} (${bound.holderName})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F766E),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isBound
                                    ? const Color(0xFF0F766E)
                                    : const Color(0xFF4F6BFF),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: const Size(74, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              onPressed: () => _openAccountEditor(spec),
                              child: Text(
                                isBound ? 'Edit' : 'Add',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (isBound && !isDefault)
                              GestureDetector(
                                onTap: () async {
                                  final updated = await PayoutMethodsService.setDefaultMethod(spec.name);
                                  if (mounted) {
                                    setState(() => _accounts = updated);
                                  }
                                },
                                child: const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Set Default',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF4F6BFF),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Color(0xFF6366F1),
        ),
      ),
    );
  }
}
