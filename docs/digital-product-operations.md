# CyAzor AI Academy — Digital Product Operations

## Digital product inventory

Use `digital-product-inventory-template.csv` as the product register. Keep original Google Drive file IDs private. Never paste a public Drive folder link into a product listing or expose a master asset URL in the browser.

## Product publishing workflow

1. Confirm CyAzor owns or has commercial and redistribution rights for the asset and all included music, fonts, characters, images and templates.
2. Prepare a low-resolution or watermarked preview for the public listing.
3. Keep the original master in the private Google Drive archive.
4. Upload the customer deliverable to the private Supabase Storage bucket `digital-deliveries`, using a product-specific folder.
5. Save only the private object path in `digital_products.delivery_path`; retain the Drive file ID in the private inventory field.
6. Add the product title, category, description, price, currency, preview and customization tutorial.
7. Publish only after review.

## Delivery and payment status

The database has separate `digital_product_orders` records. A product order must be marked `paid` only by a trusted server-side payment verification/webhook process. The private storage read policy permits a buyer to read only the delivery object path for a paid order belonging to that buyer.

**The digital product payment checkout and webhook are not yet connected.** Do not accept live payment or manually expose a download URL until that server-side payment flow and signed/authorized download experience are implemented and tested.

## Creator marketplace

Creator applications, creator profiles and owner-controlled settings are prepared in the database. Both `creator_marketplace_enabled` and `creator_applications_enabled` are initially false. Do not open applications or creator publishing until Cynthia explicitly authorizes the programme and approves each creator.

## Legal consultation requests

Consultation enquiries are stored separately from course purchases. They are not legal engagements. Confirm scope, jurisdiction, conflicts, licensing, availability and fees before accepting a consultation.

## Digital purchase terms

Show the non-refundable digital purchase notice before checkout, subject to applicable consumer-protection laws and rights that cannot legally be excluded.
