"""Lo que la plataforma entrega del piloto (#515), en lugar del Apps Script de Google.

- El QR y el enlace `/piloto/<token>` con que entra el participante.
- El PDF de cada participante: el mismo contenido del `Formato_participante.docx`, con la firma que se dibujó en la
  pantalla, así que ya no se firma después.
- El `.xlsx` de resultados: la plantilla `Resultados_piloto.xlsx` llena con las sesiones. Sus hojas «Calculo» y
  «Resumen» calculan el SUS, las tareas sin ayuda, la utilidad y las metas con sus propias fórmulas. T8 y T9 van en su
  hoja, «Datos de la cuenta», para no cambiar la definición de las cifras de T1 a T7.

El `.xlsx` lleva solo el código (P01…), nunca el nombre ni el documento. El PDF sí, porque es el formato firmado de esa
persona, y solo lo descarga un administrador."""

from __future__ import annotations

import io
from pathlib import Path

import segno
from django.conf import settings
from django.utils import timezone
from fpdf import FPDF
from openpyxl import load_workbook
from openpyxl.styles import Font

from services.pilot_guide_service import BLOQUE_CUENTA, DEF, TAREAS, PilotGuide
from services.pilot_response_service import (
    COMPARATIVA,
    CONSENTIMIENTO,
    ITEMS_SUS,
    PREGUNTAS,
    sus_interpretation,
    sus_score,
)

PLANTILLA = Path(__file__).resolve().parent.parent / "apps" / "pilot" / "plantillas" / "Resultados_piloto.xlsx"
# En la plantilla, P01 va en la fila 7 de «Registro» y en la 5 de «Cliente y comparativa»
FILA_REGISTRO = 6
FILA_COMPARATIVA = 4
TAREAS_REGISTRO = ("T1", "T2", "T3", "T4", "T5", "T6", "T7")
TAREAS_CUENTA = tuple(d.id for d in TAREAS if d.bloque == BLOQUE_CUENTA)

# Las fuentes del PDF son las estándar (latin-1): lo que no cabe en ellas se escribe con su equivalente
_EQUIVALENTES = str.maketrans({"…": "...", "—": "-", "–": "-", "•": "-", "“": '"', "”": '"', "‘": "'", "’": "'", "−": "-"})


def link_url(session) -> str:
    return f"{settings.FRONTEND_URL.rstrip('/')}/piloto/{session.link_token}"


def qr_svg(session) -> str:
    """El QR del enlace, como SVG listo para mostrar en la consola."""
    return segno.make(link_url(session), error="m").svg_inline(scale=6, border=2, dark="#1f2937")


def _latin(texto) -> str:
    return str(texto if texto is not None else "").translate(_EQUIVALENTES).encode("latin-1", "replace").decode("latin-1")


def _hora(momento) -> str:
    return timezone.localtime(momento).strftime("%Y-%m-%d %H:%M") if momento else ""


def _numero(valor) -> str:
    if valor is None:
        return ""
    return f"{valor:g}" if isinstance(valor, float) else str(valor)


class _Formato(FPDF):
    def __init__(self, codigo):
        super().__init__(format="Letter")
        # Sin comprimir: son pocas páginas de texto, y así el texto se puede buscar y comprobar en las pruebas
        self.set_compression(False)
        self.codigo = codigo
        self.set_auto_page_break(auto=True, margin=18)
        self.set_margins(18, 16, 18)

    def multi_cell(self, w, h=None, text="", **kwargs):
        # Cada bloque de texto empieza en el margen izquierdo de la línea siguiente (por omisión, fpdf2 deja el cursor
        # a la derecha del bloque y el siguiente ya no tiene ancho)
        kwargs.setdefault("new_x", "LMARGIN")
        kwargs.setdefault("new_y", "NEXT")
        return super().multi_cell(w, h, text, **kwargs)

    def footer(self):
        self.set_y(-12)
        self.set_font("Helvetica", size=8)
        self.cell(0, 6, _latin(f"Nariño Cultura - prueba piloto - {self.codigo} - página {self.page_no()}"), align="C")

    def titulo(self, texto):
        self.ln(3)
        self.set_font("Helvetica", "B", 12)
        self.multi_cell(0, 7, _latin(texto))
        self.set_font("Helvetica", size=10)

    def parrafo(self, texto, alto=5):
        self.multi_cell(0, alto, _latin(texto))

    def dato(self, etiqueta, valor):
        self.set_font("Helvetica", "B", 10)
        self.multi_cell(0, 5, _latin(etiqueta))
        self.set_font("Helvetica", size=10)
        self.multi_cell(0, 5, _latin(valor) or "-")
        self.ln(1)

    def tabla(self, encabezados, filas, anchos):
        self.set_font("Helvetica", size=9)
        with self.table(col_widths=anchos, text_align="LEFT", line_height=5) as tabla:
            fila = tabla.row()
            for encabezado in encabezados:
                fila.cell(_latin(encabezado))
            for datos in filas:
                fila = tabla.row()
                for valor in datos:
                    fila.cell(_latin(valor))
        self.set_font("Helvetica", size=10)


