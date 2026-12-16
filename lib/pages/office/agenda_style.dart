import '/core/theme/status_colors.dart';
import '/features/office/domain/agenda.dart';
import 'package:flutter/material.dart';

/// Cor da situação do item, ou nulo quando ele não pede destaque.
Color? dueColor(BuildContext context, DueStatus status) {
  final colors = StatusColors.of(context);
  return switch (status) {
    DueStatus.overdue => colors.overdue,
    DueStatus.today => colors.today,
    DueStatus.soon => colors.soon,
    DueStatus.done => colors.done,
    _ => null,
  };
}

IconData agendaKindIcon(AgendaKind kind) => switch (kind) {
      AgendaKind.deadline => Icons.gavel_rounded,
      AgendaKind.appointment => Icons.event_rounded,
      AgendaKind.task => Icons.task_alt_rounded,
    };
