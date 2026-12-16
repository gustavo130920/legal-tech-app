import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/app_state.dart';
import 'package:legal_flow/features/library/data/areas_repository.dart';
import 'package:legal_flow/features/library/domain/legal_areas.dart';
import 'package:legal_flow/features/library/ui/areas_view_model.dart';

class FakeAreasRepository implements AreasRepository {
  UserAreas data = const UserAreas();
  Set<String>? saved;
  Object? saveError;
  void Function()? onLoad;

  @override
  Future<UserAreas> load({required String userId}) async {
    onLoad?.call();
    return data;
  }

  @override
  Future<void> save({required String userId, required Set<String> areas}) async {
    if (saveError != null) throw saveError!;
    saved = areas;
  }
}

void main() {
  setUp(clearSessionMemory);
  tearDown(clearSessionMemory);

  group('validateNewArea', () {
    test('aceita uma área nova', () {
      expect(validateNewArea('Direito Ambiental', builtInAreas), isNull);
    });

    test('recusa vazio, só "Direito" e nome comprido demais', () {
      expect(validateNewArea('   ', builtInAreas), isNotNull);
      expect(validateNewArea('Direito', builtInAreas), isNotNull);
      expect(validateNewArea('a' * (maxAreaNameLength + 1), builtInAreas), isNotNull);
    });

    test('reconhece a mesma área escrita de outro jeito', () {
      for (final name in ['civil', 'Direito Civil', 'DIREITO  CIVIL', 'previdenciario']) {
        expect(validateNewArea(name, builtInAreas), contains('já está na lista'), reason: name);
      }
      expect(validateNewArea('consumidor', ['Direito do Consumidor']), contains('já está na lista'));
    });
  });

  test('o nome da área criada aparece como foi digitado', () {
    expect(areaLabel('Civil'), 'Direito Civil');
    expect(areaLabel('Contratos'), 'Contratos');
    expect(areaLabel('Direito do Consumidor'), 'Direito do Consumidor');
  });

  group('AreasViewModel', () {
    late FakeAreasRepository repository;
    String? user;
    late AreasViewModel vm;

    setUp(() {
      repository = FakeAreasRepository();
      user = 'user-1';
      vm = AreasViewModel(repository: repository, currentUserId: () => user);
    });

    test('área criada entra marcada, é salva e fica pronta para as outras telas', () async {
      await vm.load();
      vm.toggle('Civil');
      expect(vm.addCustom('  Direito   Ambiental '), isNull);
      expect(vm.options.last, 'Direito Ambiental');
      expect(globalAreaDatabase.containsKey('Direito Ambiental'), isFalse, reason: 'ainda não salvou');

      await vm.save();

      expect(repository.saved, {'Civil', 'Direito Ambiental'});
      expect(globalSavedAreas, {'Civil', 'Direito Ambiental'});
      expect(globalAreaDatabase['Direito Ambiental']['title'], 'Direito Ambiental');
    });

    test('não repete área que já existe', () async {
      await vm.load();
      expect(vm.addCustom('Direito Penal'), isNotNull);
      expect(vm.selected, isEmpty);
    });

    test('área desmarcada que ainda tem peças continua na lista', () async {
      repository.data = const UserAreas(selected: {'Civil'}, withContent: {'Civil', 'Digital'});
      await vm.load();
      expect(vm.options, contains('Digital'));
      expect(vm.saved, {'Civil'});
    });

    test('se a gravação falhar, as áreas salvas não mudam', () async {
      repository
        ..data = const UserAreas(selected: {'Civil'})
        ..saveError = Exception('sem rede');
      await vm.load();
      vm.addCustom('Digital');
      await expectLater(vm.save(), throwsException);
      expect(vm.saved, {'Civil'});
      expect(globalSavedAreas, {'Civil'});
      expect(vm.isSaving, isFalse);
    });

    test('resposta de outra conta é descartada', () async {
      repository
        ..data = const UserAreas(selected: {'Digital'})
        ..onLoad = () => user = 'user-2';
      expect(await vm.load(), isFalse);
      expect(globalSavedAreas, isEmpty);
    });
  });

  test('sair da conta apaga as áreas criadas da memória', () {
    rememberAreas({'Civil', 'Digital'});
    clearSessionMemory();
    expect(globalAreaDatabase.keys.toSet(), builtInAreas.toSet());
    expect(globalSavedAreas, isEmpty);
  });

  test('recarregar a página recupera as áreas salvas', () async {
    final repository = FakeAreasRepository()..data = const UserAreas(selected: {'Digital'});
    await restoreSavedAreas(repository: repository, currentUserId: () => 'user-1');
    expect(globalSavedAreas, {'Digital'});
    expect(globalAreaDatabase.containsKey('Digital'), isTrue);
  });
}