class PilotReports:
    @staticmethod
    def participant_pdf(session) -> bytes:
        """El formato del participante, con lo que pasó en la plataforma y lo que respondió."""
        from services.pilot_response_service import PilotAnswers

        respuesta = PilotAnswers.of(session)
        pdf = _Formato(session.code)
        pdf.add_page()
        pdf.set_font("Helvetica", "B", 15)
        pdf.multi_cell(0, 8, _latin(f"Prueba piloto Nariño Cultura - Formato del participante {session.code}"))
        pdf.set_font("Helvetica", size=10)
        pdf.parrafo(
            f"Perfil: {session.profile}. Cliente: {session.client}. Observador: {PilotGuide.observer_name(session)}. "
            f"Inicio: {_hora(session.started_at) or 'sin iniciar'}. Fin: {_hora(session.finished_at) or 'sin terminar'}."
        )

        pdf.titulo(PREGUNTAS["consentimiento"])
        pdf.parrafo(CONSENTIMIENTO)
        pdf.ln(2)
        if respuesta is None or respuesta.consented_at is None:
            pdf.parrafo("El participante todavía no firma el consentimiento en la plataforma.")
        else:
            pdf.parrafo(f"[X] {PREGUNTAS['autorizo']} ({_hora(respuesta.consented_at)}).")
            if respuesta.personal_data_erased_at:
                pdf.parrafo(
                    f"El nombre, el documento y la firma se borraron el {_hora(respuesta.personal_data_erased_at)}, "
                    "al terminar el estudio."
                )
            else:
                pdf.dato(PREGUNTAS["nombre"], respuesta.full_name)
                pdf.dato(PREGUNTAS["documento"], respuesta.document)
            en_documento = {True: "Sí", False: "No"}.get(respuesta.name_in_document, "")
            pdf.dato(PREGUNTAS["nombreEnDocumento"], en_documento)
            pdf.dato(PREGUNTAS["fotos"], respuesta.photos)
            if respuesta.signature:
                pdf.set_font("Helvetica", "B", 10)
                pdf.cell(0, 5, _latin(PREGUNTAS["firma"]), new_x="LMARGIN", new_y="NEXT")
                pdf.image(io.BytesIO(bytes(respuesta.signature)), w=70)
                pdf.set_font("Helvetica", size=10)

        tareas = list(session.tasks.all())
        for bloque in ("Tareas", BLOQUE_CUENTA):
            filas = [
                (
                    t.task,
                    DEF[t.task].nombre,
                    PilotGuide.result(t) or "sin terminar",
                    _numero(PilotGuide.seconds(t)),
                    str(t.helps),
                    str(t.errors),
                    t.note,
                )
                for t in tareas
                if DEF[t.task].bloque == bloque
            ]
            if filas:
                pdf.titulo(f"Resultado de cada tarea - {bloque}")
                pdf.tabla(
                    ("Tarea", "Nombre", "Resultado", "Tiempo (s)", "Ayudas", "Errores", "Notas del observador"),
                    filas,
                    (12, 50, 20, 18, 14, 14, 46),
                )
        pdf.parrafo("S = completada sin ayuda; A = completada con ayuda; N = no completada (se anota el tiempo máximo).")

        if respuesta is not None and respuesta.answered_at is not None:
            pdf.titulo(PREGUNTAS["sobreUsted"])
            pdf.dato(PREGUNTAS["municipio"], respuesta.municipality)
            pdf.dato(PREGUNTAS["usoApps"], respuesta.app_usage)
            pdf.titulo(PREGUNTAS["formaDeTrabajar"])
            de_su_perfil = [(campo, clave) for campo, clave, perfiles in COMPARATIVA if session.profile in perfiles]
            for campo, clave in de_su_perfil:
                minutos = getattr(respuesta, campo)
                pdf.dato(PREGUNTAS[clave], f"{minutos:g} min" if minutos is not None else "No lo hace")
            pdf.titulo(PREGUNTAS["sus"])
            pdf.tabla(
                ("Nº", "Afirmación", "Respuesta (1 a 5)"),
                [(str(n), item, _numero(v)) for n, (item, v) in enumerate(zip(ITEMS_SUS, respuesta.sus), start=1)],
                (10, 130, 30),
            )
            puntaje = sus_score(respuesta.sus)
            pdf.parrafo(f"Puntaje SUS: {_numero(puntaje)} ({sus_interpretation(puntaje)}).")
            pdf.titulo(PREGUNTAS["utilidad"])
            for clave, valor in (
                ("util", respuesta.useful),
                ("utilPorque", respuesta.useful_why),
                ("usaria", respuesta.would_use),
                ("usariaPorque", respuesta.would_use_why),
                ("masUtil", respuesta.most_useful),
                ("masDificil", respuesta.hardest),
                ("comentarios", respuesta.comments),
            ):
                pdf.dato(PREGUNTAS[clave], valor)
        else:
            pdf.titulo("Cuestionario")
            pdf.parrafo("El participante todavía no responde el cuestionario.")

        incidentes = list(session.incidents.all())
        pdf.titulo("Incidentes observados")
        if incidentes:
            pdf.tabla(
                ("Tarea", "Módulo", "Qué pasó", "Severidad (1-3)"),
                [(i.task, i.module, i.what, str(i.severity)) for i in incidentes],
                (14, 30, 100, 26),
            )
        else:
            pdf.parrafo("Ninguno.")
        pdf.ln(4)
        pdf.parrafo(f"Observador: {PilotGuide.observer_name(session)}.")
        return bytes(pdf.output())

    @staticmethod
    def results_xlsx(sessions) -> bytes:
        """La plantilla de resultados llena: una fila por participante, solo con su código."""
        from services.pilot_response_service import PilotAnswers

        libro = load_workbook(PLANTILLA)
        registro = libro["Registro"]
        comparativa = libro["Cliente y comparativa"]
        incidentes = libro["Incidentes"]
        # Las filas de ejemplo se vacían: con datos reales sobran
        for hoja, filas in ((registro, (5, 6)), (incidentes, (5,))):
            for fila in filas:
                for celda in hoja[fila][: 48 if hoja is registro else 5]:
                    celda.value = None

        cuenta = libro.create_sheet("Datos de la cuenta", index=libro.sheetnames.index("Registro") + 1)
        cuenta.append(["Datos de la cuenta (T8 y T9): van aparte para no cambiar las cifras de T1 a T7"])
        cuenta["A1"].font = Font(bold=True)
        encabezado = ["Código", "Perfil"]
        for tarea in TAREAS_CUENTA:
            encabezado += [f"{tarea} Resultado", f"{tarea} Tiempo (s)", f"{tarea} Errores", f"{tarea} Ayudas"]
        cuenta.append(encabezado)

        fila_incidente = 6
        for session in sorted(sessions, key=lambda s: s.code):
            numero = int(session.code[1:])
            respuesta = PilotAnswers.of(session)
            tareas = {t.task: t for t in session.tasks.all()}

            def de_tarea(tarea_id):
                t = tareas.get(tarea_id)
                if t is None:
                    return ["", "", "", ""]
                return [PilotGuide.result(t), PilotGuide.seconds(t), t.errors, t.helps]

            fila = FILA_REGISTRO + numero
            valores = [
                session.code,
                timezone.localtime(session.started_at).date().isoformat() if session.started_at else "",
                session.profile,
                respuesta.municipality if respuesta else "",
                respuesta.app_usage if respuesta else "",
            ]
            for tarea_id in TAREAS_REGISTRO:
                valores += de_tarea(tarea_id)
            sus = list(respuesta.sus) if respuesta else []
            valores += [sus[i] if i < len(sus) else None for i in range(10)]
            valores += [
                respuesta.useful if respuesta else "",
                respuesta.would_use if respuesta else "",
                respuesta.most_useful if respuesta else "",
                respuesta.hardest if respuesta else "",
                respuesta.comments if respuesta else "",
            ]
            for columna, valor in enumerate(valores, start=1):
                registro.cell(row=fila, column=columna, value=valor if valor != "" else None)

            t3, t5, t7 = tareas.get("T3"), tareas.get("T5"), tareas.get("T7")
            minutos = [
                float(getattr(respuesta, campo)) if respuesta and getattr(respuesta, campo) is not None else None
                for campo, _, _ in COMPARATIVA
            ]
            fila_c = FILA_COMPARATIVA + numero
            comparativos = [
                session.client,
                *minutos,
                ("Pago de prueba" if "pagada" in t5.detail else "Hasta la pantalla de pago, sin pagar") if t5 else None,
                ("Sí" if "usó la mejora con IA" in t3.detail else "No") if t3 else None,
                ("Sí" if t7.finished_at else "No") if t7 else None,
                respuesta.photos if respuesta and respuesta.photos else None,
            ]
            for columna, valor in enumerate(comparativos, start=2):
                comparativa.cell(row=fila_c, column=columna, value=valor)

            datos_cuenta = [session.code, session.profile]
            for tarea_id in TAREAS_CUENTA:
                datos_cuenta += de_tarea(tarea_id)
            cuenta.append([v if v != "" else None for v in datos_cuenta])

            for incidente in session.incidents.all():
                for columna, valor in enumerate(
                    (session.code, incidente.task, incidente.module, incidente.what, incidente.severity), start=1
                ):
                    incidentes.cell(row=fila_incidente, column=columna, value=valor or None)
                fila_incidente += 1

        salida = io.BytesIO()
        libro.save(salida)
        return salida.getvalue()
