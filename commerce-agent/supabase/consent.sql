-- Extra CRM fields for the demo, on top of the Atomic CRM schema.
-- Run once in the Supabase SQL editor, AFTER the Atomic CRM migrations.
-- Conversations are logged as notes on the contact (existing Atomic CRM feature).
alter table contacts
  add column if not exists do_not_contact boolean not null default false,
  add column if not exists consent_given boolean not null default false,
  add column if not exists consent_date timestamptz,
  add column if not exists consent_channel text,
  add column if not exists consent_text text;
