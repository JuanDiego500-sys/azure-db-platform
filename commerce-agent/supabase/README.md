# supabase

| File | What it does |
|---|---|
| `consent.sql` | Adds data-consent fields (yes/no, date, channel, text shown) and a `do_not_contact` flag to `contacts` |

Run it once in the Supabase **SQL editor**, after the Atomic CRM migrations (see the setup guide).
The demo's other entities (contact, company, deal, notes as the conversation log) already exist in Atomic CRM.
