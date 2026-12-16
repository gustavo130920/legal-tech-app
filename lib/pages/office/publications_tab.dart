import '/core/theme/status_colors.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/domain/publications.dart';
import '/features/office/ui/publications_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';
import 'publication_dialog.dart';

/// Publicações do Diário de Justiça Eletrônico Nacional que citam a OAB do
/// advogado. Nada é gravado no banco: cada busca consulta o CNJ na hora.
class PublicationsTab extends StatefulWidget {
  const PublicationsTab({
    super.key,
    required this.vm,
    required this.cases,
    required this.onOpenCase,
    required this.onCreateDeadline,
    required this.onOpenLink,
  });

  final PublicationsViewModel vm;
  final List<LegalCase> cases;
  final void Function(LegalCase item) onOpenCase;
  final void Function(Publication publication, LegalCase? legalCase) onCreateDeadline;
  final void Function(Uri link) onOpenLink;

  @override
  State<PublicationsTab> createState() => _PublicationsTabState();
}

class _PublicationsTabState extends State<PublicationsTab> {
  late final _oab = TextEditingController(text: widget.vm.oabText);
  late final _from = TextEditingController(text: widget.vm.fromText);
  late final _to = TextEditingController(text: widget.vm.toText);

  PublicationsViewModel get _vm => widget.vm;

  @override
  void initState() {
    super.initState();
    _oab.addListener(() => _vm.oabText = _oab.text);
    _from.addListener(_datesChanged);
    _to.addListener(_datesChanged);
    _restore();
  }

  Future<void> _restore() async {
    await _vm.restoreOab();
    if (mounted && _oab.text.isEmpty) _oab.text = _vm.oabText;
  }

  /// Também repinta os atalhos de período.
  void _datesChanged() => setState(() {
        _vm.fromText = _from.text;
        _vm.toText = _to.text;
      });

  void _setLastDays(int days) {
    _vm.setLastDays(days);
    final (from, to) = (_vm.fromText, _vm.toText);
    _from.text = from;
    _to.text = to;
  }

