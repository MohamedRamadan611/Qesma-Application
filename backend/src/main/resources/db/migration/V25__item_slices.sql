-- V25: an item of a bill can be split by slices (A212-A214, STANDALONE_SPEC 23). Forward-only and additive.
--
-- Both columns are NULL on an item split equally, which is every existing row: no backfill, no balance changes.
-- Not expressible as row CHECKs (A217, as in A196; enforced by the engine and the validator, covered by integration
-- tests): slices is set exactly on the assignees of a sliced item, and the slices add up to slices_per_unit x quantity.
--
-- Migration safety: nullable ADD COLUMN without a default is metadata-only and the running version ignores both
-- columns. The CHECKs scan two small tables under Flyway's lock, as in V23 and V24.

ALTER TABLE expense_items ADD COLUMN slices_per_unit int;
ALTER TABLE expense_items ADD CONSTRAINT ck_expense_items_slices_per_unit CHECK (slices_per_unit BETWEEN 2 AND 16);

ALTER TABLE expense_item_assignees ADD COLUMN slices int;
ALTER TABLE expense_item_assignees ADD CONSTRAINT ck_expense_item_assignees_slices CHECK (slices >= 1);
