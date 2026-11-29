"""Página HTML de respaldo para restablecer la clave, como la de verificar el correo.

La usa quien abre el enlace del correo cuando la web no está publicada. Sin JavaScript; el formulario lleva
token CSRF y la clave pasa por los mismos validadores que la API."""
from django.contrib.auth.password_validation import ValidationError as PasswordValidationError
from django.shortcuts import render
from django.views.decorators.cache import never_cache
from django.views.decorators.csrf import csrf_protect
from django.views.decorators.http import require_http_methods

from apps.users.password_reset import InvalidResetTokenError, confirm_password_reset


@require_http_methods(["GET", "POST"])
@never_cache
@csrf_protect
def reset_password_page(request):
    data = request.POST if request.method == "POST" else request.GET
    token = data.get("token", "").strip()
    context = {"token": token, "errors": [], "done": False}
    status = 200
    if request.method == "POST":
        try:
            confirm_password_reset(token, data.get("new_password", ""))
            context["done"] = True
        except InvalidResetTokenError as exc:
            context["errors"] = [str(exc)]
            status = 400
        except PasswordValidationError as exc:
            context["errors"] = list(exc.messages)
            status = 400
    response = render(request, "pages/reset_password.html", context, status=status)
    # El token viaja en la URL: que no salga en el Referer hacia otros sitios
    response["Referrer-Policy"] = "no-referrer"
    return response
