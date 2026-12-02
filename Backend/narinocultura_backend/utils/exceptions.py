from rest_framework.exceptions import APIException


class BusinessLogicError(APIException):
    status_code = 400
    default_detail = "No fue posible procesar la solicitud."
    default_code = "business_logic_error"


class PaymentProviderError(APIException):
    status_code = 502
    default_detail = "Error al comunicarse con el proveedor de pagos."
    default_code = "payment_provider_error"

class PaymentInProgressError(APIException):
    """La obra tiene una compra con el pago en curso: no se puede eliminar todavía (la reserva vence sola)."""

    status_code = 409
    default_detail = (
        "Hay un pago en curso por una de las obras: no se puede eliminar todavía. "
        "Intenta de nuevo en unas horas, cuando el pago se confirme o venza el plazo para pagar."
    )
    default_code = "payment_in_progress"


class AuctionInProgressError(APIException):
    """La obra tiene una subasta viva (activa, o adjudicada sin pagar): no se puede eliminar todavía."""

    status_code = 409
    default_detail = (
        "La obra tiene una subasta activa o adjudicada sin pagar: ciérrala o espera a que se resuelva "
        "antes de eliminarla."
    )
    default_code = "auction_in_progress"


class LeadingBidError(AuctionInProgressError):
    """La cuenta tiene la puja más alta en una subasta activa: no se puede eliminar hasta que la subasta cierre."""

    default_detail = (
        "La cuenta tiene la puja más alta en una subasta activa: se podrá eliminar cuando la subasta cierre."
    )
    default_code = "leading_bid"


class PayoutStateError(APIException):
    """La liquidación ya no se puede marcar como pagada (ya lo está, o está anulada)."""

    status_code = 409
    default_detail = "La liquidación no se puede marcar como pagada."
    default_code = "payout_state"
