# Liquidación de ventas a artistas

## Estado actual

El comprador paga todo con el checkout de Wompi, a la cuenta de comercio de la plataforma. Cuando llega el webhook
firmado que aprueba el pago (compra directa u orden de subasta), el backend marca la orden como pagada y crea una
**liquidación** (`Payout`) por artista y orden (#480):

- guarda el valor bruto, la comisión de la plataforma (`PLATFORM_COMMISSION_PERCENT`, hoy 0) y el neto;
- no se duplica si el webhook se repite, y si el pago se reembolsa antes de transferirle al artista, queda anulada.

El artista registra sus **datos de pago** (titular, documento y una cuenta bancaria o un Nequi) y ve sus liquidaciones
en «Mis pagos». La transferencia **no es automática**: alguien del equipo le transfiere por fuera de la plataforma y la
registra en «Pagos a artistas», con la fecha y la referencia. El artista recibe entonces el aviso «Te pagamos una
venta». El aviso de venta (`ARTWORK_SOLD`) no es un comprobante de pago.

## Decisión operativa pendiente

Antes de habilitar ventas reales con artistas, Corpocarnaval y el responsable legal/financiero deben acordar y documentar:

- quién figura como vendedor y quién recibe inicialmente el recaudo;
- si la plataforma cobra una comisión y cómo se calcula, incluyendo las tarifas de la pasarela;
- el monto neto que corresponde a cada artista, los plazos y el método de desembolso;
- la verificación de identidad y titularidad de la cuenta del beneficiario;
- cómo se tratan cancelaciones, reembolsos, contracargos, pagos fallidos y saldos negativos;
- los soportes contables, tributarios y de atención de reclamaciones que debe conservar cada parte.

La comisión está en 0 hasta que se apruebe otro valor; los plazos y las responsabilidades no están en el código. Esta nota describe el estado técnico, no sustituye la revisión jurídica, contable ni los acuerdos con los artistas.

## Alternativas técnicas para evaluar

1. **Dispersión posterior con Wompi:** Wompi ofrece un producto separado de Pagos a Terceros para desembolsos a beneficiarios. Su activación, tarifas, requisitos, disponibilidad de API y controles deben confirmarse con Wompi y con la entidad responsable antes de diseñar la integración. No es una división automática del pago actual.
2. **Marketplace con división en el checkout:** evaluar un producto de marketplace que divida el pago entre vendedor y plataforma, verificando requisitos de registro de vendedores, medios de pago, reembolsos, comisiones y disponibilidad para Colombia.
3. **Liquidación manual controlada durante un piloto:** es lo que hay hoy (#480): cada liquidación queda unida a su orden y registra quién la marcó pagada, con la fecha y la referencia. Falta decidir si se exige doble aprobación. Los números de cuenta están en campos propios, no en texto libre ni en logs.

## Contrato funcional propuesto

Hoy una liquidación está pendiente, pagada o anulada. Si se automatiza el desembolso, el sistema deberá distinguir como mínimo estos estados:

| Estado | Significado |
|---|---|
| Venta pagada | Wompi confirmó el recaudo del comprador. |
| Liquidación pendiente | El recaudo está conciliado y el saldo del artista está calculado, pero aún no se confirmó el desembolso. |
| Liquidación en proceso | Se creó una instrucción de pago al beneficiario. |
| Liquidada | Existe confirmación del proveedor y un comprobante asociado. |
| Liquidación fallida | El proveedor rechazó el desembolso; requiere revisión y reintento controlado. |
| Reversada | La venta se reembolsó o revirtió y el saldo se ajustó con trazabilidad. |

Cada liquidación futura debe ser idempotente, conciliable con la orden y el evento de pago, y visible para el artista y para administración sin exponer datos financieros de otros artistas.

## Respuesta para la sustentación

> La versión implementada procesa el cobro mediante Wompi, registra la venta y crea la liquidación de cada artista, que el equipo marca pagada al transferirle. La transferencia del dinero al artista no está automatizada en esta versión. Antes de operar ventas reales definiremos con Corpocarnaval y los responsables legales y financieros el modelo de intermediación, comisiones, plazos, reembolsos y soportes; después seleccionaremos entre dispersión posterior y un checkout con división de pagos.

