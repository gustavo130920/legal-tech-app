import '/app_state.dart';
import '/components/test_environment_notice.dart';
import '/core/errors/user_messages.dart';
import '/features/office/data/agenda_repository.dart';
import '/features/office/data/finance_repository.dart';
import '/features/office/data/office_repository.dart';
import '/features/office/domain/agenda.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/agenda_view_model.dart';
import '/features/office/ui/finance_view_model.dart';
import '/features/office/ui/office_view_model.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main_menu/main_menu_widget.dart';
import 'agenda_form_dialog.dart';
import 'agenda_tab.dart';
import 'case_form_dialog.dart';
import 'client_form_dialog.dart';
import 'dashboard_tab.dart';
import 'finance_form_dialog.dart';
import 'finance_tab.dart';
import 'kanban_board.dart';

const Color _activeColor = Color(0xFF14B8A6);
const Color _finishedColor = Color(0xFF64748B);

/// Gestão do escritório: painel, processos, Kanban, agenda, financeiro e clientes.
///
/// O Painel é a primeira aba: ao abrir a tela o advogado já vê os atrasados
/// da agenda, os processos que passaram da média e o dinheiro dos últimos meses.
class OfficeWidget extends StatefulWidget {
  const OfficeWidget({super.key, this.viewModel, this.agendaViewModel, this.financeViewModel});

  static String routeName = 'Office';
  static String routePath = '/office';

  /// Permite injetar o view model nos testes.
  final OfficeViewModel? viewModel;
  final AgendaViewModel? agendaViewModel;
  final FinanceViewModel? financeViewModel;

  @override
  State<OfficeWidget> createState() => _OfficeWidgetState();
}

