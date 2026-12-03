def valores_unicos(valores) -> list[str]:
    """Los valores no vacíos, una vez cada uno sin distinguir mayúsculas ni espacios de más, en orden alfabético.

    De las variantes de un mismo valor («Pintura», «pintura») queda la que empieza con mayúscula, sin importar el
    orden en que lleguen de la base: así la opción es siempre la misma."""
    por_clave: dict[str, str] = {}
    for valor in valores:
        limpio = (valor or "").strip()
        if not limpio:
            continue
        clave = limpio.casefold()
        actual = por_clave.get(clave)
        if actual is None or (not actual[:1].isupper() and limpio[:1].isupper()):
            por_clave[clave] = limpio
    return sorted(por_clave.values(), key=str.casefold)
