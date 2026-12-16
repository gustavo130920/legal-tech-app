import '/core/errors/user_messages.dart';
import '/components/button/button_widget.dart';
import '/components/quick_action/quick_action_widget.dart';
import '/components/theme_toggle_button.dart';
import '/features/library/data/areas_repository.dart';
import '/features/library/domain/legal_areas.dart';
import '/features/library/ui/areas_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'add_area_field.dart';
import 'main_menu_model.dart';
export 'main_menu_model.dart';

import '../../app_state.dart';

class MainMenuWidget extends StatefulWidget {
  const MainMenuWidget({super.key});

  static String routeName = 'MainMenu';
  static String routePath = '/mainMenu';

  @override
  State<MainMenuWidget> createState() => _MainMenuWidgetState();
}

class _MainMenuWidgetState extends State<MainMenuWidget> {
  late MainMenuModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  late final AreasViewModel _areas;

  String _userName = 'Usuário';
  String _userInitials = 'US';
  bool _isLoading = true;
  bool _areaSettingsOpen = false;

  bool get _showAreaSettings => _areaSettingsOpen || _areas.saved.isEmpty;

  static const Map<String, IconData> _areaIcons = {
    'Trabalhista': Icons.work_rounded,
    'Civil': Icons.gavel_rounded,
    'Penal': Icons.balance_rounded,
    'Previdenciário': Icons.account_balance_rounded,
    'Tributário': Icons.attach_money_rounded,
    'Empresarial': Icons.corporate_fare_rounded,
    'Contratos': Icons.description_rounded,
  };

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => MainMenuModel());

    _areas = AreasViewModel(
      repository: SupabaseAreasRepository(Supabase.instance.client),
      currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
    )..addListener(() => safeSetState(() {}));

    _initializeDashboard();
  }

  @override
  void dispose() {
    _areas.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _initializeDashboard() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user != null) {
      final fullName = user.userMetadata?['full_name'] as String? ?? 'Dr. Advogado';
      
      final names = fullName.trim().split(' ');
      String initials = '';
      if (names.isNotEmpty) initials += names.first[0].toUpperCase();
      if (names.length > 1) initials += names.last[0].toUpperCase();

      try {
        await _areas.load();
        if (!mounted || Supabase.instance.client.auth.currentUser?.id != user.id) return;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao carregar suas áreas. ${friendlyError(e)}'), backgroundColor: Colors.red),
          );
        }
      }

      safeSetState(() {
        _userName = fullName;
        _userInitials = initials.isNotEmpty ? initials : 'US';
        _isLoading = false;
      });
    } else {
      safeSetState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
      
      // CORREÇÃO: Limpeza profunda de RAM ao fazer logout para evitar vazamento de dados entre contas
      clearSessionMemory();

      if (mounted) {
        context.goNamed(LoginWidget.routeName);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao sair da conta. ${friendlyError(e)}'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _saveAreas() async {
    try {
      await _areas.save();
      if (!mounted) return;
      safeSetState(() => _areaSettingsOpen = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Configurações salvas com sucesso!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar configurações. ${friendlyError(e)}'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildGettingStarted() {
    final theme = FlutterFlowTheme.of(context);
    const steps = [
      'Escolha suas áreas de atuação abaixo e clique em "Salvar Configuração".',
      'Abra uma área e crie sua primeira peça.',
      'Adicione tópicos, preencha os dados do cliente e gere o documento.',
    ];

    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: theme.secondaryBackground,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: theme.primary, width: 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Comece por aqui',
            style: theme.titleMedium.override(
              font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
              color: theme.primaryText,
            ),
          ),
          for (var index = 0; index < steps.length; index++)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24.0,
                  height: 24.0,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: theme.primary, shape: BoxShape.circle),
                  child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 12.0, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Text(
                    steps[index],
                    style: theme.bodyMedium.override(font: GoogleFonts.inter(), color: theme.primaryText),
                  ),
                ),
              ],
            ),
        ].divide(const SizedBox(height: 12.0)),
      ),
    );
  }

  Widget _buildAreaConfigCard({
    required String name,
    required IconData icon,
  }) {
    final isSelected = _areas.selected.contains(name);

    return InkWell(
      onTap: () => _areas.toggle(name),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: FlutterFlowTheme.of(context).primaryBackground,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: isSelected
                ? FlutterFlowTheme.of(context).primary
                : FlutterFlowTheme.of(context).alternate,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 20.0,
                height: 20.0,
                decoration: BoxDecoration(
                  color: isSelected ? FlutterFlowTheme.of(context).primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(4.0),
                  border: Border.all(
                    color: isSelected ? FlutterFlowTheme.of(context).primary : FlutterFlowTheme.of(context).alternate,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: isSelected ? const Icon(Icons.check_rounded, color: Colors.white, size: 14.0) : null,
              ),
              const SizedBox(width: 16.0),
              Icon(
                icon,
                color: isSelected ? FlutterFlowTheme.of(context).primary : FlutterFlowTheme.of(context).secondaryText,
                size: 24.0,
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FlutterFlowTheme.of(context).labelMedium.override(
                        font: GoogleFonts.inter(fontWeight: isSelected ? FontWeight.bold : FontWeight.w500),
                        color: isSelected ? FlutterFlowTheme.of(context).primaryText : FlutterFlowTheme.of(context).secondaryText,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveModuleCard({
    required String name,
    required IconData icon,
    required int topicCount,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: FlutterFlowTheme.of(context).secondaryBackground,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: FlutterFlowTheme.of(context).alternate, width: 1.0),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48.0, height: 48.0,
                decoration: BoxDecoration(
                  color: const Color(0x1A14B8A6),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: FlutterFlowTheme.of(context).primary, size: 24.0),
              ),
              const SizedBox(width: 16.0),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: FlutterFlowTheme.of(context).titleSmall.override(
                            font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                            color: FlutterFlowTheme.of(context).primaryText,
                          ),
                    ),
                    if (topicCount > 0) ...[
                      const SizedBox(height: 4.0),
                      Text(
                        topicCount == 1 ? '1 Tópico Disponível' : '$topicCount Tópicos Disponíveis',
                        style: FlutterFlowTheme.of(context).bodySmall.override(
                              font: GoogleFonts.inter(),
                              color: FlutterFlowTheme.of(context).secondaryText,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: FlutterFlowTheme.of(context).secondaryText, size: 24.0),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: FlutterFlowTheme.of(context).primaryBackground,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: FlutterFlowTheme.of(context).primaryBackground,
        body: SingleChildScrollView(
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Container(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Olá, $_userName',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FlutterFlowTheme.of(context).titleLarge.override(
                                        font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                                        color: FlutterFlowTheme.of(context).primaryText,
                                      ),
                                ),
                                Text(
                                  'Bem-vindo ao LegalTech',
                                  style: FlutterFlowTheme.of(context).bodyMedium.override(
                                        font: GoogleFonts.inter(),
                                        color: FlutterFlowTheme.of(context).secondaryText,
                                      ),
                                ),
                              ].divide(const SizedBox(height: 4.0)),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 44.0, height: 44.0,
                                decoration: BoxDecoration(color: FlutterFlowTheme.of(context).primary, shape: BoxShape.circle),
                                alignment: const AlignmentDirectional(0.0, 0.0),
                                child: Text(
                                  _userInitials,
                                  textAlign: TextAlign.center,
                                  style: FlutterFlowTheme.of(context).labelMedium.override(
                                        font: GoogleFonts.inter(fontWeight: FontWeight.w600),
                                        color: FlutterFlowTheme.of(context).onPrimary,
                                        fontSize: 16.72,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8.0),
                              const ThemeToggleButton(),
                              IconButton(
                                tooltip: 'Sair da conta',
                                icon: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 22.0),
                                onPressed: _signOut,
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_areas.saved.isEmpty) _buildGettingStarted(),
                      if (_areas.saved.isNotEmpty)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Minhas Áreas',
                                style: FlutterFlowTheme.of(context).titleMedium.override(
                                      font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                                      color: FlutterFlowTheme.of(context).primaryText,
                                    ),
                              ),
                            ],
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ..._areas.saved.map((area) {
                                  final icon = _areaIcons[area] ?? Icons.folder_rounded;
                                  final topicsList = globalAreaDatabase[area]?['topics'] as List?;
                                  final int topicCount = topicsList?.length ?? 0;

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8.0),
                                    child: _buildActiveModuleCard(
                                      name: areaLabel(area),
                                      icon: icon,
                                      topicCount: topicCount,
                                      onTap: () {
                                        globalCurrentArea = area;
                                        context.pushNamed(AreaWorkspaceWidget.routeName, queryParameters: {'area': area});
                                      },
                                    ),
                                  );
                                }).toList(),
                            ],
                          ),
                        ].divide(const SizedBox(height: 16.0)),
                      ),
                      if (_areas.saved.isNotEmpty)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Ações Rápidas',
                            style: FlutterFlowTheme.of(context).titleMedium.override(
                                  font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                                  color: FlutterFlowTheme.of(context).primaryText,
                                ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Expanded(
                                flex: 1,
                                child: InkWell(
                                  onTap: () async => context.pushNamed(AddTopicModalWidget.routeName),
                                  child: wrapWithModel(
                                    model: _model.quickActionModel1,
                                    updateCallback: () => safeSetState(() {}),
                                    child: QuickActionWidget(
                                      icon: Icon(Icons.add_box_rounded, color: FlutterFlowTheme.of(context).primary, size: 20.0),
                                      label: 'Novo Tópico',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16.0),
                              Expanded(
                                flex: 1,
                                child: InkWell(
                                  onTap: () async => context.pushNamed(OfficeWidget.routeName),
                                  child: wrapWithModel(
                                    model: _model.quickActionModel2,
                                    updateCallback: () => safeSetState(() {}),
                                    child: QuickActionWidget(
                                      icon: Icon(Icons.folder_shared_rounded, color: FlutterFlowTheme.of(context).primary, size: 20.0),
                                      label: 'Processos e Clientes',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ].divide(const SizedBox(height: 16.0)),
                      ),
                      if (_areas.saved.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => safeSetState(() => _areaSettingsOpen = !_areaSettingsOpen),
                            icon: Icon(_areaSettingsOpen ? Icons.expand_less_rounded : Icons.tune_rounded, size: 18.0, color: FlutterFlowTheme.of(context).secondaryText),
                            label: Text(_areaSettingsOpen ? 'Fechar ajuste de áreas' : 'Ajustar áreas', style: TextStyle(color: FlutterFlowTheme.of(context).secondaryText)),
                          ),
                        ),
                      if (_showAreaSettings)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Áreas de Atuação',
                            style: FlutterFlowTheme.of(context).titleMedium.override(
                                  font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                                  color: FlutterFlowTheme.of(context).primaryText,
                                ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: FlutterFlowTheme.of(context).secondaryBackground,
                              borderRadius: BorderRadius.circular(16.0),
                              border: Border.all(color: FlutterFlowTheme.of(context).alternate, width: 1.0),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Container(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Selecione suas áreas de atuação para personalizar sua criação de documentos',
                                      style: FlutterFlowTheme.of(context).bodySmall.override(
                                            font: GoogleFonts.inter(),
                                            color: FlutterFlowTheme.of(context).secondaryText,
                                          ),
                                    ),
                                    GridView(
                                      padding: EdgeInsets.zero,
                                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: 350.0,
                                        crossAxisSpacing: 16.0, mainAxisSpacing: 16.0, mainAxisExtent: 64.0,
                                      ),
                                      primary: false, shrinkWrap: true, scrollDirection: Axis.vertical,
                                      children: [
                                        for (final area in _areas.options)
                                          _buildAreaConfigCard(name: area, icon: _areaIcons[area] ?? Icons.folder_rounded),
                                      ],
                                    ),
                                    AddAreaField(onAdd: _areas.addCustom),
                                    const SizedBox(height: 8.0),
                                    InkWell(
                                      onTap: _areas.isSaving ? null : _saveAreas,
                                      child: wrapWithModel(
                                        model: _model.buttonModel,
                                        updateCallback: () => safeSetState(() {}),
                                        child: ButtonWidget(
                                          icon: Icon(Icons.save_rounded, color: FlutterFlowTheme.of(context).onPrimary, size: 24.0),
                                          iconPresent: true, iconEndPresent: false,
                                          content: _areas.isSaving ? 'Salvando...' : 'Salvar Configuração',
                                          variant: 'primary', size: 'medium', fullWidth: true, loading: false, disabled: _areas.isSaving,
                                        ),
                                      ),
                                    ),
                                  ].divide(const SizedBox(height: 16.0)),
                                ),
                              ),
                            ),
                          ),
                        ].divide(const SizedBox(height: 16.0)),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(0.0, 32.0, 0.0, 32.0),
                        child: Container(
                          alignment: const AlignmentDirectional(0.0, 0.0),
                          child: Text(
                            'LegalTech v1.0.5',
                            style: FlutterFlowTheme.of(context).labelSmall.override(
                                  font: GoogleFonts.inter(),
                                  color: FlutterFlowTheme.of(context).onSurface,
                                ),
                          ),
                        ),
                      ),
                    ].divide(const SizedBox(height: 32.0)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}