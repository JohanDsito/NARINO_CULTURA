from celery import shared_task


@shared_task(ignore_result=True)
def send_shipment_reminders():
    """V-0037: recuerda al artista el plazo de despacho, avisa de los envíos atrasados, de los pedidos sin recoger y de
    los retractos sin devolución."""
    from services import reclamo_service, shipment_service

    return {
        "recordatorios": shipment_service.recordar_despachos(),
        "atrasados": shipment_service.avisar_atrasados(),
        "sin_recoger": shipment_service.avisar_sin_recoger(),
        "retractos": reclamo_service.avisar_retractos_sin_devolucion(),
    }


@shared_task(ignore_result=True)
def close_shipments_and_release_payouts():
    """V-0037: da por entregados los envíos sin confirmar a los 7 días y libera los pagos que cumplieron su plazo."""
    from services import shipment_service

    return {
        "entregados": shipment_service.confirmar_entregas_vencidas(),
        "liberados": shipment_service.liberar_pagos(),
    }
