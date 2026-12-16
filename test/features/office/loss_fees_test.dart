import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/office_repository.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/domain/loss_fees.dart';
import 'package:legal_flow/features/office/domain/office_formats.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';

import 'finance_test.dart' show financeEntry;

LegalCase lossCase(int id, {int? base, double? percent}) => LegalCase(
      id: id,
      area: 'Trabalhista',
      title: 'Caso $id',
      startedOn: DateTime(2026, 1, 1),
      lossFeeBaseCents: base,
      lossFeePercent: percent,
    );

void main() {
  group('formulário', () {
    test('aceita os limites de 5% e 15%', () {
      for (final percent in ['5', '15', '15%', '7,5']) {
        expect(parseLossFee(base: '10.000,00', percent: percent).errors, isEmpty, reason: percent);
      }
    });

    test('recusa fora da faixa', () {
      for (final percent in ['4,99', '15,01', '20', '0', 'abc']) {
        final result = parseLossFee(base: '10.000,00', percent: percent);
        expect(result.errors.keys, ['lossFeePercent'], reason: percent);
        expect(result.value, isNull);
      }
    });

    test('os dois campos andam juntos', () {
      expect(parseLossFee(base: '', percent: ' ').errors, isEmpty);
      expect(parseLossFee(base: '', percent: ' ').value, isNull);
      expect(parseLossFee(base: '1000', percent: '').errors.keys, ['lossFeePercent']);
      expect(parseLossFee(base: '', percent: '10').errors.keys, ['lossFeeBase']);
      expect(parseLossFee(base: '0', percent: '10').errors.keys, ['lossFeeBase']);
    });

    test('entra nos dados do processo', () {
      CaseFormResult parse(String percent) => parseCaseForm(
          area: 'Civil', title: 'Caso', startedOn: '01/02/2026', lossFeeBase: '20.000,00', lossFeePercent: percent);
      expect(parse('10').value!.lossFeeBaseCents, 2000000);
      expect(parse('10').value!.lossFeePercent, 10.0);
      expect(parse('16').errors.keys, ['lossFeePercent']);
    });
  });

  test('vai e volta do banco', () {
    final row = caseToRow(LegalCaseInput(
      area: 'Civil', title: 'Caso', startedOn: DateTime(2026, 2, 1), lossFeeBaseCents: 1500050, lossFeePercent: 12.5));
    expect(row['loss_fee_base'], 15000.5);
    expect(row['loss_fee_percent'], 12.5);
    final item = caseFromRow({...row, 'id': 1});
    expect(item.lossFeeBaseCents, 1500050);
    expect(item.expectedLossFeeCents, 187506);
    expect(item.placedAt(3, 1).expectedLossFeeCents, 187506);
  });

  test('soma só a categoria de sucumbência e calcula o que falta', () {
    final summary = summarizeLossFees([
      financeEntry(1, category: FinanceCategory.lossFees, cents: 30000, processId: 1),
      financeEntry(2, cents: 999999, processId: 1),
      financeEntry(3, category: FinanceCategory.lossFees, cents: 500000, processId: 2),
      financeEntry(4, category: FinanceCategory.lossFees, cents: 7000, processId: 3),
      financeEntry(5, category: FinanceCategory.lossFees, cents: 1000),
    ], [
      lossCase(1, base: 1000000, percent: 10),
      lossCase(2, base: 2000000, percent: 15),
      lossCase(3),
      lossCase(4),
    ]);
    expect(summary.items.map((item) => item.legalCase.id), [2, 1, 3]);
    expect(summary.items.map((item) => item.remainingCents), [0, 70000, 0]);
    expect(summary.unlinkedCents, 1000);
    expect(summary.expectedCents, 400000);
    expect(summary.receivedCents, 538000);
    expect(summary.remainingCents, 70000);
  });

  test('não entra nos honorários do contrato', () {
    final summary = summarizeByCase(
        [financeEntry(1, category: FinanceCategory.lossFees, cents: 30000, processId: 1)], [lossCase(1)]).single;
    expect(summary.feesReceivedCents, 0);
    expect(summary.receivedCents, 30000);
  });
}
