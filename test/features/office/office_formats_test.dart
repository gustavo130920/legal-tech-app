import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/domain/office_formats.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';

void main() {
  group('valores em reais', () {
    test('lê os formatos que o advogado costuma digitar', () {
      expect(parseMoneyToCents('1.234,56'), 123456);
      expect(parseMoneyToCents('R\$ 15.000,00'), 1500000);
      expect(parseMoneyToCents('1500'), 150000);
      expect(parseMoneyToCents('1.500'), 150000);
      expect(parseMoneyToCents('1500.5'), 150050);
      expect(parseMoneyToCents('0,9'), 90);
    });

    test('recusa texto que não é valor', () {
      expect(parseMoneyToCents(''), isNull);
      expect(parseMoneyToCents('abc'), isNull);
      expect(parseMoneyToCents('-10'), isNull);
      expect(parseMoneyToCents('10,123'), isNull);
    });

    test('formata com separador de milhar e vírgula', () {
      expect(formatCents(123456), 'R\$ 1.234,56');
      expect(formatCents(100000000), 'R\$ 1.000.000,00');
      expect(formatCents(5), 'R\$ 0,05');
      expect(formatCents(-2500), '-R\$ 25,00');
      expect(centsToInput(150050), '1500,50');
    });
  });

  group('porcentagem', () {
    test('aceita vírgula e símbolo de %', () {
      expect(parsePercent('30'), 30);
      expect(parsePercent('12,5'), 12.5);
      expect(parsePercent('20 %'), 20);
    });

    test('recusa valores fora de 0 a 100', () {
      expect(parsePercent('101'), isNull);
      expect(parsePercent('dez'), isNull);
    });

    test('mostra sem casas desnecessárias', () {
      expect(formatPercent(30), '30%');
      expect(formatPercent(12.5), '12,5%');
      expect(formatPercent(12.25), '12,25%');
    });
  });

  group('datas', () {
    test('lê e escreve dd/mm/aaaa', () {
      expect(parseDate('05/03/2025'), DateTime(2025, 3, 5));
      expect(parseDate('5/3/2025'), DateTime(2025, 3, 5));
      expect(formatDate(DateTime(2025, 3, 5)), '05/03/2025');
    });

    test('recusa datas que não existem', () {
      expect(parseDate('31/02/2026'), isNull);
      expect(parseDate('2026-01-10'), isNull);
      expect(parseDate(''), isNull);
    });

    test('descreve o tempo decorrido em calendário', () {
      expect(describeElapsed(DateTime(2026, 1, 10), DateTime(2026, 1, 10)), 'menos de 1 dia');
      expect(describeElapsed(DateTime(2026, 1, 10), DateTime(2026, 1, 11)), '1 dia');
      expect(describeElapsed(DateTime(2026, 1, 10), DateTime(2026, 1, 25)), '15 dias');
      expect(describeElapsed(DateTime(2026, 1, 10), DateTime(2026, 2, 10)), '1 mês');
      expect(describeElapsed(DateTime(2026, 1, 31), DateTime(2026, 3, 2)), '1 mês e 2 dias');
      expect(describeElapsed(DateTime(2024, 1, 10), DateTime(2026, 3, 20)), '2 anos e 2 meses');
      expect(describeElapsed(DateTime(2025, 1, 10), DateTime(2026, 1, 10)), '1 ano');
    });
  });

  group('formulário de cliente', () {
    test('exige nome e limpa campos vazios', () {
      final result = parseClientForm(name: '  Maria Souza ', email: ' ', document: '123.456.789-09');
      expect(result.isValid, isTrue);
      expect(result.value!.name, 'Maria Souza');
      expect(result.value!.email, isNull);
      expect(result.value!.document, '123.456.789-09');
    });

    test('aponta os campos com erro', () {
      final result = parseClientForm(name: '', email: 'maria@', document: '123');
      expect(result.isValid, isFalse);
      expect(result.errors.keys, containsAll(['name', 'email', 'document']));
    });

    test('aceita CNPJ', () {
      expect(parseClientForm(name: 'Empresa', document: '12.345.678/0001-90').isValid, isTrue);
    });
  });

  group('formulário de processo', () {
    test('monta o processo com valores convertidos', () {
      final result = parseCaseForm(
        area: 'Trabalhista',
        title: 'Maria x Alfa',
        clientId: 7,
        startedOn: '10/01/2025',
        finishedOn: '',
        caseValue: '50.000,00',
        successFeePercent: '30',
      );
      expect(result.isValid, isTrue);
      final input = result.value!;
      expect(input.clientId, 7);
      expect(input.startedOn, DateTime(2025, 1, 10));
      expect(input.finishedOn, isNull);
      expect(input.caseValueCents, 5000000);
      expect(input.successFeePercent, 30);
      expect(input.cnjNumber, isNull);
    });

    test('exige área, nome e data de início', () {
      final result = parseCaseForm(area: '', title: ' ', startedOn: '');
      expect(result.errors.keys, containsAll(['area', 'title', 'startedOn']));
    });

    test('não aceita fim antes do início nem valores inválidos', () {
      final result = parseCaseForm(
        area: 'Civil',
        title: 'Caso',
        startedOn: '10/01/2025',
        finishedOn: '09/01/2025',
        caseValue: 'muito',
        successFeePercent: '150',
      );
      expect(result.errors.keys, containsAll(['finishedOn', 'caseValue', 'successFeePercent']));
    });
  });

  group('processo', () {
    final item = LegalCase(
      id: 1,
      area: 'Civil',
      title: 'Caso',
      startedOn: DateTime(2026, 1, 1),
      caseValueCents: 1000000,
      successFeePercent: 12.5,
    );

    test('conta os dias até hoje enquanto está em andamento', () {
      expect(item.isFinished, isFalse);
      expect(item.elapsedDays(DateTime(2026, 1, 31, 18)), 30);
    });

    test('conta os dias até o fim quando finalizado', () {
      final finished = LegalCase(
        id: 2,
        area: 'Civil',
        title: 'Caso',
        startedOn: DateTime(2026, 1, 1),
        finishedOn: DateTime(2026, 1, 11),
      );
      expect(finished.isFinished, isTrue);
      expect(finished.elapsedDays(DateTime(2027, 1, 1)), 10);
      expect(finished.expectedFeeCents, isNull);
    });

    test('calcula o honorário esperado pelo êxito', () {
      expect(item.expectedFeeCents, 125000);
    });
  });
}
