import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/features/office/domain/office_formats.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Peças visuais comuns aos formulários de clientes e processos.
class OfficeFormStyle {
  OfficeFormStyle(this.context);

  final BuildContext context;

  FlutterFlowTheme get theme => FlutterFlowTheme.of(context);

  InputDecoration decoration({
    required String label,
    String? hint,
    String? helper,
    String? error,
    Widget? suffix,
  }) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        errorText: error,
        suffixIcon: suffix,
        alignLabelWithHint: true,
        labelStyle: TextStyle(color: theme.secondaryText),
        hintStyle: TextStyle(color: theme.secondaryText),
        helperStyle: TextStyle(color: theme.secondaryText),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: theme.alternate, width: 1.0),
          borderRadius: BorderRadius.circular(8.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: theme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(8.0),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
          borderRadius: BorderRadius.circular(8.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
          borderRadius: BorderRadius.circular(8.0),
        ),
        filled: true,
        fillColor: theme.primaryBackground,
      );

  TextStyle get fieldStyle => theme.bodyMedium.override(
        font: GoogleFonts.inter(),
        color: theme.primaryText,
      );

  Widget title(String text) => Text(
        text,
        style: theme.titleMedium.override(
          font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
          color: theme.primaryText,
        ),
      );

  Widget section(String text) => Padding(
        padding: const EdgeInsets.only(top: 8.0),
        child: Text(
          text,
          style: theme.labelMedium.override(
            font: GoogleFonts.inter(fontWeight: FontWeight.w600),
            color: theme.secondaryText,
          ),
        ),
      );

  /// Campo de data em dd/mm/aaaa com botão de calendário.
  Widget dateField({
    required TextEditingController controller,
    required String label,
    String? error,
    String? helper,
  }) =>
      TextField(
        controller: controller,
        keyboardType: TextInputType.datetime,
        style: fieldStyle,
        decoration: decoration(
          label: label,
          hint: 'dd/mm/aaaa',
          helper: helper,
          error: error,
          suffix: IconButton(
            tooltip: 'Escolher no calendário',
            icon: Icon(Icons.calendar_month_rounded, color: theme.secondaryText),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: parseDate(controller.text) ?? DateTime.now(),
                firstDate: DateTime(1950),
                lastDate: DateTime(2100),
                locale: const Locale('pt', 'BR'),
              );
              if (picked != null) controller.text = formatDate(picked);
            },
          ),
        ),
      );
}

/// Campos lado a lado em telas largas e um embaixo do outro no celular.
class ResponsivePair extends StatelessWidget {
  const ResponsivePair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 480) {
        return Column(children: [first, second].divide(const SizedBox(height: 12.0)));
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: first), const SizedBox(width: 12.0), Expanded(child: second)],
      );
    });
  }
}