class _OfficeWidgetState extends State<OfficeWidget> with SingleTickerProviderStateMixin {
  late final OfficeViewModel _vm;
  late final AgendaViewModel _agenda;
  late final FinanceViewModel _finance;
  late final TabController _tabs;
  final _caseSearch = TextEditingController();
  final _clientSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this)..addListener(() => setState(() {}));
    _vm = widget.viewModel ??
        OfficeViewModel(
          repository: SupabaseOfficeRepository(Supabase.instance.client),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
          savedAreas: globalSavedAreas.isNotEmpty ? globalSavedAreas : globalAreaDatabase.keys.toSet(),
        );
    _agenda = widget.agendaViewModel ??
        AgendaViewModel(
          repository: SupabaseAgendaRepository(Supabase.instance.client),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
        );
    _finance = widget.financeViewModel ??
        FinanceViewModel(
          repository: SupabaseFinanceRepository(Supabase.instance.client),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
        );
    _vm.addListener(_onChanged);
    _agenda.addListener(_onChanged);
    _finance.addListener(_onChanged);
    _caseSearch.addListener(() => _vm.setCaseQuery(_caseSearch.text));
    _clientSearch.addListener(() => _vm.setClientQuery(_clientSearch.text));
    _load();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    _agenda.removeListener(_onChanged);
    _finance.removeListener(_onChanged);
    if (widget.viewModel == null) _vm.dispose();
    if (widget.agendaViewModel == null) _agenda.dispose();
    if (widget.financeViewModel == null) _finance.dispose();
    _tabs.dispose();
    _caseSearch.dispose();
    _clientSearch.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      await _vm.load();
    } catch (e) {
      _showMessage('Erro ao carregar processos e clientes. ${friendlyError(e)}', color: Colors.red);
    }
    try {
      await _agenda.load();
    } catch (e) {
      _showMessage('Erro ao carregar a agenda. ${friendlyError(e)}', color: Colors.red);
    }
    try {
      await _finance.load();
    } catch (e) {
      _showMessage('Erro ao carregar o financeiro. ${friendlyError(e)}', color: Colors.red);
    }
  }

  void _showMessage(String message, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<bool> _confirm(String title, String message) async {
    final theme = FlutterFlowTheme.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.secondaryBackground,
        title: Text(title, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold)),
        content: Text(message, style: TextStyle(color: theme.secondaryText)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return result == true && mounted;
  }

  Future<void> _openCaseForm([LegalCase? item]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaseFormDialog(
        legalCase: item,
        areas: _vm.availableAreas,
        clients: _vm.clients,
        initialArea: _vm.areaFilter,
        onSave: (input) => _vm.saveCase(input, id: item?.id),
      ),
    );
    if (saved == true) _showMessage('Processo salvo com sucesso!', color: Colors.green);
  }

  Future<void> _openClientForm([Client? client]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ClientFormDialog(
        client: client,
        onSave: (input) => _vm.saveClient(input, id: client?.id),
      ),
    );
    if (saved == true) _showMessage('Cliente salvo com sucesso!', color: Colors.green);
  }

  Future<void> _openAgendaForm(AgendaItem? item, {DateTime? day}) async {
    final filter = _agenda.processFilter;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AgendaFormDialog(
        item: item,
        cases: _vm.cases,
        initialDate: day,
        initialProcessId: filter,
        onSave: (input) => _agenda.save(input, id: item?.id),
      ),
    );
    if (saved == true) _showMessage('Agenda salva com sucesso!', color: Colors.green);
  }

  Future<void> _deleteAgendaItem(AgendaItem item) async {
    final name = item.kind.label.toLowerCase();
    if (!await _confirm('Excluir $name', 'Excluir "${item.title}"? Essa ação não pode ser desfeita.')) return;
    try {
      await _agenda.delete(item.id);
      _showMessage('Item excluído da agenda.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir. ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _toggleAgendaItem(AgendaItem item) async {
    try {
      await _agenda.toggleDone(item.id);
    } catch (e) {
      _showMessage('Erro ao marcar como feito. ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _openFinanceForm(FinanceEntry? entry) async {
    final filter = _finance.filter;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FinanceFormDialog(
        entry: entry,
        cases: _vm.cases,
        clients: _vm.clients,
        today: _finance.today,
        initialKind: filter.kind ?? FinanceKind.income,
        initialProcessId: filter.processId,
        initialClientId: filter.clientId,
        onSave: (input) => _finance.save(input, id: entry?.id),
      ),
    );
    if (saved == true) _showMessage('Lançamento salvo com sucesso!', color: Colors.green);
  }

  Future<void> _deleteFinanceEntry(FinanceEntry entry) async {
    final name = entry.kind.label.toLowerCase();
    if (!await _confirm('Excluir $name',
        'Excluir "${entry.description}" (${formatCents(entry.amountCents)})? Essa ação não pode ser desfeita.')) {
      return;
    }
    try {
      await _finance.delete(entry.id);
      _showMessage('Lançamento excluído.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir. ${friendlyError(e)}', color: Colors.red);
    }
  }

  /// [scrollable]: no celular as abas rolam e não podem usar Flexible.
  Widget _agendaTabLabel({required bool scrollable}) {
    final overdue = _agenda.overdueCount;
    const label = Text('Agenda', overflow: TextOverflow.fade, softWrap: false);
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (scrollable) label else const Flexible(child: label),
          if (overdue > 0) ...[
            const SizedBox(width: 6.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.0),
              decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(10.0)),
              child: Text(
                '$overdue',
                semanticsLabel: '$overdue atrasados',
                style: const TextStyle(color: Colors.white, fontSize: 12.0),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Aviso de que os lançamentos do financeiro ficam, só sem a ligação.
  String _keptEntriesNote(int count, String what) => switch (count) {
        0 => '',
        1 => '\n\nO lançamento do financeiro ligado a ele continua, sem $what.',
        _ => '\n\nOs $count lançamentos do financeiro ligados a ele continuam, sem $what.',
      };

  Future<void> _deleteCase(LegalCase item) async {
    final entries = _finance.entries.where((entry) => entry.processId == item.id).length;
    final keep = _keptEntriesNote(entries, 'o processo');
    if (!await _confirm('Excluir processo', 'Excluir "${item.title}"? Essa ação não pode ser desfeita.$keep')) return;
    try {
      await _vm.deleteCase(item.id);
      _showMessage('Processo excluído.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir processo. ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _deleteClient(Client client) async {
    final count = _vm.caseCountOf(client.id);
    if (count > 0) {
      _showMessage(
        '${client.name} tem ${count == 1 ? '1 processo' : '$count processos'}. '
        'Exclua ou troque o cliente desses processos antes.',
      );
      return;
    }
    final entries = _finance.entries.where((entry) => entry.clientId == client.id).length;
    final keep = _keptEntriesNote(entries, 'o cliente');
    if (!await _confirm('Excluir cliente', 'Excluir ${client.name}? Essa ação não pode ser desfeita.$keep')) return;
    try {
      await _vm.deleteClient(client.id);
      _showMessage('Cliente excluído.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir cliente. ${friendlyError(e)}', color: Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tab = _tabs.index;
    // No celular as abas ficam sem contadores e rolam de lado se não couberem.
    final narrow = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        backgroundColor: theme.secondaryBackground,
        automaticallyImplyLeading: false,
        leading: FlutterFlowIconButton(
          borderColor: Colors.transparent,
          borderRadius: 30.0,
          borderWidth: 1.0,
          buttonSize: 60.0,
          icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText, size: 24.0),
          onPressed: () async => context.goNamed(MainMenuWidget.routeName),
        ),
        title: Text(
          'Gestão do escritório',
          style: theme.titleMedium.override(
            font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
            color: theme.primaryText,
          ),
        ),
        centerTitle: false,
        elevation: 0.0,
        bottom: TabBar(
          controller: _tabs,
          isScrollable: narrow,
          tabAlignment: narrow ? TabAlignment.center : null,
          labelPadding: narrow ? const EdgeInsets.symmetric(horizontal: 8.0) : null,
          indicatorColor: theme.primary,
          labelColor: theme.primaryText,
          unselectedLabelColor: theme.secondaryText,
          tabs: [
            const Tab(text: 'Painel'),
            Tab(text: narrow ? 'Processos' : 'Processos (${_vm.cases.length})'),
            const Tab(text: 'Kanban'),
            _agendaTabLabel(scrollable: narrow),
            const Tab(text: 'Financeiro'),
            Tab(text: narrow ? 'Clientes' : 'Clientes (${_vm.clients.length})'),
          ],
        ),
      ),
      // O Painel só mostra números; os cadastros ficam nas outras abas.
      floatingActionButton: tab == 0
          ? null
          : FloatingActionButton.extended(
              backgroundColor: theme.primary,
              onPressed: _vm.isSaving || _finance.isSaving
                  ? null
                  : () => switch (tab) {
                        1 => _openCaseForm(),
                        2 => showNewColumnDialog(context, _vm),
                        3 => _openAgendaForm(null),
                        4 => _openFinanceForm(null),
                        _ => _openClientForm(),
                      },
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: Text(
                switch (tab) {
                  1 => 'Novo processo',
                  2 => 'Nova coluna',
                  3 => 'Novo item',
                  4 => 'Novo lançamento',
                  _ => 'Novo cliente',
                },
                style: const TextStyle(color: Colors.white),
              ),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TestEnvironmentNotice(),
          Expanded(
            child: _vm.isLoading && _vm.cases.isEmpty && _vm.clients.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabs,
                    // O arraste dos cartões do Kanban não pode virar troca de aba.
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      DashboardTab(
                        office: _vm,
                        agenda: _agenda,
                        finance: _finance,
                        filters: _areaChips(),
                        onOpenCase: _openCaseForm,
                        onOpenAgenda: () => _tabs.animateTo(3),
                      ),
                      _buildCasesTab(),
                      KanbanBoard(vm: _vm, filters: _areaChips(), onOpenCase: _openCaseForm),
                      AgendaTab(
                        vm: _agenda,
                        cases: _vm.cases,
                        onOpen: _openAgendaForm,
                        onDelete: _deleteAgendaItem,
                        onToggle: _toggleAgendaItem,
                      ),
                      FinanceTab(
                        vm: _finance,
                        cases: _vm.cases,
                        clients: _vm.clients,
                        onOpen: _openFinanceForm,
                        onDelete: _deleteFinanceEntry,
                      ),
                      _buildClientsTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _centered(Widget child) => Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 960.0), child: child),
      );

  Widget _searchField(TextEditingController controller, String hint) {
    final theme = FlutterFlowTheme.of(context);
    return TextField(
      controller: controller,
      style: TextStyle(color: theme.primaryText),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: theme.secondaryText),
        prefixIcon: Icon(Icons.search_rounded, color: theme.secondaryText),
        filled: true,
        fillColor: theme.secondaryBackground,
        isDense: true,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: theme.alternate),
          borderRadius: BorderRadius.circular(8.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: theme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(8.0),
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final theme = FlutterFlowTheme.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: theme.primary,
      backgroundColor: theme.secondaryBackground,
      labelStyle: TextStyle(color: selected ? Colors.white : theme.primaryText),
      side: BorderSide(color: selected ? theme.primary : theme.alternate),
    );
  }

  Widget _areaChips() => Wrap(
        spacing: 8.0,
        runSpacing: 8.0,
        children: [
          _chip('Todas as áreas', _vm.areaFilter == null, () => _vm.setAreaFilter(null)),
          for (final area in _vm.availableAreas) _chip(area, _vm.areaFilter == area, () => _vm.setAreaFilter(area)),
        ],
      );

  Widget _empty(String title, String message) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48.0),
      child: Column(
        children: [
          Icon(Icons.folder_open_rounded, size: 48.0, color: theme.secondaryText),
          const SizedBox(height: 12.0),
          Text(title, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0)),
          const SizedBox(height: 4.0),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    );
  }

  Widget _buildCasesTab() {
    final cases = _vm.visibleCases;
    return _centered(ListView(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
      children: [
        _searchField(_caseSearch, 'Buscar por nome, número, cliente ou parte contrária'),
        const SizedBox(height: 12.0),
        _areaChips(),
        const SizedBox(height: 8.0),
        Wrap(
          spacing: 8.0,
          children: [
            _chip('Todos', _vm.statusFilter == CaseStatusFilter.all, () => _vm.setStatusFilter(CaseStatusFilter.all)),
            _chip('Em andamento', _vm.statusFilter == CaseStatusFilter.active,
                () => _vm.setStatusFilter(CaseStatusFilter.active)),
            _chip('Finalizados', _vm.statusFilter == CaseStatusFilter.finished,
                () => _vm.setStatusFilter(CaseStatusFilter.finished)),
          ],
        ),
        const SizedBox(height: 16.0),
        if (_vm.cases.isEmpty)
          _empty('Nenhum processo cadastrado', 'Clique em "Novo processo" para cadastrar o primeiro.')
        else if (cases.isEmpty)
          _empty('Nenhum processo encontrado', 'Mude a busca ou os filtros.')
        else
          ...cases.map(_caseCard),
      ],
    ));
  }

  Widget _caseCard(LegalCase item) {
    final theme = FlutterFlowTheme.of(context);
    final client = _vm.clientById(item.clientId);
    final statusColor = item.isFinished ? _finishedColor : _activeColor;
    final status = item.isFinished
        ? 'Finalizado em ${formatDate(item.finishedOn!)} · durou ${describeElapsed(item.startedOn, item.finishedOn!)}'
        : 'Em andamento há ${describeElapsed(item.startedOn, _vm.today)}';
    final fee = item.expectedFeeCents;

    final details = <String>[
      if (client != null) 'Cliente: ${client.name}',
      if (item.opposingParty != null) 'Contra: ${item.opposingParty}',
      if (item.cnjNumber != null) 'Nº ${item.cnjNumber}',
      if (item.court != null) item.court!,
      'Início: ${formatDate(item.startedOn)}',
      if (item.caseValueCents != null) 'Valor da causa: ${formatCents(item.caseValueCents!)}',
      if (fee != null) 'Êxito (${formatPercent(item.successFeePercent!)}): ${formatCents(fee)}',
    ];

    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 12.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: () => _openCaseForm(item),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: theme.titleSmall.override(
                        font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                        color: theme.primaryText,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                    decoration: BoxDecoration(
                      color: theme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6.0),
                    ),
                    child: Text(item.area, style: TextStyle(color: theme.primary, fontSize: 12.0)),
                  ),
                  IconButton(
                    tooltip: 'Excluir processo',
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
                    onPressed: () => _deleteCase(item),
                  ),
                ],
              ),
              const SizedBox(height: 4.0),
              Row(
                children: [
                  Icon(item.isFinished ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                      size: 16.0, color: statusColor),
                  const SizedBox(width: 6.0),
                  Expanded(
                    child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 8.0),
              Text(details.join('  ·  '), style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClientsTab() {
    final clients = _vm.visibleClients;
    final theme = FlutterFlowTheme.of(context);
    return _centered(ListView(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
      children: [
        _searchField(_clientSearch, 'Buscar por nome, e-mail ou CPF/CNPJ'),
        const SizedBox(height: 16.0),
        if (_vm.clients.isEmpty)
          _empty('Nenhum cliente cadastrado', 'Clique em "Novo cliente" para cadastrar o primeiro.')
        else if (clients.isEmpty)
          _empty('Nenhum cliente encontrado', 'Mude a busca.')
        else
          for (final client in clients)
            Card(
              color: theme.secondaryBackground,
              margin: const EdgeInsets.only(bottom: 12.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.0),
                side: BorderSide(color: theme.alternate),
              ),
              child: ListTile(
                onTap: () => _openClientForm(client),
                leading: CircleAvatar(
                  backgroundColor: theme.primary.withValues(alpha: 0.15),
                  child: Text(
                    client.name.trim().isEmpty ? '?' : client.name.trim()[0].toUpperCase(),
                    style: TextStyle(color: theme.primary, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(client.name, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  [
                    if (client.document != null) client.document!,
                    if (client.phone != null) client.phone!,
                    if (client.email != null) client.email!,
                    _caseCountLabel(_vm.caseCountOf(client.id)),
                  ].join('  ·  '),
                  style: TextStyle(color: theme.secondaryText),
                ),
                trailing: IconButton(
                  tooltip: 'Excluir cliente',
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
                  onPressed: () => _deleteClient(client),
                ),
              ),
            ),
      ],
    ));
  }

  String _caseCountLabel(int count) => switch (count) {
        0 => 'Nenhum processo',
        1 => '1 processo',
        _ => '$count processos',
      };
}
