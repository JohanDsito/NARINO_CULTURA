"""Las respuestas del participante del piloto dentro de la plataforma (#515), en lugar del Google Form.

Las preguntas son las del formato del participante y del cuestionario que había en Google (`docs/piloto`), con la misma
redacción y en el mismo orden. El consentimiento va antes de la T1; lo demás, al terminar las tareas.

Datos personales (Ley 1581 de 2012): el nombre, el documento y la firma. Solo los ve un administrador
(`PilotAnswers.admin_view`), nunca van en la respuesta del participante ni en los logs, y `PilotPersonalData.erase` los
borra al terminar el estudio. Las cifras con el código (P01…) se quedan para el documento."""

from __future__ import annotations

import base64
import binascii
import io
import re
from decimal import Decimal, InvalidOperation

from django.db import transaction
from django.utils import timezone
from PIL import Image, UnidentifiedImageError

# Los 10 ítems del SUS (Brooke, 1996), con la redacción del formato del participante
ITEMS_SUS = (
    "Creo que me gustaría usar esta plataforma con frecuencia.",
    "Encontré la plataforma innecesariamente compleja.",
    "Pensé que la plataforma era fácil de usar.",
    "Creo que necesitaría el apoyo de una persona experta para poder usar esta plataforma.",
    "Encontré que las funciones de esta plataforma estaban bien integradas.",
    "Pensé que había demasiada inconsistencia en esta plataforma.",
    "Imagino que la mayoría de las personas aprenderían a usar esta plataforma muy rápidamente.",
    "Encontré la plataforma muy engorrosa de usar.",
    "Me sentí muy seguro(a) usando la plataforma.",
    "Necesité aprender muchas cosas antes de poder empezar a usar esta plataforma.",
)

# El consentimiento del formato del participante (resumen del Apéndice B), igual que en papel
CONSENTIMIENTO = (
    "Declaro que estudiantes de Ingeniería de Software de la Universidad Cooperativa de Colombia, campus Pasto, "
    "desarrollan el trabajo de grado «Nariño Cultura: plataforma integral para la gestión, difusión y "
    "comercialización del ecosistema artístico de Nariño». Entiendo que mi participación consiste en usar la "
    "aplicación mientras soy observado(a) y responder un cuestionario; que es voluntaria; que puedo retirarme en "
    "cualquier momento sin dar razones; que no se graba audio, video ni pantalla; que la plataforma registra, con "
    "mi código y la cuenta de prueba, el tiempo, las ayudas y los errores de cada tarea; y que la información se usa "
    "únicamente con fines académicos y se guarda con un código, no con mi nombre. Autorizo el tratamiento de mis "
    "datos personales conforme a la Ley 1581 de 2012 y sé que puedo conocerlos, rectificarlos, pedir su supresión o "
    "revocar esta autorización escribiendo a los estudiantes."
)

PREGUNTAS = {
    "consentimiento": "Consentimiento informado",
    "autorizo": "Leí el consentimiento y autorizo el tratamiento de mis datos personales",
    "nombre": "Nombre completo",
    "documento": "Número de documento",
    "nombreEnDocumento": "¿Autoriza que su nombre y cargo aparezcan en el documento?",
    "fotos": "Fotos de la sesión",
    "firma": "Firma",
    "sobreUsted": "Sobre usted",
    "municipio": "Municipio donde vive",
    "usoApps": "¿Cuánto usa aplicaciones en el celular?",
    "formaDeTrabajar": "Su forma de trabajar hoy",
    "ayudaMinutos": "En minutos, lo que tarda hoy sin la plataforma. Deje vacío lo que no hace.",
    "minObra": "Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar una obra?",
    "minEvento": "Hoy, sin la plataforma, ¿cuántos minutos tarda en publicar un evento?",
    "minMusico": "Hoy, sin la plataforma, ¿cuántos minutos tarda en encontrar un músico?",
    "minVenta": "Hoy, sin la plataforma, ¿cuántos minutos tarda en vender una obra y registrar el pago?",
    "sus": "Cuestionario SUS",
    "ayudaSus": "Pensando en su experiencia de hoy: 1 = totalmente en desacuerdo … 5 = totalmente de acuerdo.",
    "utilidad": "Utilidad de la plataforma",
    "util": "¿La plataforma le sería útil para su actividad?",
    "utilPorque": "¿Por qué le sería útil o no?",
    "usaria": "¿La usaría?",
    "usariaPorque": "¿Por qué la usaría o no?",
    "masUtil": "¿Qué fue lo más útil?",
    "masDificil": "¿Qué fue lo más difícil?",
    "comentarios": "Comentarios y sugerencias",
}

