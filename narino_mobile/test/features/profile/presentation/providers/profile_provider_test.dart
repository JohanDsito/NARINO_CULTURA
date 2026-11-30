import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

class _MockRepo extends Mock implements ProfileRepository {}

ProfileModel _perfil([String id = 'ana']) => ProfileModel.fromJson(
    {'slug': id, 'artistic_name': 'Artista $id', 'user_id': 'u-$id'});

void main() {
  late _MockRepo repo;
  late ProviderContainer container;

  setUpAll(() {
    ApiClient.instance.init();
    registerFallbackValue(File('x'));
  });

  setUp(() {
    repo = _MockRepo();
    container = ProviderContainer(
      overrides: [profileRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.listen(profileProvider, (_, __) {});
  });

  ProfileNotifier notifier() => container.read(profileProvider.notifier);
  ProfileState state() => container.read(profileProvider);

  test('el repositorio por defecto es un ProfileRepository real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(profileRepositoryProvider), isA<ProfileRepository>());
  });

  test('los alias apuntan a los mismos proveedores', () {
    expect(identical(myProfileProvider, profileProvider), isTrue);
    expect(identical(artistProfileProvider, publicProfileProvider), isTrue);
    expect(identical(followingProvider, myFollowingProvider), isTrue);
  });

  group('proveedores de lectura', () {
    test('publicProfileProvider pide el perfil por id', () async {
      when(() => repo.getProfileById('ana')).thenAnswer((_) async => _perfil());

      final p = await container.read(publicProfileProvider('ana').future);

      expect(p.nombreArtistico, 'Artista ana');
    });

    test('myFollowingProvider devuelve los seguidos', () async {
      when(() => repo.getMyFollowing())
          .thenAnswer((_) async => [_perfil('a'), _perfil('b')]);

      final lista = await container.read(myFollowingProvider.future);

      expect(lista.map((e) => e.id), ['a', 'b']);
    });
  });

  group('loadMyProfile', () {
    test('guarda el perfil y queda en success', () async {
      when(() => repo.getMyProfile()).thenAnswer((_) async => _perfil());

      final f = notifier().loadMyProfile();
      expect(state().isLoading, isTrue);
      await f;

      expect(state().status, ProfileStatus.success);
      expect(state().profile!.id, 'ana');
    });

    test('un fallo deja el estado en error con el mensaje', () async {
      when(() => repo.getMyProfile()).thenThrow('Sin red');

      await notifier().loadMyProfile();

      expect(state().status, ProfileStatus.error);
      expect(state().errorMessage, 'Sin red');
    });
  });

  group('updateMyProfile / updateProfile', () {
    void stubUpdate(ProfileModel Function() result) {
      when(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            redesSociales: any(named: 'redesSociales'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            correoContacto: any(named: 'correoContacto'),
            telefonoContacto: any(named: 'telefonoContacto'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
          )).thenAnswer((_) async => result());
    }

    test('guarda el perfil devuelto sin cambiar la versión de foto', () async {
      stubUpdate(() => _perfil('nuevo'));

      final r = await notifier().updateMyProfile(
        nombreArtistico: 'N',
        disciplina: 'D',
        biografia: 'B',
        redesSociales: {'instagram': 'ig'},
        artistId: 'ana',
        ciudad: 'Pasto',
      );

      expect(r!.id, 'nuevo');
      expect(state().profile!.id, 'nuevo');
      expect(state().isSaving, isFalse);
      expect(state().photoVersion, 0);
      verify(() => repo.updateMyProfile(
            nombreArtistico: 'N',
            disciplina: 'D',
            biografia: 'B',
            foto: null,
            redesSociales: {'instagram': 'ig'},
            artistId: 'ana',
            ciudad: 'Pasto',
            tipoPerfil: any(named: 'tipoPerfil'),
            correoContacto: any(named: 'correoContacto'),
            telefonoContacto: any(named: 'telefonoContacto'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
          )).called(1);
    });

    test('con foto nueva incrementa photoVersion', () async {
      stubUpdate(_perfil);

      await notifier().updateMyProfile(foto: File('f.png'));
      await notifier().updateMyProfile(foto: File('g.png'));

      expect(state().photoVersion, 2);
    });

    test('un fallo devuelve null y deja el mensaje', () async {
      when(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            redesSociales: any(named: 'redesSociales'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            correoContacto: any(named: 'correoContacto'),
            telefonoContacto: any(named: 'telefonoContacto'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
          )).thenThrow('Falló');

      final r = await notifier().updateMyProfile(nombreArtistico: 'X');

      expect(r, isNull);
      expect(state().isSaving, isFalse);
      expect(state().errorMessage, 'Falló');
    });

    test('updateProfile devuelve true si guardó y false si falló', () async {
      stubUpdate(_perfil);
      expect(
          await notifier()
              .updateProfile(nombreArtistico: 'N', disciplina: 'D'),
          isTrue);

      when(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            redesSociales: any(named: 'redesSociales'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            correoContacto: any(named: 'correoContacto'),
            telefonoContacto: any(named: 'telefonoContacto'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
          )).thenThrow('Falló');
      expect(
          await notifier()
              .updateProfile(nombreArtistico: 'N', disciplina: 'D'),
          isFalse);
    });
  });

  group('seguir', () {
    test('followArtist devuelve el perfil actualizado', () async {
      when(() => repo.followArtist('ana'))
          .thenAnswer((_) async => _perfil());

      final r = await notifier().followArtist('ana');

      expect(r!.id, 'ana');
      expect(state().isSaving, isFalse);
    });

    test('followArtist con fallo devuelve null', () async {
      when(() => repo.followArtist(any())).thenThrow('Falló');

      expect(await notifier().followArtist('ana'), isNull);
      expect(state().errorMessage, 'Falló');
      expect(state().isSaving, isFalse);
    });

    test('unfollowArtist devuelve el perfil actualizado', () async {
      when(() => repo.unfollowArtist('ana'))
          .thenAnswer((_) async => _perfil());

      expect((await notifier().unfollowArtist('ana'))!.id, 'ana');
    });

    test('unfollowArtist con fallo devuelve null', () async {
      when(() => repo.unfollowArtist(any())).thenThrow('Falló');

      expect(await notifier().unfollowArtist('ana'), isNull);
      expect(state().errorMessage, 'Falló');
    });
  });

  test('reset borra el perfil cacheado', () async {
    when(() => repo.getMyProfile()).thenAnswer((_) async => _perfil());
    await notifier().loadMyProfile();

    notifier().reset();

    expect(state().profile, isNull);
    expect(state().status, ProfileStatus.initial);
  });
}
