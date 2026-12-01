"""MO-CONN-02: proxy TCP que simula una red 2G (GPRS) entre el teléfono y el backend local: ~50 kbps por sentido y
~500 ms de latencia por ráfaga. Uso: python3 proxy_lento.py <puerto_escucha> <puerto_backend>"""
import asyncio, sys

ESCUCHA, DESTINO = int(sys.argv[1]), int(sys.argv[2])
BYTES_POR_SEGUNDO = 50_000 // 8      # 50 kbps
LATENCIA = 0.5                       # segundos por ráfaga
TROZO = 512

async def bombear(lector, escritor):
    bucle = asyncio.get_running_loop()
    ultimo = 0.0
    try:
        while True:
            datos = await lector.read(TROZO)
            if not datos:
                break
            # La latencia se paga al empezar cada ráfaga (una petición o una respuesta), no por cada trozo
            if bucle.time() - ultimo > 0.2:
                await asyncio.sleep(LATENCIA)
            await asyncio.sleep(len(datos) / BYTES_POR_SEGUNDO)
            ultimo = bucle.time()
            escritor.write(datos)
            await escritor.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        escritor.close()

async def atender(cliente_r, cliente_w):
    try:
        srv_r, srv_w = await asyncio.open_connection('127.0.0.1', DESTINO)
    except OSError:
        cliente_w.close(); return
    await asyncio.gather(bombear(cliente_r, srv_w), bombear(srv_r, cliente_w))

async def main():
    servidor = await asyncio.start_server(atender, '127.0.0.1', ESCUCHA)
    async with servidor:
        await servidor.serve_forever()

asyncio.run(main())
