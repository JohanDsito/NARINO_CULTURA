"""V-0037: alto, ancho, profundidad, peso y fragilidad de la obra, para fijar el envío. `dimensions` se arma con las
medidas y el texto libre de una obra vieja no se pierde."""
from decimal import Decimal

from django.test import SimpleTestCase, TestCase

from apps.artworks.serializers import ArtworkSerializer, _cifra
from tests.factories import ArtworkFactory


class MedidasTests(TestCase):
    def setUp(self):
        self.obra = ArtworkFactory(dimensions="Mediano, unos 60 cm")

    def _editar(self, **datos):
        serializer = ArtworkSerializer(self.obra, data=datos, partial=True)
        return serializer, serializer.is_valid()

    def test_dimensions_se_arma_con_las_medidas(self):
        serializer, ok = self._editar(height_cm="60", width_cm="40.0", depth_cm="2.5", weight_kg="1.2", is_fragile=True)
        self.assertTrue(ok, serializer.errors)
        obra = serializer.save()
        self.assertEqual(obra.dimensions, "60 × 40 × 2,5 cm")
        self.assertEqual((obra.weight_kg, obra.is_fragile), (Decimal("1.20"), True))
        data = ArtworkSerializer(obra).data
        self.assertEqual((data["height_cm"], data["depth_cm"], data["weight_kg"]), ("60.0", "2.5", "1.20"))
        # Cambiar una medida rehace el texto con las que ya estaban
        serializer, _ = self._editar(depth_cm=None)
        self.assertEqual(serializer.save().dimensions, "60 × 40 cm")

    def test_sin_tocar_las_medidas_o_con_todas_vacias_dimensions_queda_como_estaba(self):
        serializer, _ = self._editar(price="90000")
        self.assertEqual(serializer.save().dimensions, "Mediano, unos 60 cm")
        serializer, _ = self._editar(height_cm=None, width_cm=None, depth_cm=None)
        self.assertEqual(serializer.save().dimensions, "Mediano, unos 60 cm")

    def test_las_medidas_son_positivas(self):
        for campo in ("height_cm", "width_cm", "depth_cm", "weight_kg"):
            with self.subTest(campo=campo):
                serializer, ok = self._editar(**{campo: "0"})
                self.assertFalse(ok)
                self.assertEqual(serializer.errors[campo], ["Debe ser mayor que 0."])


class CifraTests(SimpleTestCase):
    def test_sin_ceros_de_mas_y_con_coma_decimal(self):
        # Un entero sin decimales no pierde sus ceros (100 no es «1»)
        casos = [(Decimal("100"), "100"), (Decimal("100.0"), "100"), (Decimal("60.00"), "60"),
                 (Decimal("12.50"), "12,5"), (Decimal("0.25"), "0,25"), (Decimal("1E+2"), "100")]
        for valor, texto in casos:
            with self.subTest(valor=valor):
                self.assertEqual(_cifra(valor), texto)
