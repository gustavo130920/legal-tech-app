import '/components/theme_toggle_button.dart';
import '/core/theme/status_colors.dart';
import '/app_state.dart';
import '/core/errors/user_messages.dart';
import '/features/library/data/areas_repository.dart';
import '/features/library/domain/legal_areas.dart';
import '/features/library/ui/areas_view_model.dart';
import '/features/office/data/agenda_repository.dart';
import '/features/office/data/crm_repository.dart';
import '/features/office/data/finance_repository.dart';
import '/features/office/data/office_repository.dart';
import '/features/office/data/publications_repository.dart';
import '/features/office/domain/agenda.dart';
import '/features/office/domain/contacts.dart';
import '/features/office/domain/crm.dart';
import '/features/office/domain/dashboard.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/domain/publications.dart';
import '/features/office/ui/agenda_view_model.dart';
import '/features/office/ui/crm_view_model.dart';
import '/features/office/ui/finance_view_model.dart';
import '/features/office/ui/office_view_model.dart';
import '/features/office/ui/publications_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main_menu/main_menu_widget.dart';
import 'agenda_form_dialog.dart';
import 'agenda_tab.dart';
import 'case_agenda.dart';
import 'case_form_dialog.dart';
import 'client_form_dialog.dart';
import 'client_history_dialog.dart';
import 'contact_form_dialog.dart';
import 'contacts_tab.dart';
import 'crm_tab.dart';
import 'dashboard_tab.dart';
import 'finance_form_dialog.dart';
import 'finance_tab.dart';
import 'kanban_board.dart';
import 'office_sections.dart';
import 'publications_tab.dart';

/// Gestão do escritório: painel, processos, Kanban, agenda, publicações,
/// financeiro, clientes, CRM e contatos.
///
/// O Painel é a primeira opção do menu lateral: ao abrir a tela o advogado já vê os atrasados
/// da agenda, os processos que passaram da média e o dinheiro dos últimos meses.
class OfficeWidget extends StatefulWidget {
  const OfficeWidget({
    super.key,
    this.viewModel,
    this.agendaViewModel,
    this.financeViewModel,
    this.crmViewModel,
    this.publicationsViewModel,
  });

  static String routeName = 'Office';
  static String routePath = '/office';

  /// Permite injetar o view model nos testes.
  final OfficeViewModel? viewModel;
  final AgendaViewModel? agendaViewModel;
  final FinanceViewModel? financeViewModel;
  final CrmViewModel? crmViewModel;
  final PublicationsViewModel? publicationsViewModel;

  @override
  State<OfficeWidget> createState() => _OfficeWidgetState();
}

class _OfficeWidgetState extends State<OfficeWidget> {
  late final OfficeViewModel _vm;
  late final AgendaViewModel _agenda;
  late final FinanceViewModel _finance;
  late final CrmViewModel _crm;
  late final PublicationsViewModel _publications;
  OfficeSection _section = OfficeSection.dashboard;
  final _caseSearch = TextEditingController();
  final _clientSearch = TextEditingController();
  final _contactSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    _vm = widget.viewModel ??
        OfficeViewModel(
          repository: SupabaseOfficeRepository(Supabase.instance.client),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
          savedAreas: globalSavedAreas.isNotEmpty ? globalSavedAreas : builtInAreas.toSet(),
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
    _crm = widget.crmViewModel ??
        CrmViewModel(
          repository: SupabaseCrmRepository(Supabase.instance.client),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
        );
    _publications = widget.publicationsViewModel ??
        PublicationsViewModel(
          repository: CnjPublicationsRepository(),
          store: BrowserOabStore(),
          currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
        );
    _vm.addListener(_onChanged);
    _agenda.addListener(_onChanged);
    _finance.addListener(_onChanged);
    _crm.addListener(_onChanged);
    _publications.addListener(_onChanged);
    _caseSearch.addListener(() => _vm.setCaseQuery(_caseSearch.text));
    _clientSearch.addListener(() => _vm.setClientQuery(_clientSearch.text));
    _contactSearch.addListener(() => _crm.setQuery(_contactSearch.text));
    _load();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    _agenda.removeListener(_onChanged);
    _finance.removeListener(_onChanged);
    _crm.removeListener(_onChanged);
    _publications.removeListener(_onChanged);
    if (widget.viewModel == null) _vm.dispose();
    if (widget.agendaViewModel == null) _agenda.dispose();
    if (widget.financeViewModel == null) _finance.dispose();
    if (widget.crmViewModel == null) _crm.dispose();
    if (widget.publicationsViewModel == null) _publications.dispose();
    _caseSearch.dispose();
    _clientSearch.dispose();
    _contactSearch.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (widget.viewModel == null && globalSavedAreas.isEmpty) await _restoreAreas();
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
    try {
      await _crm.load();
    } catch (e) {
      _showMessage('Erro ao carregar conversas e contatos. ${friendlyError(e)}', color: Colors.red);
    }
  }

