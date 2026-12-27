# Compliance Argentina — Ley 25.326 & Retención Fiscal ARCA

Este documento describe la política de privacidad, retención y supresión de datos de **Fidecard Pagos** en la República Argentina.

## 1. Marco Legal Aplicable
- **Ley N° 25.326 (Protección de Datos Personales):** Garantiza los Derechos ARCO (*Acceso*, *Rectificación*, *Cancelación/Supresión* y *Oposición*), con plazos legales de 10 días corridos para acceso y 5 días hábiles para rectificación/supresión.
- **Resolución AAIP 14/2018:** Obligación de informar el rol de la **Agencia de Acceso a la Información Pública (AAIP)** como autoridad de control (publicado en `/privacidad`).
- **Código Civil y Comercial (Art. 328) & Ley N° 11.683 (Art. 33):** Obligación de conservar libros contables y **comprobantes fiscales electrónicos ARCA** (`Factura C`, `Nota de Crédito C`) por un plazo mínimo de **10 años**.

## 2. Matriz de Retención y Supresión

| Entidad | Acción ante Derecho al Olvido | Implementación |
| :--- | :--- | :--- |
| **`Customer`** | Se anonimizan `name`, `phone`, `email`, `document_number`, `instagram_handle`, `facebook_handle`, `tiktok_handle`, `notes`; se desactiva `active` y se rota `loyalty_code` (revoca `/fidelidad/:code`). | `Privacy::ForgetCustomer` |
| **`Order`** | Se conservan importes y medios de pago; se limpia `payer_email`. | `Privacy::ForgetCustomer` |
| **`User` & `Store`** | Al cerrar cuenta: se anonimizan credenciales, correos, nombres y datos bancarios de transferencia (`Store#archived_at`, `User#anonymized_at`). Bloquea `User.authenticate`. | `Privacy::CloseStoreAccount` |
| **`Invoice` (ARCA)** | **Se conserva íntegra durante 10 años** por mandato legal (CCyC Art. 328 / Ley 11.683). | Excepción legal explícita |
| **`PrivacyAuditLog`** | Registro inmutable sin PII que acredita fecha y motivo del cumplimiento ante eventuales inspecciones de la AAIP. | `PrivacyAuditLog` |