  @override
  void dispose() {
    for (final controller in [_oab, _from, _to]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _openDetails(Publication publication) {
    final legalCase = caseOfPublication(publication, widget.cases);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => PublicationDialog(
        publication: publication,
        legalCase: legalCase,
        onOpenLink: widget.onOpenLink,
        onCreateDeadline: () {
          Navigator.pop(dialogContext);
          widget.onCreateDeadline(publication, legalCase);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _vm.visible(widget.cases);
    final children = <Widget>[
      _form(context),
      const SizedBox(height: 12.0),
      _notice(context),
      const SizedBox(height: 16.0),
      if (_vm.search != null) ..._results(context, visible),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 32.0),
          children: children,
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final style = OfficeFormStyle(context);
    final theme = style.theme;
    return Card(
      color: theme.secondaryBackground,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ResponsivePair(
              first: TextField(
                controller: _oab,
                style: style.fieldStyle,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _vm.isLoading ? null : _vm.submit(),
                decoration: style.decoration(
                  label: 'Número da OAB *',
                  hint: 'Ex: 123456',
                  helper: 'Inscrição suplementar: com a letra, 1234-A.',
                  error: _vm.errors['oab'],
                ),
              ),
              second: DropdownButtonFormField<String>(
                // A OAB lembrada chega depois: a chave faz o campo mostrá-la.
                key: ValueKey('oab-state-${_vm.state}'),
                initialValue: _vm.state,
                isExpanded: true,
                menuMaxHeight: 360.0,
                dropdownColor: theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Estado da OAB *', error: _vm.errors['state']),
                items: [
                  for (final state in brazilianStates) DropdownMenuItem(value: state, child: Text(state)),
                ],
                onChanged: _vm.setState,
              ),
            ),
            const SizedBox(height: 12.0),
            ResponsivePair(
              first: style.dateField(controller: _from, label: 'De *', error: _vm.errors['from']),
              second: style.dateField(controller: _to, label: 'Até *', error: _vm.errors['to']),
            ),
            const SizedBox(height: 12.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _chip(context, 'Hoje', _vm.isLastDays(0), () => _setLastDays(0)),
                _chip(context, 'Últimos 7 dias', _vm.isLastDays(7), () => _setLastDays(7)),
                _chip(context, 'Últimos 30 dias', _vm.isLastDays(30), () => _setLastDays(30)),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
                  ),
                  onPressed: _vm.isLoading ? null : _vm.submit,
                  icon: const Icon(Icons.search_rounded, color: Colors.white),
                  label: const Text('Buscar publicações', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _notice(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 18.0, color: StatusColors.of(context).warning),
        const SizedBox(width: 8.0),
        Expanded(
          child: Text(
            'Fonte: Diário de Justiça Eletrônico Nacional (DJEN), do CNJ. Esta busca é uma ajuda e não substitui a '
            'conferência no diário oficial e no sistema do tribunal. O app não calcula prazos.',
            style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
          ),
        ),
      ],
    );
  }

  List<Widget> _results(BuildContext context, List<Publication> visible) {
    final theme = FlutterFlowTheme.of(context);
    final search = _vm.search!;
    final total = _vm.items.length;
    final mine = _vm.items.where((item) => caseOfPublication(item, widget.cases) != null).length;
    return [
      Text(
        'OAB ${search.oab} · ${formatDate(search.from)} a ${formatDate(search.to)}',
        style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0),
      ),
      const SizedBox(height: 8.0),
      if (total > 0) ...[
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            _chip(context, 'Todas ($total)', !_vm.onlyMyCases, () => _vm.setOnlyMyCases(false)),
            _chip(context, 'Dos meus processos ($mine)', _vm.onlyMyCases, () => _vm.setOnlyMyCases(true)),
          ],
        ),
        const SizedBox(height: 12.0),
      ],
      if (_vm.isTruncated)
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Text(
            'O CNJ mostra no máximo ${PublicationsViewModel.maxResults} resultados. Diminua o período para ver todos.',
            style: TextStyle(color: StatusColors.of(context).warning),
          ),
        ),
      if (total == 0 && !_vm.isLoading && _vm.failure == null)
        _message(context, Icons.inbox_rounded, 'Nenhuma publicação encontrada',
            'Confira o número da OAB e o período. O diário pode não trazer tudo, como as intimações pessoais.')
      else if (total > 0 && visible.isEmpty)
        _message(context, Icons.folder_off_rounded, 'Nenhuma é dos seus processos',
            'A ligação é feita pelo número do processo. Confira se ele está preenchido no cadastro.'),
      for (final publication in visible) _card(context, publication),
      if (_vm.isLoading)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32.0),
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12.0),
              Text('Consultando o CNJ...', style: TextStyle(color: theme.secondaryText)),
            ],
          ),
        )
      else if (_vm.failure != null) ...[
        _message(context, Icons.cloud_off_rounded, 'A busca não foi concluída', _vm.failure!),
        Center(child: OutlinedButton(onPressed: _vm.retry, child: const Text('Tentar de novo'))),
      ] else if (_vm.hasMore)
        Center(
          child: OutlinedButton(onPressed: _vm.loadMore, child: const Text('Carregar mais publicações')),
        ),
    ];
  }

  Widget _message(BuildContext context, IconData icon, String title, String message) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      child: Column(
        children: [
          Icon(icon, size: 48.0, color: theme.secondaryText),
          const SizedBox(height: 12.0),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0),
          ),
          const SizedBox(height: 4.0),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool selected, VoidCallback onTap) {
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

  Widget _card(BuildContext context, Publication publication) {
    final theme = FlutterFlowTheme.of(context);
    final colors = StatusColors.of(context);
    final legalCase = caseOfPublication(publication, widget.cases);
    final date = publication.availableOn;
    return Card(
      key: ValueKey('publication-${publication.id}'),
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 12.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: () => _openDetails(publication),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8.0,
                runSpacing: 4.0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    [publication.kind, publication.court].where((part) => part.isNotEmpty).join(' · '),
                    style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    date == null ? 'Sem data' : 'Disponibilizada em ${formatDate(date)}',
                    style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
                  ),
                  if (publication.isCancelled)
                    Text(
                      'Cancelada pelo tribunal',
                      style: TextStyle(color: colors.overdue, fontWeight: FontWeight.w600, fontSize: 13.0),
                    ),
                ],
              ),
              const SizedBox(height: 4.0),
              if (publication.processNumber.isNotEmpty)
                Text('Processo ${publication.processNumber}', style: TextStyle(color: theme.primaryText)),
              if (publication.department.isNotEmpty)
                Text(publication.department, style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
              if (legalCase != null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: colors.soon,
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  ),
                  icon: const Icon(Icons.gavel_rounded, size: 18.0),
                  label: Text('Seu processo: ${legalCase.title}', overflow: TextOverflow.ellipsis),
                  onPressed: () => widget.onOpenCase(legalCase),
                ),
              const SizedBox(height: 4.0),
              Text(
                publication.text.isEmpty ? 'O tribunal não enviou o texto.' : publication.text.replaceAll('\n', ' '),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
              ),
              Wrap(
                spacing: 4.0,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.article_outlined, size: 18.0),
                    label: const Text('Ler tudo'),
                    onPressed: () => _openDetails(publication),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.event_note_rounded, size: 18.0),
                    label: const Text('Criar prazo'),
                    onPressed: () => widget.onCreateDeadline(publication, legalCase),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
