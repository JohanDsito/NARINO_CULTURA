import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/profile_model.dart';
import 'profile_service.dart';

/// Repositorio de perfil: lectura y edición del perfil y seguimientos.
class ProfileRepository {
  ProfileRepository({ProfileService? service})
      : _service = service ?? ProfileService();

  final ProfileService _service;

  Future<ProfileModel?> getMyProfile() async {
    try {
      final data = await _service.getMyProfile();
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _parseDioError(e);
    }
  }

  Future<ProfileModel> updateMyProfile({
    String? nombreArtistico,
    String? disciplina,
    String? biografia,
    File? foto,
    Map<String, String>? redesSociales,
    String? artistId,
    String? ciudad,
    String? tipoPerfil,
    String? correoContacto,
    String? telefonoContacto,
    List<String>? servicios,
    List<ColaboradorTaller>? colaboradores,
    Map<String, dynamic>? cambiosCuenta,
  }) async {
    try {
      final data = await _service.updateMyProfile(
        nombreArtistico: nombreArtistico,
        disciplina: disciplina,
        biografia: biografia,
        foto: foto,
        redesSociales: redesSociales,
        artistId: artistId,
        ciudad: ciudad,
        tipoPerfil: tipoPerfil,
        correoContacto: correoContacto,
        telefonoContacto: telefonoContacto,
        servicios: servicios,
        colaboradores: colaboradores,
        cambiosCuenta: cambiosCuenta,
      );
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<ProfileModel> getProfileById(String id) async {
    try {
      final data = await _service.getProfileById(id);
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<ProfileModel> followArtist(String profileId) async {
    try {
      final data = await _service.followArtist(profileId);
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<ProfileModel> unfollowArtist(String profileId) async {
    try {
      final data = await _service.unfollowArtist(profileId);
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<List<ProfileModel>> getMyFollowing() async {
    try {
      final data = await _service.getMyFollowing();
      return data
          .whereType<Map>()
          .map((e) =>
              ProfileModel.fromJson(e.map((k, v) => MapEntry(k.toString(), v))))
          .toList();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  String _parseDioError(DioException e) =>
      ApiError.message(e);
}