  /// Página recarregada: busca as áreas do advogado, que só o menu carregava.
  Future<void> _restoreAreas() async {
    try {
      final client = Supabase.instance.client;
      await restoreSavedAreas(
        repository: SupabaseAreasRepository(client),
        currentUserId: () => client.auth.currentUser?.id,
      );
      if (mounted && globalSavedAreas.isNotEmpty) _vm.setSavedAreas(globalSavedAreas);
    } catch (e) {
      // Sem as áreas salvas a tela continua funcionando com a lista padrão.
      debugPrint('Falha ao carregar as áreas: $e');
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

  Future<void> _openClientForm([Client? client]) => _openRegistration(client, CrmStage.client);

  /// Cliente e atendimento são o mesmo cadastro; só muda a etapa inicial.
  Future<void> _openRegistration(Client? client, CrmStage initialStage) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ClientFormDialog(
        client: client,
        initialStage: initialStage,
        onSave: (input) => _vm.saveClient(input, id: client?.id),
      ),
    );
    if (saved == true) _showMessage('Cadastro salvo com sucesso!', color: Colors.green);
  }

  Future<void> _updateClient(Client client, ClientInput input, String message) async {
    try {
      await _vm.saveClient(input, id: client.id);
      _showMessage(message, color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao salvar. ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _openHistory(Client client) =>
      showDialog<void>(context: context, builder: (_) => ClientHistoryDialog(client: client, vm: _crm));

  Future<void> _openContactForm([Contact? contact]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ContactFormDialog(
        contact: contact,
        cases: _vm.cases,
        onSave: (input) => _crm.saveContact(input, id: contact?.id),
      ),
    );
    if (saved == true) _showMessage('Contato salvo com sucesso!', color: Colors.green);
  }

  Future<void> _deleteContact(Contact contact) async {
    if (!await _confirm('Excluir contato', 'Excluir ${contact.name}? Essa ação não pode ser desfeita.')) return;
    try {
      await _crm.deleteContact(contact.id);
      _showMessage('Contato excluído.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir contato. ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _openAgendaForm(AgendaItem? item, {DateTime? day, int? processId}) async {
    final filter = processId ?? _agenda.processFilter;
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

  /// Prazo a partir de uma publicação. A data fica em branco de propósito:
  /// quem conta o prazo é o advogado. O filtro da agenda não vale aqui, para o
  /// prazo não cair em outro processo.
  Future<void> _openDeadlineFor(Publication publication, LegalCase? legalCase) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AgendaFormDialog(
        cases: _vm.cases,
        initialProcessId: legalCase?.id,
        initialTitle: deadlineTitleFor(publication),
        initialNotes: deadlineNotesFor(publication),
        onSave: _agenda.save,
      ),
    );
    if (saved == true) _showMessage('Prazo salvo na agenda!', color: Colors.green);
  }

  Future<void> _openLink(Uri link) async {
    try {
      if (await launchUrl(link, webOnlyWindowName: '_blank')) return;
    } catch (e) {
      debugPrint('Falha ao abrir o link: $e');
    }
    _showMessage('Não foi possível abrir o link.', color: Colors.red);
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
    final talks = switch (_crm.interactionsOf(client.id).length) {
      0 => '',
      1 => '\n\nA conversa registrada com essa pessoa também será apagada.',
      final count => '\n\nAs $count conversas registradas com essa pessoa também serão apagadas.',
    };
    if (!await _confirm(
        'Excluir cadastro', 'Excluir ${client.name}? Essa ação não pode ser desfeita.$talks$keep')) {
      return;
    }
    try {
      await _vm.deleteClient(client.id);
      _showMessage('Cliente excluído.', color: Colors.green);
    } catch (e) {
      _showMessage('Erro ao excluir cliente. ${friendlyError(e)}', color: Colors.red);
    }
  }

  /// No celular o menu abre por cima da tela; aqui ele fecha ao escolher.
  Widget _sideMenu(BuildContext context, {required bool inDrawer}) => OfficeSideMenu(
        current: _section,
        counts: {OfficeSection.cases: _vm.cases.length, OfficeSection.clients: _vm.registeredClients.length},
        overdue: {
          OfficeSection.agenda: countAgenda(_agenda.items, _agenda.today).overdue,
          OfficeSection.crm: countOverdueContacts(_vm.clients, _crm.today),
        },
        onSelected: (section) {
          if (inDrawer) Navigator.pop(context);
          setState(() => _section = section);
        },
      );

  Widget _buildSection() => switch (_section) {
        OfficeSection.dashboard => DashboardTab(
            office: _vm,
            agenda: _agenda,
            finance: _finance,
            filters: _areaChips(),
            onOpenCase: _openCaseForm,
            onOpenAgenda: () => setState(() => _section = OfficeSection.agenda),
          ),
        OfficeSection.cases => _buildCasesTab(),
        OfficeSection.kanban => KanbanBoard(vm: _vm, filters: _areaChips(), onOpenCase: _openCaseForm),
        OfficeSection.agenda => AgendaTab(
            vm: _agenda,
            cases: _vm.cases,
            onOpen: _openAgendaForm,
            onDelete: _deleteAgendaItem,
            onToggle: _toggleAgendaItem,
          ),
        OfficeSection.publications => PublicationsTab(
            vm: _publications,
            cases: _vm.cases,
            onOpenCase: _openCaseForm,
            onCreateDeadline: _openDeadlineFor,
            onOpenLink: _openLink,
          ),
        OfficeSection.finance => FinanceTab(
            vm: _finance,
            cases: _vm.cases,
            clients: _vm.clients,
            onOpen: _openFinanceForm,
            onDelete: _deleteFinanceEntry,
          ),
        OfficeSection.clients => _buildClientsTab(),
        OfficeSection.crm => CrmTab(
            vm: _crm,
            clients: _vm.clients,
            onEdit: _openClientForm,
            onHistory: _openHistory,
            onStage: (client, stage) =>
                _updateClient(client, client.toInput(stage: stage), '${client.name}: ${stage.label}.'),
            onNextContact: (client, date) => _updateClient(
                client, client.toInput(nextContactOn: date), 'Próximo contato marcado para ${formatDate(date)}.'),
            onDelete: _deleteClient,
          ),
        OfficeSection.contacts => ContactsTab(
            vm: _crm,
            clients: _vm.clients,
            cases: _vm.cases,
            searchField: _searchField(_contactSearch, 'Buscar por nome, telefone, e-mail ou empresa'),
            onOpenClient: _openClientForm,
            onOpenContact: _openContactForm,
            onDelete: _deleteContact,
          ),
      };

  /// Botão de cadastro da seção. O Painel e as Publicações não têm.
  Widget? _addButton(FlutterFlowTheme theme) {
    final (String, VoidCallback)? action = switch (_section) {
      OfficeSection.dashboard || OfficeSection.publications => null,
      OfficeSection.cases => ('Novo processo', _openCaseForm),
      OfficeSection.kanban => ('Nova coluna', () => showNewColumnDialog(context, _vm)),
      OfficeSection.agenda => ('Novo item', () => _openAgendaForm(null)),
      OfficeSection.finance => ('Novo lançamento', () => _openFinanceForm(null)),
      OfficeSection.clients => ('Novo cliente', _openClientForm),
      OfficeSection.crm => ('Novo atendimento', () => _openRegistration(null, CrmStage.lead)),
      OfficeSection.contacts => ('Novo contato', _openContactForm),
    };
    if (action == null) return null;
    final (label, onPressed) = action;
    return FloatingActionButton.extended(
      backgroundColor: theme.primary,
      onPressed: _vm.isSaving || _finance.isSaving || _crm.isSaving ? null : onPressed,
      icon: const Icon(Icons.add_rounded, color: Colors.white),
      label: Text(label, style: const TextStyle(color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      drawer: wide
          ? null
          : Drawer(
              width: 260.0,
              backgroundColor: theme.secondaryBackground,
              child: SafeArea(child: Builder(builder: (context) => _sideMenu(context, inDrawer: true))),
            ),
      appBar: AppBar(
        backgroundColor: theme.secondaryBackground,
        automaticallyImplyLeading: false,
        leadingWidth: wide ? null : 96.0,
        leading: Row(
          children: [
            if (!wide)
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Abrir menu',
                  icon: Icon(Icons.menu_rounded, color: theme.primaryText),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
            IconButton(
              tooltip: 'Voltar ao início',
              icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
              onPressed: () => context.goNamed(MainMenuWidget.routeName),
            ),
          ],
        ),
        title: Text(
          // No celular o menu fica escondido: o título diz onde a pessoa está.
          wide ? 'Gestão do escritório' : _section.label,
          style: theme.titleMedium.override(
            font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
            color: theme.primaryText,
          ),
        ),
        centerTitle: false,
        elevation: 0.0,
        actions: const [ThemeToggleButton(), SizedBox(width: 8.0)],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: theme.alternate, height: 1.0),
        ),
      ),
      floatingActionButton: _addButton(theme),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) ...[
            SizedBox(width: OfficeSideMenu.width, child: _sideMenu(context, inDrawer: false)),
            VerticalDivider(width: 1.0, thickness: 1.0, color: theme.alternate),
          ],
          Expanded(
            child: _vm.isLoading && _vm.cases.isEmpty && _vm.clients.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : KeyedSubtree(key: ValueKey(_section), child: _buildSection()),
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
    final statusColor = item.isFinished ? StatusColors.of(context).done : StatusColors.of(context).soon;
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
      if (item.expectedLossFeeCents case final lossFee?)
        'Sucumbência (${formatPercent(item.lossFeePercent!)}): ${formatCents(lossFee)}',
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
              CaseAgenda(
                key: ValueKey('case-agenda-${item.id}'),
                legalCase: item,
                items: _agenda.items,
                today: _agenda.today,
                onOpen: _openAgendaForm,
                onAdd: () => _openAgendaForm(null, processId: item.id),
              ),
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
        if (_vm.registeredClients.isEmpty)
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
