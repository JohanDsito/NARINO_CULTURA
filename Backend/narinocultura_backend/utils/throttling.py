from rest_framework.throttling import AnonRateThrottle, UserRateThrottle


class AuthAnonThrottle(AnonRateThrottle):
    """20 requests/minute for unauthenticated auth endpoints (login, register): una red compartida no bloquea al grupo."""
    scope = "auth_anon"


class PasswordResetThrottle(AnonRateThrottle):
    """3 requests/hour for password reset to prevent abuse."""
    scope = "password_reset"


class StrictUserThrottle(UserRateThrottle):
    """Tighter limit for sensitive authenticated actions."""
    scope = "user"


class PasswordResetConfirmThrottle(AnonRateThrottle):
    """10 intentos por minuto al confirmar el restablecimiento (no comparte cupo con login ni registro)."""
    scope = "password_reset_confirm"


class ResendVerificationThrottle(AnonRateThrottle):
    """3 reenvíos de verificación por hora y por IP."""
    scope = "resend_verification"


class AIBurstThrottle(UserRateThrottle):
    """Límite por minuto de los endpoints que llaman a la IA (por usuario o, si es anónimo, por IP).

    Protege la cuota gratuita de Gemini y Groq: sin él, una sola persona podría agotar la cuota
    del día y la IA quedaría respondiendo solo con reglas. Se suma a los límites globales por hora.
    """
    scope = "ai"


class AdminLoginThrottle(AnonRateThrottle):
    """20 intentos por minuto y por IP en el login del panel de Django (/admin/login/), como el login de la API."""

    scope = "admin_login"
    rate = "20/minute"


class PilotThrottle(AnonRateThrottle):
    """Prueba piloto guiada, por IP con o sin sesión: la app consulta la tarea cada pocos segundos y el grupo comparte la
    Wi-Fi. Frena probar códigos de ingreso al azar (6 caracteres de 31)."""

    scope = "pilot"

    def get_cache_key(self, request, view):
        return self.cache_format % {"scope": self.scope, "ident": self.get_ident(request)}
