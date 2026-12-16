import 'package:flutter/material.dart';

/// Cores de situação (atrasado, hoje, recebido, despesa...). Cada modo tem a
/// sua versão para o texto continuar legível: mais clara no fundo escuro e
/// mais escura no fundo branco.
class StatusColors {
  const StatusColors._({
    required this.overdue,
    required this.today,
    required this.soon,
    required this.done,
    required this.warning,
    required this.income,
    required this.expense,
  });

  static const dark = StatusColors._(
    overdue: Color(0xFFEF4444),
    today: Color(0xFFF97316),
    soon: Color(0xFF14B8A6),
    done: Color(0xFF94A3B8),
    warning: Color(0xFFF59E0B),
    income: Color(0xFF22C55E),
    expense: Color(0xFFEF4444),
  );

  static const light = StatusColors._(
    overdue: Color(0xFFDC2626),
    today: Color(0xFFC2410C),
    soon: Color(0xFF0F766E),
    done: Color(0xFF64748B),
    warning: Color(0xFFB45309),
    income: Color(0xFF15803D),
    expense: Color(0xFFDC2626),
  );

  static StatusColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color overdue;
  final Color today;
  final Color soon;
  final Color done;
  final Color warning;
  final Color income;
  final Color expense;

  /// Verde quando sobra, vermelho quando falta, [neutral] no zero.
  Color balance(int cents, Color neutral) => cents > 0 ? income : (cents < 0 ? expense : neutral);
}