FOTOS = ("Autorizo fotos sin mi cara", "Autorizo fotos con mi cara", "No autorizo fotos")
USO_APPS = ("Poco", "Medio", "Mucho")
SI_TAL_VEZ_NO = ("Sí", "Tal vez", "No")

_TODOS = ("Creador", "Comprador", "Gestor", "Más de uno")
# «Su forma de trabajar hoy»: solo las actividades de su perfil (campo del modelo, clave de la pregunta, perfiles)
COMPARATIVA = (
    ("minutes_artwork", "minObra", ("Creador", "Más de uno")),
    ("minutes_event", "minEvento", ("Creador", "Gestor", "Más de uno")),
    ("minutes_musician", "minMusico", _TODOS),
    ("minutes_sale", "minVenta", ("Creador", "Más de uno")),
)

# La firma: un PNG dibujado en la pantalla, no una foto
FIRMA_MAX_BYTES = 300_000
FIRMA_MAX_LADO = 2000


class PilotAnswerError(ValueError):
    """Respuestas que no se pueden guardar; `errors` va por campo, como un 400 de la API."""

    def __init__(self, errors: dict):
        super().__init__(errors)
        self.errors = errors


def sus_score(items) -> float | None:
    """Puntaje SUS: ((suma de impares − 5) + (25 − suma de pares)) × 2,5. `None` si falta algún ítem."""
    if not isinstance(items, list) or len(items) != 10 or any(i not in (1, 2, 3, 4, 5) for i in items):
        return None
    impares = sum(r - 1 for r in items[0::2])
    pares = sum(5 - r for r in items[1::2])
    return (impares + pares) * 2.5


def sus_interpretation(score) -> str:
    """Interpretación de Bangor, como en la hoja Calculo de Resultados_piloto.xlsx."""
    if score is None:
        return ""
    if score < 50:
        return "No aceptable"
    if score < 70:
        return "Marginal"
    return "Aceptable"


def _texto(datos, clave, maximo, errores, *, requerido=False, mensaje="Responda esta pregunta."):
    valor = str(datos.get(clave) or "").strip()
    if requerido and not valor:
        errores[clave] = mensaje
    elif len(valor) > maximo:
        errores[clave] = f"Use máximo {maximo} caracteres."
    return valor[:maximo]


def _opcion(datos, clave, opciones, errores):
    valor = datos.get(clave)
    if valor not in opciones:
        errores[clave] = "Elija una opción."
        return ""
    return valor


def _firma_png(data_url, errores) -> bytes | None:
    """La firma llega como `data:image/png;base64,…`: debe ser un PNG de verdad, liviano y de un tamaño razonable."""
    texto = str(data_url or "")
    prefijo = "data:image/png;base64,"
    if not texto.startswith(prefijo):
        errores["firma"] = "Firme en el recuadro."
        return None
    try:
        crudo = base64.b64decode(texto[len(prefijo):], validate=True)
    except (binascii.Error, ValueError):
        errores["firma"] = "La firma no se pudo leer. Bórrela y firme otra vez."
        return None
    if len(crudo) > FIRMA_MAX_BYTES:
        errores["firma"] = "La firma no se pudo leer. Bórrela y firme otra vez."
        return None
    try:
        with Image.open(io.BytesIO(crudo)) as imagen:
            imagen.verify()
            formato, (ancho, alto) = imagen.format, imagen.size
    except (UnidentifiedImageError, OSError, SyntaxError):
        errores["firma"] = "La firma no se pudo leer. Bórrela y firme otra vez."
        return None
    if formato != "PNG" or not (0 < ancho <= FIRMA_MAX_LADO and 0 < alto <= FIRMA_MAX_LADO):
        errores["firma"] = "La firma no se pudo leer. Bórrela y firme otra vez."
        return None
    return crudo


