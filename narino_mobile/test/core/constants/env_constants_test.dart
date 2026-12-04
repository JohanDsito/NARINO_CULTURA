import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/constants/env_constants.dart';

void main() {
  test('sin --dart-define apunta a producción y deriva el WebSocket de subastas', () {
    expect(EnvConstants.apiBaseUrl, 'https://narinocultura-production.up.railway.app');
    expect(EnvConstants.auctionWsBaseUrl, 'wss://narinocultura-production.up.railway.app/ws/auctions/');
  });

  test('el origen del backend quita la barra final y /api/v1', () {
    expect(EnvConstants.originDe('https://api.ejemplo.co'), 'https://api.ejemplo.co');
    expect(EnvConstants.originDe('https://api.ejemplo.co/'), 'https://api.ejemplo.co');
    expect(EnvConstants.originDe('https://api.ejemplo.co/api/v1'), 'https://api.ejemplo.co');
    expect(EnvConstants.originDe('http://10.0.2.2:8000/api/v1/'), 'http://10.0.2.2:8000');
    expect(EnvConstants.backendOrigin, 'https://narinocultura-production.up.railway.app');
  });

  test('la URL pública para compartir una obra sale del origen del backend', () {
    expect(ApiConstants.compartirObra('42'),
        'https://narinocultura-production.up.railway.app/compartir/obras/42/');
  });
}
