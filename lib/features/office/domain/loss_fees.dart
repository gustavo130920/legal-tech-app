import 'finance.dart';
import 'office_formats.dart';
import 'office_models.dart';

/// Honorários sucumbenciais: os que a parte perdedora paga ao advogado.
/// Não se misturam com os honorários do contrato, pagos pelo cliente.

/// Faixa aceita pelo app e pelo banco (CLT, art. 791-A).
const minLossFeePercent = 5.0;
const maxLossFeePercent = 15.0;

/// Valor usado na conta e porcentagem, já conferidos. Os dois vêm juntos.
typedef LossFeeInput = ({int baseCents, double percent});

/// Lê os dois campos do formulário. Em branco nos dois quer dizer "não tem".
/// Os erros usam as chaves `lossFeeBase` e `lossFeePercent`.
({LossFeeInput? value, Map<String, String> errors}) parseLossFee({required String base, required String percent}) {
  final hasBase = base.trim().isNotEmpty;
  final hasPercent = percent.trim().isNotEmpty;
  if (!hasBase && !hasPercent) return (value: null, errors: const {});

  final errors = <String, String>{};
  final cents = parseMoneyToCents(base);
  if (!hasBase) {
    errors['lossFeeBase'] = 'Informe o valor usado na conta.';
  } else if (cents == null) {
    errors['lossFeeBase'] = 'Valor inválido. Ex: 15.000,00';
  } else if (cents == 0) {
    errors['lossFeeBase'] = 'O valor precisa ser maior que zero.';
  } else if (cents > 99999999999999) {
    errors['lossFeeBase'] = 'Valor alto demais.';
  }

  final rate = parsePercent(percent);
  if (!hasPercent) {
    errors['lossFeePercent'] = 'Informe a porcentagem, de 5% a 15%.';
  } else if (rate == null || rate < minLossFeePercent || rate > maxLossFeePercent) {
    errors['lossFeePercent'] = 'Use uma porcentagem de 5% a 15%.';
  }

  if (errors.isNotEmpty) return (value: null, errors: errors);
  return (value: (baseCents: cents!, percent: rate!), errors: const {});
}

int lossFeeCents(int baseCents, double percent) => (baseCents * percent / 100).round();

/// Sucumbência de um processo: esperado x recebido.
class CaseLossFee {
  const CaseLossFee({required this.legalCase, required this.receivedCents});

  final LegalCase legalCase;
  final int receivedCents;

  /// Nulo quando há recebimento, mas o processo não tem valor e porcentagem.
  int? get expectedCents => legalCase.expectedLossFeeCents;

  int get remainingCents {
    final rest = (expectedCents ?? 0) - receivedCents;
    return rest < 0 ? 0 : rest;
  }
}

class LossFeeSummary {
  const LossFeeSummary({required this.items, required this.unlinkedCents});

  /// Do maior valor esperado para o menor.
  final List<CaseLossFee> items;

  /// Recebido em lançamentos sem processo.
  final int unlinkedCents;

  int get expectedCents => items.fold(0, (sum, item) => sum + (item.expectedCents ?? 0));
  int get receivedCents => items.fold(unlinkedCents, (sum, item) => sum + item.receivedCents);
  int get remainingCents => items.fold(0, (sum, item) => sum + item.remainingCents);
  bool get isEmpty => items.isEmpty && unlinkedCents == 0;
}

/// Junta os processos com sucumbência informada ou já recebida.
LossFeeSummary summarizeLossFees(Iterable<FinanceEntry> entries, Iterable<LegalCase> cases) {
  final received = <int?, int>{};
  for (final entry in entries) {
    if (entry.category != FinanceCategory.lossFees) continue;
    received[entry.processId] = (received[entry.processId] ?? 0) + entry.amountCents;
  }
  final items = [
    for (final item in cases)
      if (item.expectedLossFeeCents != null || received.containsKey(item.id))
        CaseLossFee(legalCase: item, receivedCents: received[item.id] ?? 0),
  ]..sort((a, b) {
      final byValue = (b.expectedCents ?? 0).compareTo(a.expectedCents ?? 0);
      return byValue != 0 ? byValue : a.legalCase.title.compareTo(b.legalCase.title);
    });
  return LossFeeSummary(items: items, unlinkedCents: received[null] ?? 0);
}