def _minutos(datos, clave, errores):
    valor = datos.get(clave)
    if valor in (None, ""):
        return None
    try:
        numero = Decimal(str(valor).replace(",", "."))
    except InvalidOperation:
        numero = None
    if numero is None or not numero.is_finite() or numero < 0 or numero > 99999:
        errores[clave] = "Escriba solo el número de minutos."
        return None
    return numero.quantize(Decimal("0.1"))


def comparison_for(profile: str) -> list[str]:
    """Las preguntas de «Su forma de trabajar hoy» que le tocan a ese perfil, en orden."""
    return [clave for _, clave, perfiles in COMPARATIVA if profile in perfiles]


class PilotAnswers:
    @staticmethod
    def of(session):
        from apps.pilot.models import PilotResponse

        return PilotResponse.objects.filter(session=session).first()

    @staticmethod
    def questionnaire() -> dict:
        """Lo que muestran la web y la app: los textos salen de aquí, así son los mismos en los dos clientes."""
        return {
            "consent_text": CONSENTIMIENTO,
            "questions": PREGUNTAS,
            "sus_items": list(ITEMS_SUS),
            "photos": list(FOTOS),
            "app_usage": list(USO_APPS),
            "yes_maybe_no": list(SI_TAL_VEZ_NO),
            "comparison": {perfil: comparison_for(perfil) for perfil in _TODOS},
        }

    @staticmethod
    @transaction.atomic
    def consent(session, datos: dict) -> None:
        """El consentimiento, antes de la T1: autorización, nombre, documento, nombre en el documento, fotos y firma."""
        from apps.pilot.models import PilotResponse

        errores: dict = {}
        if datos.get("autorizo") is not True:
            errores["autorizo"] = "Para participar, marque que leyó el consentimiento y autoriza el tratamiento de sus datos."
        nombre = _texto(datos, "nombre", 150, errores, requerido=True, mensaje="Escriba su nombre completo.")
        documento = str(datos.get("documento") or "").strip()
        if not re.fullmatch(r"[0-9A-Za-z-]{5,20}", documento):
            errores["documento"] = "Escriba el número de documento sin espacios ni puntos (5 a 20 caracteres)."
        en_documento = datos.get("nombreEnDocumento")
        if en_documento not in (True, False):
            errores["nombreEnDocumento"] = "Elija una opción."
        fotos = _opcion(datos, "fotos", FOTOS, errores)
        firma = _firma_png(datos.get("firma"), errores)
        if errores:
            raise PilotAnswerError(errores)
        respuesta, _ = PilotResponse.objects.select_for_update().get_or_create(session=session)
        if respuesta.consented_at is not None:
            from services.pilot_guide_service import PilotStateError

            raise PilotStateError("El consentimiento ya está firmado.")
        respuesta.consented_at = timezone.now()
        respuesta.full_name = nombre
        respuesta.document = documento
        respuesta.name_in_document = en_documento
        respuesta.photos = fotos
        respuesta.signature = firma
        respuesta.save()

    @staticmethod
    @transaction.atomic
    def answer(session, datos: dict) -> None:
        """El resto del cuestionario, al terminar las tareas. Se responde una sola vez."""
        from apps.pilot.models import PilotResponse
        from services.pilot_guide_service import PilotStateError

        respuesta = PilotResponse.objects.select_for_update().filter(session=session).first()
        if respuesta is None or respuesta.consented_at is None:
            raise PilotStateError("Primero lea y firme el consentimiento informado.")
        if session.finished_at is None:
            raise PilotStateError("El cuestionario se responde al terminar las tareas.")
        if respuesta.answered_at is not None:
            raise PilotStateError("Sus respuestas ya están guardadas. ¡Gracias!")

        errores: dict = {}
        municipio = _texto(datos, "municipio", 80, errores, requerido=True)
        uso = _opcion(datos, "usoApps", USO_APPS, errores)
        de_su_perfil = comparison_for(session.profile)
        minutos = {
            campo: _minutos(datos, clave, errores) if clave in de_su_perfil else None for campo, clave, _ in COMPARATIVA
        }
        sus = datos.get("sus")
        if sus_score(sus) is None:
            errores["sus"] = "Responda las 10 afirmaciones con un número del 1 al 5."
        util = _opcion(datos, "util", SI_TAL_VEZ_NO, errores)
        usaria = _opcion(datos, "usaria", SI_TAL_VEZ_NO, errores)
        textos = {
            campo: _texto(datos, clave, 2000, errores)
            for campo, clave in (
                ("useful_why", "utilPorque"),
                ("would_use_why", "usariaPorque"),
                ("most_useful", "masUtil"),
                ("hardest", "masDificil"),
                ("comments", "comentarios"),
            )
        }
        if errores:
            raise PilotAnswerError(errores)
        respuesta.municipality = municipio
        respuesta.app_usage = uso
        for campo, valor in (minutos | textos).items():
            setattr(respuesta, campo, valor)
        respuesta.sus = sus
        respuesta.useful = util
        respuesta.would_use = usaria
        respuesta.answered_at = timezone.now()
        respuesta.save()

    @staticmethod
    def admin_view(respuesta) -> dict | None:
        """Lo que ve la consola: las respuestas y, mientras no se borren, el nombre y el documento (nunca la firma)."""
        if respuesta is None:
            return None
        score = sus_score(respuesta.sus)

        def numero(valor):
            return float(valor) if valor is not None else None

        return {
            "consented_at": respuesta.consented_at.isoformat() if respuesta.consented_at else None,
            "full_name": respuesta.full_name,
            "document": respuesta.document,
            "has_signature": bool(respuesta.signature),
            "personal_data_erased": respuesta.personal_data_erased_at is not None,
            "name_in_document": respuesta.name_in_document,
            "photos": respuesta.photos,
            "answered_at": respuesta.answered_at.isoformat() if respuesta.answered_at else None,
            "municipality": respuesta.municipality,
            "app_usage": respuesta.app_usage,
            "minutes": {clave: numero(getattr(respuesta, campo)) for campo, clave, _ in COMPARATIVA},
            "sus": respuesta.sus,
            "sus_score": score,
            "sus_interpretation": sus_interpretation(score),
            "useful": respuesta.useful,
            "useful_why": respuesta.useful_why,
            "would_use": respuesta.would_use,
            "would_use_why": respuesta.would_use_why,
            "most_useful": respuesta.most_useful,
            "hardest": respuesta.hardest,
            "comments": respuesta.comments,
        }


