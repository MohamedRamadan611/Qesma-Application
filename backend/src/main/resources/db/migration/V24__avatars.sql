-- V24: optional member avatars (A201, A202, STANDALONE_SPEC 21). Forward-only and additive.
--
-- Only the key of a bundled illustration is stored. The format is checked, not the list of keys, so new art needs no
-- migration. A linked member's view uses users.avatar_key; members.avatar_key is the key of an unlinked member.
--
-- Migration safety: nullable ADD COLUMN without a default is metadata-only and existing rows are NULL, which the CHECKs
-- accept (no backfill). The CHECKs scan two small tables under Flyway's lock, as in V23.

ALTER TABLE members ADD COLUMN avatar_key text;
ALTER TABLE members ADD CONSTRAINT ck_members_avatar_key CHECK (avatar_key ~ '^[a-z0-9_]{1,32}$');

ALTER TABLE users ADD COLUMN avatar_key text;
ALTER TABLE users ADD CONSTRAINT ck_users_avatar_key CHECK (avatar_key ~ '^[a-z0-9_]{1,32}$');
