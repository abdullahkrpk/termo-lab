import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

void showAppSnackbar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final tokens = context.tokens;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: isError ? tokens.onDanger : tokens.surface,
            fontSize: 14,
          ),
        ),
        backgroundColor: isError ? tokens.danger : tokens.textPrimary,
      ),
    );
}

class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 640,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Shared by project results and the eight quick tools.
class ResultMetric extends StatelessWidget {
  const ResultMetric({
    super.key,
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: Container(
        key: const Key('result_metric'),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.tokens.metricBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppTokens.metricAccent.withValues(alpha: .24),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.straighten_outlined,
                  color: AppTokens.metricAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: text.labelLarge?.copyWith(
                      color: AppTokens.metricLabel,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: text.headlineMedium?.copyWith(
                color: AppTokens.metricValue,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 8),
              Text(
                detail!,
                style: text.bodyMedium?.copyWith(
                  color: AppTokens.metricAccent,
                  fontFeatures: kTabularFigures,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Non-dismissible mandatory engineering disclaimer.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.warnBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.warnBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: t.warnText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppConfig.disclaimer,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: t.warnText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 flagged districts (`Kahta`, `Bozcaada`, `Kuşadası`, `Yunak`) mandatory panel.
class FlaggedDistrictPanel extends StatelessWidget {
  const FlaggedDistrictPanel({
    super.key,
    required this.settlement,
    required this.selectedTempC,
    required this.windyRegion,
    required this.approved,
    required this.noteController,
    required this.onTempChanged,
    required this.onWindyChanged,
    required this.onApprove,
    this.onResetApproval,
  });

  final SettlementInfo settlement;
  final double selectedTempC;
  final bool windyRegion;
  final bool approved;
  final TextEditingController noteController;
  final ValueChanged<double> onTempChanged;
  final ValueChanged<bool> onWindyChanged;
  final VoidCallback onApprove;
  final VoidCallback? onResetApproval;

  bool get _hasCoastalOption =>
      settlement.name == 'Bozcaada' || settlement.name == 'Kuşadası';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rawLabel =
        settlement.rawText ??
        (settlement.designTempC != null
            ? '${settlement.designTempC!.toStringAsFixed(0)} °C'
            : '-');
    final suggested = settlement.suggestedTempC ?? settlement.effectiveTempC;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.warnBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.warnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: t.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${settlement.name}: Şüpheli Ek-2 kaydı',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: t.warnText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Ham tablo: $rawLabel',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: t.warnText,
                  decoration: TextDecoration.lineThrough,
                  fontFeatures: kTabularFigures,
                ),
              ),
              Text(
                'Önerilen: ${suggested.toStringAsFixed(0)} °C',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: t.warnText,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Bu ilçede ham değerle sessiz hesap yapılmaz. Kullanılacak dış sıcaklığı seçip onaylaman gerekir.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: t.warnText),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(
                  'Önerilen (${suggested.toStringAsFixed(0)} °C)',
                  style: const TextStyle(fontFeatures: kTabularFigures),
                ),
                selected: (selectedTempC - suggested).abs() < 0.01,
                side: BorderSide(
                  color: (selectedTempC - suggested).abs() < 0.01
                      ? t.accentText
                      : t.controlBorder,
                ),
                onSelected: (_) => onTempChanged(suggested),
              ),
              if (_hasCoastalOption)
                ChoiceChip(
                  label: const Text(
                    'Kıyı alternatifi (0 °C)',
                    style: TextStyle(fontFeatures: kTabularFigures),
                  ),
                  selected: selectedTempC.abs() < 0.01,
                  side: BorderSide(
                    color: selectedTempC.abs() < 0.01
                        ? t.accentText
                        : t.controlBorder,
                  ),
                  onSelected: (_) => onTempChanged(0.0),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Rüzgarlı bölge',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: t.warnText),
            ),
            subtitle: Text(
              'Rüzgar yükü hesaba dahil edilir',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: t.warnText),
            ),
            value: windyRegion,
            onChanged: onWindyChanged,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: noteController,
            decoration: const InputDecoration(
              labelText: 'Mühendis onay notu (isteğe bağlı)',
              hintText: 'Örn. İl merkezi ve rakıma göre doğrulandı',
            ),
          ),
          const SizedBox(height: 12),
          if (approved)
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: t.successSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: t.success),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: t.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Onaylandı (${selectedTempC.toStringAsFixed(0)} °C${windyRegion ? ', rüzgarlı bölge' : ''})',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: t.success,
                          fontWeight: FontWeight.w500,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ),
                    if (onResetApproval != null)
                      TextButton(
                        key: const Key('flagged_reset_approval_btn'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: onResetApproval,
                        child: const Text('Değiştir'),
                      ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onApprove,
                child: const Text('Önerilen değeri onayla'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared 6-box OTP input with paste distribution, auto-focus, 60s countdown,
/// remaining attempts and DEV OTP banner.
class OtpCodeInput extends StatefulWidget {
  const OtpCodeInput({
    super.key,
    required this.onCompleted,
    required this.onResend,
    this.initialCooldownSeconds = 60,
    this.devOtp,
    this.remainingAttempts,
    this.errorText,
    this.busy = false,
  });

  final ValueChanged<String> onCompleted;
  final Future<int?> Function() onResend;
  final int initialCooldownSeconds;
  final String? devOtp;
  final int? remainingAttempts;
  final String? errorText;
  final bool busy;

  @override
  State<OtpCodeInput> createState() => _OtpCodeInputState();
}

class _OtpCodeInputState extends State<OtpCodeInput> {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _nodes;
  Timer? _timer;
  int _cooldown = 0;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(6, (_) => TextEditingController());
    _nodes = List.generate(6, (_) => FocusNode());
    _startCooldown(widget.initialCooldownSeconds);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.busy) {
        _nodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds.clamp(0, 3600));
    if (_cooldown <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _handleChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final nextFocus = digits.length >= 6 ? 5 : digits.length;
      _nodes[nextFocus].requestFocus();
      setState(() {});
      return;
    }

    if (digits.isNotEmpty) {
      _controllers[index].text = digits[0];
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      if (index < 5) {
        _nodes[index + 1].requestFocus();
      }
    } else if (index > 0) {
      _nodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text ?? '';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    _handleChanged(0, digits);
  }

  Future<void> _triggerResend() async {
    if (_cooldown > 0 || _resending) return;
    setState(() => _resending = true);
    try {
      final nextCd = await widget.onResend();
      if (nextCd != null && nextCd > 0) {
        _startCooldown(nextCd);
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.devOtp != null && widget.devOtp!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.warnBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.warnBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.developer_mode_outlined,
                  size: 18,
                  color: t.warnText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'DEV doğrulama kodu: ${widget.devOtp}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: t.warnText,
                      fontWeight: FontWeight.w600,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _handleChanged(0, widget.devOtp!),
                  child: const Text('Doldur'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Semantics(
          container: true,
          label: '6 haneli doğrulama kodu',
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gap = ((constraints.maxWidth - 6 * 44) / 5).clamp(0.0, 8.0);
              final boxWidth = ((constraints.maxWidth - gap * 5) / 6).clamp(
                0.0,
                56.0,
              );
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (i) {
                  return Padding(
                    padding: EdgeInsets.only(right: i < 5 ? gap : 0),
                    child: Semantics(
                      label: '${i + 1}. hane',
                      child: SizedBox(
                        width: boxWidth,
                        height: 56,
                        child: TextField(
                          key: Key('otp_box_$i'),
                          controller: _controllers[i],
                          focusNode: _nodes[i],
                          enabled: !widget.busy,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 6,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                            fontFeatures: kTabularFigures,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            contentPadding: EdgeInsets.zero,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: widget.errorText != null
                                    ? t.dangerText
                                    : t.controlBorder,
                              ),
                            ),
                          ),
                          onChanged: (v) => _handleChanged(i, v),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (widget.errorText != null) ...[
          Text(
            widget.errorText!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: t.dangerText,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (widget.remainingAttempts != null) ...[
          Text(
            'Kalan deneme hakkın: ${widget.remainingAttempts}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: t.dangerText,
              fontFeatures: kTabularFigures,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: widget.busy ? null : _pasteFromClipboard,
              icon: const Icon(Icons.content_paste_outlined, size: 18),
              label: const Text('Panodan yapıştır'),
            ),
            TextButton(
              style: TextButton.styleFrom(disabledForegroundColor: t.textMuted),
              onPressed: (_cooldown > 0 || _resending || widget.busy)
                  ? null
                  : _triggerResend,
              child: Text(
                _cooldown > 0
                    ? 'Tekrar gönder ($_cooldown sn)'
                    : 'Kodu tekrar gönder',
                style: const TextStyle(fontFeatures: kTabularFigures),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('otp_verify_submit_btn'),
          style: FilledButton.styleFrom(
            disabledBackgroundColor: t.surface2,
            disabledForegroundColor: t.textMuted,
          ),
          onPressed: (widget.busy || _code.length < 6)
              ? null
              : () => widget.onCompleted(_code),
          child: widget.busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Kodu doğrula'),
        ),
      ],
    );
  }
}

class SkeletonCardList extends StatelessWidget {
  const SkeletonCardList({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: List.generate(count, (i) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 16,
                    width: 180,
                    decoration: BoxDecoration(
                      color: t.surface3,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 12,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: t.surface3,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 12,
                    width: 120,
                    decoration: BoxDecoration(
                      color: t.surface3,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    this.icon,
    this.illustration,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  }) : assert((icon == null) != (illustration == null));

  final IconData? icon;
  final Widget? illustration;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            illustration ??
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: t.accentText, size: 32),
                ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorStateCard extends StatelessWidget {
  const ErrorStateCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.critBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.critBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: t.critText, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: t.critText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }
}
