-- Honorários sucumbenciais (os que a parte perdedora paga ao advogado).
-- Ficam no próprio processo: valor usado na conta e porcentagem de 5 a 15.
-- As colunas entram em tabela que já tem RLS por dono, então nada muda no acesso.

alter table public.processes
  add column loss_fee_base numeric(14, 2)
    constraint processes_loss_fee_base_check
    check (loss_fee_base is null or loss_fee_base > 0),
  add column loss_fee_percent numeric(5, 2)
    constraint processes_loss_fee_percent_check
    check (loss_fee_percent is null or loss_fee_percent between 5 and 15),
  -- Os dois campos andam juntos: ou os dois preenchidos, ou nenhum.
  add constraint processes_loss_fee_pair_check
    check ((loss_fee_base is null) = (loss_fee_percent is null));

-- Categoria nova de recebimento, separada dos honorários do contrato.
alter table public.finance_entries
  drop constraint finance_entries_check,
  add constraint finance_entries_check check (
    (kind = 'income' and category in ('fees', 'loss_fees', 'reimbursement', 'other_income'))
    or (kind = 'expense' and category in ('court_costs', 'expert', 'travel', 'office', 'other_expense'))
  );
