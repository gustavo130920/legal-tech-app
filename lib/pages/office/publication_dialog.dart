import '/core/theme/status_colors.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/domain/publications.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Publicação inteira, sempre como texto simples.
class PublicationDialog extends StatelessWidget {
  const PublicationDialog({
    super.key,
    required this.publication,
    required this.legalCase,
    required this.onOpenLink,
    required this.onCreateDeadline,
  });

  final Publication publication;
  final LegalCase? legalCase;
  final void Function(Uri link) onOpenLink;
  final VoidCallback onCreateDeadline;

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    final theme = style.theme;
    final date = publication.availableOn;
    final details = <(String, String)>[
      if (date != null) ('Disponibilizada em', formatDate(date)),
      ('Tribunal', publication.court),
      ('Órgão', publication.department),
      ('Processo', publication.processNumber),
      if (legalCase != null) ('Seu processo', legalCase!.title),
      ('Classe', publication.caseClass),
      ('Documento', publication.documentType),
      ('Partes', publication.parties.join('; ')),
      ('Advogados', publication.lawyers.join('; ')),
    ];
    return AlertDialog(
      backgroundColor: theme.secondaryBackground,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
      title: style.title(publication.kind),
      content: SizedBox(
        width: 720.0,
        child: SelectionArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (publication.isCancelled)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Text(
                      'Cancelada pelo tribunal',
                      style: TextStyle(color: StatusColors.of(context).overdue, fontWeight: FontWeight.bold),
                    ),
                  ),
                for (final (label, value) in details)
                  if (value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: value),
                        ]),
                        style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
                      ),
                    ),
                Wrap(
                  spacing: 4.0,
                  children: [
                    if (publication.link case final link?)
                      TextButton.icon(
                        icon: const Icon(Icons.open_in_new_rounded, size: 18.0),
                        label: const Text('Abrir no tribunal'),
                        onPressed: () => onOpenLink(link),
                      ),
                    if (publication.certificate case final certificate?)
                      TextButton.icon(
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18.0),
                        label: const Text('Certidão (PDF)'),
                        onPressed: () => onOpenLink(certificate),
                      ),
                  ],
                ),
                Divider(color: theme.alternate, height: 24.0),
                Text(
                  publication.text.isEmpty
                      ? 'O tribunal não enviou o texto. Abra o documento no site do tribunal.'
                      : publication.text,
                  style: TextStyle(color: theme.primaryText, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Fechar', style: TextStyle(color: theme.secondaryText)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: theme.primary),
          onPressed: onCreateDeadline,
          child: const Text('Criar prazo', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
