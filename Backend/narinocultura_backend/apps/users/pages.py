"""Página HTML de respaldo para restablecer la clave, como la de verificar el correo.

La usa quien abre el enlace del correo cuando la web no está publicada. Sin JavaScript; el formulario lleva
token CSRF y la clave pasa por los mismos validadores que la API."""
from django.contrib.auth.password_validation import ValidationError as PasswordValidationError
from django.shortcuts import render
from django.views.decorators.cache import never_cache
from django.views.decorators.csrf import csrf_protect
from django.views.decorators.http import require_http_methods

from apps.users.password_reset import InvalidResetTokenError, confirm_password_reset
from utils.public_urls import public_web_url


class PasswordMismatchError(Exception):
    """La confirmación no es igual a la clave nueva."""


@require_http_methods(["GET", "POST"])
@never_cache
@csrf_protect
def reset_password_page(request):
    data = request.POST if request.method == "POST" else request.GET
    token = data.get("token", "").strip()
    context = {"token": token, "errors": [], "done": False, "web_url": public_web_url()}
    status = 200
    if request.method == "POST":
        new_password = data.get("new_password", "")
        try:
            if new_password != data.get("confirm_password", ""):
                raise PasswordMismatchError
            confirm_password_reset(token, new_password)
            context["done"] = True
        except PasswordMismatchError:
            context["errors"] = ["Las contraseñas no coinciden."]
            status = 400
        except InvalidResetTokenError as exc:
            context["errors"] = [str(exc)]
            status = 400
        except PasswordValidationError as exc:
            context["errors"] = list(exc.messages)
            status = 400
    response = render(request, "pages/reset_password.html", context, status=status)
    # El token viaja en la URL: no sale en el Referer hacia otros sitios (same-origin y no no-referrer: este último
    # hace que el navegador mande "Origin: null" en el POST y el chequeo CSRF de HTTPS lo rechace)
    response["Referrer-Policy"] = "same-origin"
    return response