class PilotPersonalData:
    @staticmethod
    @transaction.atomic
    def erase() -> int:
        """Al terminar el estudio: borra el nombre, el documento y la firma de todas las respuestas. Devuelve cuántas."""
        from apps.pilot.models import PilotResponse

        pendientes = PilotResponse.objects.filter(personal_data_erased_at__isnull=True, consented_at__isnull=False)
        return pendientes.update(full_name="", document="", signature=None, personal_data_erased_at=timezone.now())


# Los datos de pago de la T9: ficticios, nunca los reales del participante (son datos financieros)
DATOS_PAGO_PRUEBA = {
    "holder_name": "Participante de prueba",
    "document_type": "CC",
    "document_number": "1000000001",
    "method": "BANCO",
    "bank_name": "Banco de prueba",
    "account_type": "AHORROS",
    "account_number": "000111222333",
}


class PilotTestPayout:
    @staticmethod
    def data() -> dict:
        return dict(DATOS_PAGO_PRUEBA)

    @staticmethod
    @transaction.atomic
    def erase() -> int:
        """«Borrar datos de pago de prueba»: los de las cuentas de los participantes del piloto. Devuelve cuántos."""
        from apps.artists.models import PayoutAccount
        from apps.pilot.models import PilotSession

        participantes = PilotSession.objects.exclude(participant=None).values("participant_id")
        borrados, _ = PayoutAccount.objects.filter(artist__user_id__in=participantes).delete()
        return borrados
