import 'package:supabase_flutter/supabase_flutter.dart';

class UserAreas {
  const UserAreas({this.selected = const {}, this.withContent = const {}});

  /// Áreas que o advogado deixou marcadas.
  final Set<String> selected;

  /// Áreas em que ele já tem alguma peça, mesmo que não estejam marcadas.
  final Set<String> withContent;
}

abstract class AreasRepository {
  Future<UserAreas> load({required String userId});

  Future<void> save({required String userId, required Set<String> areas});
}

class SupabaseAreasRepository implements AreasRepository {
  SupabaseAreasRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<UserAreas> load({required String userId}) async {
    final row = await _client.from('user_areas').select('areas').eq('user_id', userId).maybeSingle();
    final pecas = await _client.from('pecas').select('area_name').eq('user_id', userId);
    return UserAreas(
      selected: {for (final area in (row?['areas'] as List? ?? const [])) area.toString()},
      withContent: {for (final peca in pecas) peca['area_name'].toString()},
    );
  }

  @override
  Future<void> save({required String userId, required Set<String> areas}) => _client
      .from('user_areas')
      .upsert({'user_id': userId, 'areas': areas.toList()}, onConflict: 'user_id');
}
