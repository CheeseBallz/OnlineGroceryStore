# Requirements changelog

This file records requirement changes made after the initial project brief. Later stages
must follow the newest rules here, not the superseded ones.

## 2026-12-16 — Pricing and loyalty changes

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Cart | **Loyalty points removed entirely.** No +5 per new line, no -5 on remove, no points display, no reset after an order. | Initial rule "loyalty points: display only; +5 per NEW cart line, -5 on removing a line; reset to 0 after a successful order." |
| 2 | Billing | **Discount removed entirely.** No 2.5% discount over Rs. 1000, no discount line in the bill summary, no discount field in the saved order. | Initial pricing pipeline discount rule and the FAQ note "discount is 2.5% above Rs.1000". |
| 3 | Shipment | **Distance-based delivery fee removed.** Every order has a **flat delivery fee of Rs. 500.00**, regardless of distance. | Initial fee rule: ≤5 km Rs.100, ≤10 km Rs.200, >10 km Rs.300. |

### Updated pricing formula

```
subtotal    = Σ(unitPrice × quantity)          // double
deliveryFee = 500.00                            // flat, constant
total       = roundTo2Decimals(subtotal + deliveryFee)
```

`PricingService` remains the single source of truth for cart, bill summary and the saved
order.

### Assumptions recorded

- **Distance is still collected** in checkout (a number > 0 km) and saved in the order as
  `distanceKm` (shipment record), even though it no longer affects the fee. The initial
  flow and Firestore schema required this field; only the fee calculation changed.
- The order document no longer contains a `discount` field.
- The loyalty point state is removed from `CartProvider` (not just hidden in the UI).
- Tests that were planned around the old rules are dropped or rewritten:
  - no discount boundary tests (Rs. 1000 / 1000.01);
  - no delivery-fee distance boundary tests (5 / 5.01 / 10 / 10.01 km);
  - no loyalty +5/-5/floor/reset tests.
- Delivery fee is a fixed Rs. 500, so `PricingService.deliveryFee` takes no distance
  parameter; `PricingService` tests verify the flat fee and total rounding instead.
- FAQ: the old "2.5% discount above Rs. 1000" note is replaced by a note that delivery is a
  flat Rs. 500.
- Order success and cart screens contain no loyalty-points text.

### Unchanged

- 20-item hardcoded catalog and prices.
- Email/password Firebase Auth + Firestore backend.
- Order flow: address(es) + distance → bill summary → payment → place order.
- Orders saved once as `status: "locked"`; cleared cart only after a successful write.
- Complaint max 100 chars, FAQ, rating thank-you.
- All security rules (no fields removed from the collections that the rules check).
