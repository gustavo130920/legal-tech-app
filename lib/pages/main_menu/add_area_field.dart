import '/features/library/domain/legal_areas.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Campo para incluir uma área que não está na lista pronta.
class AddAreaField extends StatefulWidget {
  const AddAreaField({super.key, required this.onAdd});

  /// Retorna a mensagem de erro do nome, ou nulo se a área entrou na lista.
  final String? Function(String name) onAdd;

  @override
  State<AddAreaField> createState() => _AddAreaFieldState();
}

class _AddAreaFieldState extends State<AddAreaField> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.onAdd(_controller.text);
    setState(() => _error = error);
    if (error == null) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderSide: BorderSide(color: color),
          borderRadius: BorderRadius.circular(8.0),
        );
    return TextField(
      controller: _controller,
      maxLength: maxAreaNameLength,
      style: TextStyle(color: theme.primaryText),
      onSubmitted: (_) => _submit(),
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      decoration: InputDecoration(
        labelText: 'Adicionar outra área',
        hintText: 'Ex: Direito do Consumidor',
        helperText: 'Ela entra na lista já marcada. Depois clique em "Salvar Configuração".',
        helperMaxLines: 2,
        counterText: '',
        errorText: _error,
        labelStyle: TextStyle(color: theme.secondaryText),
        hintStyle: TextStyle(color: theme.secondaryText),
        helperStyle: TextStyle(color: theme.secondaryText),
        filled: true,
        fillColor: theme.primaryBackground,
        enabledBorder: border(theme.alternate),
        focusedBorder: border(theme.primary),
        errorBorder: border(theme.error),
        focusedErrorBorder: border(theme.error),
        suffixIcon: IconButton(
          tooltip: 'Adicionar área',
          icon: Icon(Icons.add_circle_rounded, color: theme.primary),
          onPressed: _submit,
        ),
      ),
    );
  }
}
